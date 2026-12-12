// Share links: https://branded4life.net/s/<id>. Whatever someone shares (a
// study, a verse, a reading-with-a-friend invite, …) is kept here in the R2
// bucket under a random 10-character name, and the link opens it. No account
// is needed: whoever made a share gets an edit key, kept on their device, to
// change or delete it later. Only the key's SHA-256 is stored.
//
// A share whose content is locked keeps its key out of here: a "friend" share
// holds only the place, and the room code rides after the # of the link.
//
// Stored as shares/<id>.json: { v: 1, kind, title, body, made, changed, owner }.
// owner is null until accounts can claim a share.

export interface ShareObject {
  customMetadata?: Record<string, string>;
  text(): Promise<string>;
}

/** The little of the R2 bucket used here. */
export interface Env {
  FILES: {
    put(key: string, value: string, options?: { httpMetadata?: { contentType?: string }; customMetadata?: Record<string, string> }): Promise<unknown>;
    get(key: string): Promise<ShareObject | null>;
    delete(key: string): Promise<void>;
  };
}

export const KINDS = ['study', 'plan', 'verse', 'pack', 'sermon', 'friend'] as const;
export type Kind = (typeof KINDS)[number];
export const SHARE_ID = /^[a-z0-9]{10}$/;
/** A study of 5,000 noted verses fits; anything larger is not a share. */
export const MAX_SHARE = 512 * 1024;
const MAX_TITLE = 120;

export interface Stored {
  v: 1;
  kind: Kind;
  title: string;
  body: unknown;
  made: number;
  changed: number;
  owner: string | null;
}

const json = (body: unknown, status = 200, extra: Record<string, string> = {}) =>
  Response.json(body, { status, headers: { 'cache-control': 'private, no-store', ...extra } });

function random(n: number, alphabet: string): string {
  return Array.from(crypto.getRandomValues(new Uint8Array(n)), (b) => alphabet[b % alphabet.length]).join('');
}
const newId = () => random(10, 'abcdefghijklmnopqrstuvwxyz0123456789');
const newKey = () => random(32, 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_');

async function sha256(text: string): Promise<string> {
  const d = new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text)));
  return Array.from(d, (b) => b.toString(16).padStart(2, '0')).join('');
}

const secure = (origin: string) => (/^http:\/\/(localhost|127\.)/.test(origin) ? origin : origin.replace(/^http:/, 'https:'));
export const shareUrl = (origin: string, id: string) => `${secure(origin)}/s/${id}`;

/** The checked share, or null with what is wrong. */
export function checkedShare(raw: unknown): { kind: Kind; title: string; body: unknown } | string {
  if (!raw || typeof raw !== 'object') return 'That is not a share.';
  const { kind, title, body } = raw as Record<string, unknown>;
  if (!KINDS.includes(kind as Kind)) return 'That kind of share is not known.';
  if (typeof title !== 'string' || !title.trim() || title.length > MAX_TITLE) return 'A share needs a title.';
  if (body === undefined || body === null || typeof body !== 'object') return 'That share is empty.';
  if (kind === 'friend') {
    // Only the place: the room code must never be sent here.
    const b = body as Record<string, unknown>;
    const int = (n: unknown) => typeof n === 'number' && Number.isInteger(n) && n > 0 && n < 1000;
    if (!int(b.book) || !int(b.chapter) || Object.keys(b).some((k) => k !== 'book' && k !== 'chapter')) return 'A friend share holds only a place.';
  }
  return { kind: kind as Kind, title: title.trim(), body };
}

async function readBody(request: Request): Promise<unknown | Response> {
  const text = await request.text();
  if (text.length > MAX_SHARE) return json({ error: 'That share is too big.' }, 413);
  try {
    return JSON.parse(text);
  } catch {
    return json({ error: 'That is not a share.' }, 400);
  }
}

async function allowed(request: Request, o: ShareObject): Promise<boolean> {
  const key = /^Bearer ([A-Za-z0-9_-]{32})$/.exec(request.headers.get('authorization') ?? '')?.[1];
  return !!key && (await sha256(key)) === o.customMetadata?.edit;
}

