// Group reading plans. A plan is made on the site or in the app, saved here
// under a short random address, and anyone with the link can follow it. There
// are no accounts: each device ticks its days under a random token. A plan may
// have a start date, so the group shares a "today". Anyone who wants to may
// give a first name for the group to see beside a finished day; without one the
// group sees only how many have read. Stored in the R2 bucket.

/** The little of the R2 bucket used here. */
export interface Env {
  FILES: {
    put(key: string, value: string, options?: { httpMetadata?: { contentType?: string } }): Promise<unknown>;
    get(key: string): Promise<{ body: BodyInit | null } | null>;
    head(key: string): Promise<unknown>;
    delete(key: string): Promise<void>;
    list(options: { prefix: string; cursor?: string; limit?: number }): Promise<{ objects: { key: string }[]; truncated: boolean; cursor?: string }>;
  };
}

const ID = /^[a-z0-9]{10,16}$/;
const TOKEN = /^[a-z0-9]{12,40}$/;
const MAX_BODY = 40_000;
const MAX_DAYS = 732;
const MAX_CHAPTERS = 2000;
const MAX_LISTED = 5000;
const MAX_NAME = 30;
/** Names looked up for one day; the rest are counted. */
const MAX_NAMED = 40;
const DATE = /^\d{4}-\d{2}-\d{2}$/;

const json = (body: unknown, status = 200, extra: Record<string, string> = {}) =>
  Response.json(body, { status, headers: { 'cache-control': 'private, no-store', ...extra } });

const isInt = (n: unknown): n is number => typeof n === 'number' && Number.isInteger(n);

function newId(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(10));
  return Array.from(bytes, (b) => (b % 36).toString(36)).join('');
}

/** The checked plan, or null when it is not one. */
export function checkedPlan(raw: unknown): { title: string; note: string; days: number; chapters: [number, number][]; start?: string } | null {
  if (!raw || typeof raw !== 'object') return null;
  const { title, note, days, chapters, start } = raw as Record<string, unknown>;
  if (start !== undefined && (typeof start !== 'string' || !DATE.test(start) || isNaN(Date.parse(start)))) return null;
  if (typeof title !== 'string' || !title.trim() || title.length > 80) return null;
  if (note !== undefined && (typeof note !== 'string' || note.length > 400)) return null;
  if (!isInt(days) || days < 1 || days > MAX_DAYS) return null;
  if (!Array.isArray(chapters) || chapters.length < 1 || chapters.length > MAX_CHAPTERS) return null;
  const list: [number, number][] = [];
  for (const c of chapters) {
    if (!Array.isArray(c) || c.length !== 2 || !isInt(c[0]) || !isInt(c[1]) || c[0] < 1 || c[0] > 66 || c[1] < 1 || c[1] > 150) return null;
    list.push([c[0], c[1]]);
  }
  return { title: title.trim(), note: ((note as string | undefined) ?? '').trim(), days, chapters: list, ...(start ? { start: start as string } : {}) };
}

/** Answers /StudyBible/api/groups/…; [rest] is the path after "groups". */
export async function groups(request: Request, rest: string, env: Env): Promise<Response> {
  const parts = rest.split('/').filter(Boolean);
  const method = request.method;

  if (parts.length === 0) {
    if (method !== 'POST') return json({ error: 'Not found' }, 404);
    const text = await request.text();
    if (text.length > MAX_BODY) return json({ error: 'That plan is too big.' }, 413);
    let plan;
    try {
      plan = checkedPlan(JSON.parse(text));
    } catch {
      plan = null;
    }
    if (!plan) return json({ error: 'That is not a reading plan.' }, 400);
    const id = newId();
    await env.FILES.put(`groups/${id}/plan.json`, JSON.stringify({ ...plan, made: Date.now() }), {
      httpMetadata: { contentType: 'application/json' },
    });
    return json({ id }, 201);
  }

  const id = parts[0];
  if (!ID.test(id)) return json({ error: 'Not found' }, 404);

  if (parts.length === 1) {
    if (method !== 'GET') return json({ error: 'Not found' }, 404);
    const o = await env.FILES.get(`groups/${id}/plan.json`);
    if (!o) return json({ error: 'There is no plan at this link.' }, 404);
    return new Response(o.body, { headers: { 'content-type': 'application/json', 'cache-control': 'public, max-age=60' } });
  }

  if (parts[1] === 'counts' && method === 'GET') {
    const days: Record<string, number> = {};
    const readers = new Set<string>();
    let cursor: string | undefined;
    let seen = 0;
    do {
      const page = await env.FILES.list({ prefix: `groups/${id}/d/`, cursor, limit: 1000 });
      for (const o of page.objects) {
        const [, , , day, who] = o.key.split('/');
        days[day] = (days[day] ?? 0) + 1;
        readers.add(who);
      }
      seen += page.objects.length;
      cursor = page.truncated ? page.cursor : undefined;
    } while (cursor && seen < MAX_LISTED);
    return json({ readers: readers.size, days });
  }

  // Who finished a day: the names given, and how many more read it without one.
  if (parts[1] === 'today' && method === 'GET') {
    const day = Number(parts[2]);
    if (!isInt(day) || day < 1 || day > MAX_DAYS) return json({ error: 'Not found' }, 404);
    const page = await env.FILES.list({ prefix: `groups/${id}/d/${day}/`, limit: 1000 });
    const who = page.objects.map((o) => o.key.split('/')[4]);
    const named = await Promise.all(
      who.slice(0, MAX_NAMED).map(async (w) => {
        const o = await env.FILES.get(`groups/${id}/n/${w}`);
        return o ? (await new Response(o.body).text()).slice(0, MAX_NAME) : '';
      }),
    );
    const names = named.filter(Boolean);
    return json({ names, others: who.length - names.length });
  }

  // A first name to show the group, or none.
  if (parts[1] === 'name' && (method === 'PUT' || method === 'DELETE')) {
    const who = parts[2] ?? '';
    if (!TOKEN.test(who)) return json({ error: 'Not found' }, 404);
    if (!(await env.FILES.head(`groups/${id}/plan.json`))) return json({ error: 'There is no plan at this link.' }, 404);
    const key = `groups/${id}/n/${who}`;
    if (method === 'DELETE') {
      await env.FILES.delete(key);
      return json({ ok: true });
    }
    const name = (await request.text()).replace(/[\u0000-\u001f\u007f<>]/g, '').trim().slice(0, MAX_NAME);
    if (!name) await env.FILES.delete(key);
    else await env.FILES.put(key, name, { httpMetadata: { contentType: 'text/plain; charset=utf-8' } });
    return json({ ok: true });
  }

  if (parts[1] === 'day' && (method === 'PUT' || method === 'DELETE')) {
    const day = Number(parts[2]);
    const who = parts[3] ?? '';
    if (!isInt(day) || day < 1 || day > MAX_DAYS || !TOKEN.test(who)) return json({ error: 'Not found' }, 404);
    if (!(await env.FILES.head(`groups/${id}/plan.json`))) return json({ error: 'There is no plan at this link.' }, 404);
    const key = `groups/${id}/d/${day}/${who}`;
    if (method === 'PUT') await env.FILES.put(key, '');
    else await env.FILES.delete(key);
    return json({ ok: true });
  }

  return json({ error: 'Not found' }, 404);
}
