// Shared reading plans on the server: made, fetched, ticked and counted without accounts.
import { describe, expect, it } from 'vitest';
import { groups, checkedPlan, type Env } from '../worker/groups';

function bucket() {
  const m = new Map<string, string>();
  return {
    put: async (k: string, v: string) => void m.set(k, v),
    get: async (k: string) => (m.has(k) ? { body: m.get(k) } : null),
    head: async (k: string) => (m.has(k) ? {} : null),
    delete: async (k: string) => void m.delete(k),
    list: async ({ prefix }: { prefix: string }) => ({ objects: [...m.keys()].filter((k) => k.startsWith(prefix)).map((key) => ({ key })), truncated: false }),
  } as unknown as Env['FILES'];
}
const plan = { title: 'John in a week', days: 7, chapters: [[43, 1], [43, 2]] };
const req = (method: string, body?: unknown) => new Request('https://x/', { method, body: body === undefined ? undefined : JSON.stringify(body) });

describe('group plans', () => {
  it('checks a plan', () => {
    expect(checkedPlan(plan)?.days).toBe(7);
    expect(checkedPlan({ ...plan, days: 0 })).toBeNull();
    expect(checkedPlan({ ...plan, chapters: [[99, 1]] })).toBeNull();
    expect(checkedPlan({ ...plan, title: '' })).toBeNull();
    expect(checkedPlan('x')).toBeNull();
  });
  it('makes, fetches, ticks and counts', async () => {
    const env = { FILES: bucket() };
    const made = await groups(req('POST', plan), '', env);
    expect(made.status).toBe(201);
    const { id } = (await made.json()) as { id: string };
    const got = (await (await groups(req('GET'), `/${id}`, env)).json()) as { title: string };
    expect(got.title).toBe('John in a week');
    for (const who of ['aaaaaaaaaaaa', 'bbbbbbbbbbbb']) expect((await groups(req('PUT'), `/${id}/day/1/${who}`, env)).status).toBe(200);
    await groups(req('PUT'), `/${id}/day/1/aaaaaaaaaaaa`, env);
    const c = (await (await groups(req('GET'), `/${id}/counts`, env)).json()) as { readers: number; days: Record<string, number> };
    expect(c).toEqual({ readers: 2, days: { '1': 2 } });
    await groups(req('DELETE'), `/${id}/day/1/bbbbbbbbbbbb`, env);
    const c2 = (await (await groups(req('GET'), `/${id}/counts`, env)).json()) as { readers: number };
    expect(c2.readers).toBe(1);
  });
  it('refuses what is not a plan, a bad address, or a tick for no plan', async () => {
    const env = { FILES: bucket() };
    expect((await groups(req('POST', { title: 'x' }), '', env)).status).toBe(400);
    expect((await groups(req('GET'), '/../secret', env)).status).toBe(404);
    expect((await groups(req('GET'), '/abcdefghij', env)).status).toBe(404);
    expect((await groups(req('PUT'), '/abcdefghij/day/1/aaaaaaaaaaaa', env)).status).toBe(404);
  });
});

describe('a pasted group link', () => {
  it('gives the group code, from a link or on its own', async () => {
    const { groupIdFrom } = await import('../src/lib/groups');
    expect(groupIdFrom('https://branded4life.net/StudyBible/group/abc123xyz789')).toBe('abc123xyz789');
    expect(groupIdFrom('  ABC123XYZ789/ ')).toBe('abc123xyz789');
    expect(groupIdFrom('hello')).toBeNull();
  });
});