/** Answers /StudyBible/api/shares/…; [rest] is the path after "shares". */
export async function shares(request: Request, rest: string, env: Env): Promise<Response> {
  const parts = rest.split('/').filter(Boolean);
  const method = request.method;
  const origin = new URL(request.url).origin;

  if (parts.length === 0) {
    if (method !== 'POST') return json({ error: 'Not found' }, 404);
    const raw = await readBody(request);
    if (raw instanceof Response) return raw;
    const share = checkedShare(raw);
    if (typeof share === 'string') return json({ error: share }, 400);
    const id = newId();
    const editKey = newKey();
    const now = Date.now();
    const stored: Stored = { v: 1, ...share, made: now, changed: now, owner: null };
    await env.FILES.put(`shares/${id}.json`, JSON.stringify(stored), {
      httpMetadata: { contentType: 'application/json' },
      customMetadata: { edit: await sha256(editKey), kind: share.kind },
    });
    return json({ id, url: shareUrl(origin, id), editKey }, 201);
  }

  const id = parts[0];
  if (parts.length !== 1 || !SHARE_ID.test(id)) return json({ error: 'Not found' }, 404);
  const o = await env.FILES.get(`shares/${id}.json`);
  if (!o) return json({ error: 'There is nothing shared at this link.' }, 404);

  if (method === 'GET') {
    const s = JSON.parse(await o.text()) as Stored;
    return json({ id, kind: s.kind, title: s.title, body: s.body, made: s.made, changed: s.changed }, 200, { 'cache-control': 'public, max-age=60' });
  }
  if (method === 'PUT' || method === 'DELETE') {
    if (!(await allowed(request, o))) return json({ error: 'Only the person who shared this can change it.' }, 403);
    if (method === 'DELETE') {
      await env.FILES.delete(`shares/${id}.json`);
      return json({ ok: true });
    }
    const raw = await readBody(request);
    if (raw instanceof Response) return raw;
    const share = checkedShare(raw);
    if (typeof share === 'string') return json({ error: share }, 400);
    const before = JSON.parse(await o.text()) as Stored;
    if (share.kind !== before.kind) return json({ error: 'A share keeps its kind.' }, 400);
    const stored: Stored = { ...before, title: share.title, body: share.body, changed: Date.now() };
    await env.FILES.put(`shares/${id}.json`, JSON.stringify(stored), {
      httpMetadata: { contentType: 'application/json' },
      customMetadata: o.customMetadata,
    });
    return json({ ok: true });
  }
  return json({ error: 'Not found' }, 404);
}

const esc = (s: string) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const WHAT: Record<Kind, string> = {
  study: 'A study to follow',
  plan: 'A reading plan',
  verse: 'A verse',
  pack: 'A study pack',
  sermon: 'Sermon notes',
  friend: 'Read the Bible with me',
};

/**
 * The page a /s/<id> link opens: its title and a preview card for message
 * apps, then straight on to the study Bible, keeping anything after the #.
 */
export async function sharePage(request: Request, id: string, env: Env): Promise<Response> {
  const url = new URL(request.url);
  if (!SHARE_ID.test(id)) return new Response('Not found', { status: 404 });
  const o = await env.FILES.get(`shares/${id}.json`);
  const s = o ? (JSON.parse(await o.text()) as Stored) : null;
  const title = s ? s.title : 'Nothing is shared at this link';
  const description = s ? `${WHAT[s.kind]} on the Branded 4 Life Study Bible, free for everyone.` : 'It may have been taken down by the person who shared it.';
  const to = `/StudyBible/shared/${id}`;
  const image = `${secure(url.origin)}/StudyBible/icons/social.jpg`;
  const html = `<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(title)} · Branded 4 Life</title>
<meta name="description" content="${esc(description)}">
<meta property="og:type" content="website"><meta property="og:site_name" content="Branded 4 Life Study Bible">
<meta property="og:title" content="${esc(title)}"><meta property="og:description" content="${esc(description)}">
<meta property="og:url" content="${esc(shareUrl(url.origin, id))}"><meta property="og:image" content="${esc(image)}">
<meta name="twitter:card" content="summary_large_image"><meta name="robots" content="noindex">
<style>body{font:18px/1.5 system-ui,sans-serif;background:#0d0b09;color:#f2e8d8;display:grid;place-items:center;min-height:90vh;margin:0;padding:24px;text-align:center}a{color:#e8b86a}</style>
<script>location.replace(${JSON.stringify(to)} + location.hash)</script></head>
<body><main><h1>${esc(title)}</h1><p>${esc(description)}</p><p><a href="${to}">Open it</a></p></main></body></html>`;
  return new Response(html, {
    status: s ? 200 : 404,
    headers: { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'public, max-age=60' },
  });
}
