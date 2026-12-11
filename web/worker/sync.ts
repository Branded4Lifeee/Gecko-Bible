// Sync between devices, with no account. Each device locks the reader's work
// with a key made from their sync code before sending it (see
// src/lib/user/synccode.ts), so what is kept here cannot be read, by this
// server or anyone else. The server keeps one locked copy per code in the R2
// bucket, under a name made from the code, and changes it only:
// - when the password made from the same code matches (its SHA-256 is kept
//   with the copy, never the password itself), and
// - when the device says which copy it joined its work with (If-Match), so
//   two devices saving at once cannot overwrite each other: the second is
//   told to fetch, join and try again.
// Earlier copies are kept for a while (sync/<id>/old/), so a bad save from any
// device can be undone.

export interface SyncObject {
  httpEtag: string;
  etag: string;
  uploaded: Date;
  size: number;
  customMetadata?: Record<string, string>;
}
export interface SyncBody extends SyncObject {
  arrayBuffer(): Promise<ArrayBuffer>;
}

/** The little of the R2 bucket used here. */
export interface Env {
  FILES: {
    head(key: string): Promise<SyncObject | null>;
    get(key: string): Promise<SyncBody | null>;
    put(
      key: string,
      value: ArrayBuffer | Uint8Array,
      options?: {
        onlyIf?: { etagMatches?: string; etagDoesNotMatch?: string };
        customMetadata?: Record<string, string>;
        httpMetadata?: { contentType?: string };
      },
    ): Promise<SyncObject | null>;
    delete(keys: string | string[]): Promise<void>;
    list(options: { prefix: string; cursor?: string; limit?: number }): Promise<{ objects: { key: string; uploaded: Date; size: number }[]; truncated: boolean; cursor?: string }>;
  };
}

const ID = /^[0-9a-f]{32}$/;
const AUTH = /^[A-Za-z0-9_-]{43}$/;
/** Locked copies are gzipped; 8 MB is far more than years of notes. */
export const MAX_SIZE = 8 * 1024 * 1024;
const MAGIC = [0x42, 0x34, 0x4c, 0x31]; // "B4L1"
/** Earlier copies: at most one every 15 minutes, the last 30 kept. */
const OLD_EVERY = 15 * 60 * 1000;
const KEEP_OLD = 30;

const json = (body: unknown, status = 200, extra: Record<string, string> = {}) =>
  Response.json(body, { status, headers: { 'cache-control': 'private, no-store', ...extra } });

async function sha256(text: string): Promise<string> {
  const d = new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text)));
  return Array.from(d, (b) => b.toString(16).padStart(2, '0')).join('');
}

