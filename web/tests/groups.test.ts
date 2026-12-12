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
const req = (method: string, body?: unknown) => new Request('https://x/', { method, body: body === undefined ? undefined : typeof body === 'string' ? body : JSON.stringify(body) });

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

describe('group plans, round two', () => {
  it('keeps a start date, and refuses a bad one', () => {
    expect(checkedPlan({ ...plan, start: '2026-12-01' })?.start).toBe('2026-12-01');
    expect(checkedPlan(plan)).not.toHaveProperty('start');
    expect(checkedPlan({ ...plan, start: '1 Dec' })).toBeNull();
    expect(checkedPlan({ ...plan, start: '2026-13-45' })).toBeNull();
  });
  it('shows the names given beside a finished day, and counts the rest', async () => {
    const env = { FILES: bucket() };
    const { id } = (await (await groups(req('POST', { ...plan, start: '2026-12-01' }), '', env)).json()) as { id: string };
    expect(((await (await groups(req('GET'), `/${id}`, env)).json()) as { start: string }).start).toBe('2026-12-01');
    for (const who of ['aaaaaaaaaaaa', 'bbbbbbbbbbbb', 'cccccccccccc']) await groups(req('PUT'), `/${id}/day/2/${who}`, env);
    expect((await groups(req('PUT', ' Sam <b> '), `/${id}/name/aaaaaaaaaaaa`, env)).status).toBe(200);
    await groups(req('PUT', 'Ana'), `/${id}/name/bbbbbbbbbbbb`, env);
    const day2 = (await (await groups(req('GET'), `/${id}/today/2`, env)).json()) as { names: string[]; others: number };
    expect(day2.names.sort()).toEqual(['Ana', 'Sam b']);
    expect(day2.others).toBe(1);
    await groups(req('DELETE'), `/${id}/name/bbbbbbbbbbbb`, env);
    expect(((await (await groups(req('GET'), `/${id}/today/2`, env)).json()) as { others: number }).others).toBe(2);
    expect(((await (await groups(req('GET'), `/${id}/today/3`, env)).json()) as { others: number }).others).toBe(0);
    // Names are kept apart from ticks, so counts do not change.
    expect(((await (await groups(req('GET'), `/${id}/counts`, env)).json()) as { readers: number }).readers).toBe(3);
    expect((await groups(req('PUT', 'X'), '/abcdefghij/name/aaaaaaaaaaaa', env)).status).toBe(404);
  });
  it('works out the group day and the days missed', async () => {
    const { groupDay, missed, startOf } = await import('../src/lib/groups');
    const g = { title: 't', note: '', days: 10, chapters: [] as [number, number][], start: '2026-12-01' };
    expect(groupDay(g, new Date(2026, 11, 1, 23))).toBe(0);
    expect(groupDay(g, new Date(2026, 11, 5, 8))).toBe(4);
    expect(groupDay(g, new Date(2026, 10, 30))).toBe(-1);
    expect(groupDay(g, new Date(2027, 2, 1))).toBe(10);
    expect(groupDay({ ...g, start: undefined })).toBeNull();
    expect(startOf({ ...g, start: undefined, made: new Date(2026, 11, 3, 9).getTime() })).toBe('2026-12-03');
    expect(missed(new Set([0, 2]), 4)).toEqual([1, 3]);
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