const now = (o: string) => `sync/${o}/now`;
const unquote = (e: string) => e.replace(/^W\//, '').replace(/^"|"$/g, '');

/** Answers /StudyBible/api/sync/…; [rest] is the path after "sync". */
export async function sync(request: Request, rest: string, env: Env): Promise<Response> {
  const [id, sub, which, ...more] = rest.split('/').filter(Boolean);
  if (!id || !ID.test(id) || more.length) return json({ error: 'Not found' }, 404);
  const auth = (request.headers.get('authorization') ?? '').replace(/^Bearer\s+/i, '');
  if (!AUTH.test(auth)) return json({ error: 'The sync code is missing.' }, 401);
  const hash = await sha256(auth);
  const method = request.method;

  // Turned off everywhere: a device that still has the code is told so, and
  // stops, rather than making a new copy.
  if (await env.FILES.head(`sync/${id}/gone`)) return json({ error: 'Sync was turned off.' }, 410);
  const current = await env.FILES.head(now(id));
  if (current && current.customMetadata?.auth !== hash) return json({ error: 'This sync code is not accepted.' }, 403);

  // Earlier copies.
  if (sub === 'old') {
    if (method !== 'GET' || !current) return json({ error: 'Not found' }, 404);
    if (!which) {
      const list = await env.FILES.list({ prefix: `sync/${id}/old/`, limit: 1000 });
      const copies = list.objects
        .map((o) => ({ at: Number(o.key.split('/').pop()), size: o.size }))
        .filter((c) => Number.isFinite(c.at))
        .sort((a, b) => b.at - a.at);
      return json({ copies });
    }
    if (!/^\d{13}$/.test(which)) return json({ error: 'Not found' }, 404);
    const o = await env.FILES.get(`sync/${id}/old/${which}`);
    if (!o) return json({ error: 'That copy is gone.' }, 404);
    return new Response(await o.arrayBuffer(), { headers: { 'content-type': 'application/octet-stream', 'cache-control': 'private, no-store' } });
  }
  if (sub) return json({ error: 'Not found' }, 404);

  if (method === 'HEAD') return new Response(null, { status: current ? 200 : 404, headers: { 'cache-control': 'private, no-store' } });

  if (method === 'GET') {
    if (!current) return json({ error: 'Nothing synced yet.' }, 404);
    const o = await env.FILES.get(now(id));
    if (!o) return json({ error: 'Nothing synced yet.' }, 404);
    return new Response(await o.arrayBuffer(), {
      headers: { 'content-type': 'application/octet-stream', etag: o.httpEtag, 'cache-control': 'private, no-store' },
    });
  }

  if (method === 'PUT') {
    const length = Number(request.headers.get('content-length') ?? '0');
    if (length > MAX_SIZE) return json({ error: 'Too much to sync.' }, 413);
    const body = new Uint8Array(await request.arrayBuffer());
    if (body.length > MAX_SIZE) return json({ error: 'Too much to sync.' }, 413);
    if (body.length < 32 || MAGIC.some((b, i) => body[i] !== b)) return json({ error: 'That is not a locked copy.' }, 400);
    const ifMatch = request.headers.get('if-match');
    const ifNone = request.headers.get('if-none-match');
    const meta = { customMetadata: { auth: hash }, httpMetadata: { contentType: 'application/octet-stream' } };

    if (!current) {
      // The first copy: only when there is none yet.
      if (ifNone !== '*') return json({ error: 'Changed elsewhere.' }, 412);
      const made = await env.FILES.put(now(id), body, { ...meta, onlyIf: { etagDoesNotMatch: '*' } });
      if (!made) return json({ error: 'Changed elsewhere.' }, 412);
      return json({ ok: true }, 201, { etag: made.httpEtag });
    }

    if (!ifMatch || unquote(ifMatch) !== current.etag) return json({ error: 'Changed elsewhere.' }, 412, { etag: current.httpEtag });

    // Keep the copy being replaced, unless one was kept a moment ago.
    const old = await env.FILES.list({ prefix: `sync/${id}/old/`, limit: 1000 });
    const stamps = old.objects.map((o) => Number(o.key.split('/').pop())).filter(Number.isFinite).sort((a, b) => b - a);
    let kept: string | null = null;
    if (!stamps.length || Date.now() - stamps[0] >= OLD_EVERY) {
      const was = await env.FILES.get(now(id));
      if (was) {
        kept = `sync/${id}/old/${String(Date.now()).padStart(13, '0')}`;
        await env.FILES.put(kept, await was.arrayBuffer(), meta);
        stamps.unshift(Date.now());
      }
    }
    const saved = await env.FILES.put(now(id), body, { ...meta, onlyIf: { etagMatches: current.etag } });
    if (!saved) {
      if (kept) await env.FILES.delete(kept);
      const latest = await env.FILES.head(now(id));
      return json({ error: 'Changed elsewhere.' }, 412, latest ? { etag: latest.httpEtag } : {});
    }
    const extra = stamps.slice(KEEP_OLD).map((s) => `sync/${id}/old/${String(s).padStart(13, '0')}`);
    if (extra.length) await env.FILES.delete(extra);
    return json({ ok: true }, 200, { etag: saved.httpEtag });
  }

  if (method === 'DELETE') {
    // Stop syncing everywhere: the copy and every earlier one go.
    let cursor: string | undefined;
    do {
      const page = await env.FILES.list({ prefix: `sync/${id}/`, cursor, limit: 1000 });
      if (page.objects.length) await env.FILES.delete(page.objects.map((o) => o.key));
      cursor = page.truncated ? page.cursor : undefined;
    } while (cursor);
    await env.FILES.put(`sync/${id}/gone`, new Uint8Array(0), { customMetadata: { at: String(Date.now()) } });
    return json({ ok: true });
  }

  return json({ error: 'Not found' }, 405);
}
