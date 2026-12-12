// Share links: made without an account, opened by anyone, changed or deleted only with the edit key.
import { describe, expect, it } from 'vitest';
import { shares, sharePage, checkedShare, SHARE_ID, type Env } from '../worker/shares';

function bucket() {
  const m = new Map<string, { v: string; meta?: Record<string, string> }>();
  return {
    m,
    files: {
      put: async (k: string, v: string, o?: { customMetadata?: Record<string, string> }) => void m.set(k, { v, meta: o?.customMetadata }),
      get: async (k: string) => (m.has(k) ? { customMetadata: m.get(k)!.meta, text: async () => m.get(k)!.v } : null),
      delete: async (k: string) => void m.delete(k),
    } as Env['FILES'],
  };
}
const req = (method: string, body?: unknown, key?: string) =>
  new Request('https://branded4life.net/StudyBible/api/shares', {
    method,
    body: body === undefined ? undefined : JSON.stringify(body),
    headers: key ? { authorization: `Bearer ${key}` } : {},
  });
const study = { kind: 'study', title: 'Grace, verse by verse', body: { steps: [[45, 3, 24, 3, 24, 'Freely, by his grace']] } };

describe('share links', () => {
  it('checks what is shared', () => {
    expect(typeof checkedShare(study)).toBe('object');
    expect(checkedShare({ ...study, kind: 'spam' })).toBe('That kind of share is not known.');
    expect(checkedShare({ ...study, title: ' ' })).toBe('A share needs a title.');
    expect(checkedShare({ ...study, body: null })).toBe('That share is empty.');
    expect(typeof checkedShare({ kind: 'friend', title: 'Read with me', body: { book: 43, chapter: 3 } })).toBe('object');
    // A reading code must never be sent with a friend share.
    expect(checkedShare({ kind: 'friend', title: 'Read with me', body: { book: 43, chapter: 3, code: 'ABCD-EFGH-JKMN' } })).toBe('A friend share holds only a place.');
  });

  it('makes, opens, changes and deletes, and keeps only a hash of the key', async () => {
    const b = bucket();
    const env = { FILES: b.files };
    const made = await shares(req('POST', study), '', env);
    expect(made.status).toBe(201);
    const { id, url, editKey } = (await made.json()) as { id: string; url: string; editKey: string };
    expect(id).toMatch(SHARE_ID);
    expect(url).toBe(`https://branded4life.net/s/${id}`);
    const stored = b.m.get(`shares/${id}.json`)!;
    expect(stored.v).not.toContain(editKey);
    expect(stored.meta?.edit).toMatch(/^[0-9a-f]{64}$/);
    expect(JSON.parse(stored.v).owner).toBeNull();

    const got = (await (await shares(req('GET'), `/${id}`, env)).json()) as { title: string; body: unknown; kind: string };
    expect(got).toMatchObject({ kind: 'study', title: 'Grace, verse by verse', body: study.body });

    expect((await shares(req('PUT', { ...study, title: 'Changed' }), `/${id}`, env)).status).toBe(403);
    expect((await shares(req('PUT', { ...study, title: 'Changed' }, 'x'.repeat(32)), `/${id}`, env)).status).toBe(403);
    expect((await shares(req('PUT', { ...study, kind: 'verse' }, editKey), `/${id}`, env)).status).toBe(400);
    expect((await shares(req('PUT', { ...study, title: 'Changed' }, editKey), `/${id}`, env)).status).toBe(200);
    expect(((await (await shares(req('GET'), `/${id}`, env)).json()) as { title: string }).title).toBe('Changed');

    expect((await shares(req('DELETE'), `/${id}`, env)).status).toBe(403);
    expect((await shares(req('DELETE', undefined, editKey), `/${id}`, env)).status).toBe(200);
    expect((await shares(req('GET'), `/${id}`, env)).status).toBe(404);
  });

  it('refuses bad addresses and oversized shares', async () => {
    const env = { FILES: bucket().files };
    expect((await shares(req('GET'), '', env)).status).toBe(404);
    expect((await shares(req('GET'), '/../x', env)).status).toBe(404);
    expect((await shares(req('GET'), '/abcdefghij', env)).status).toBe(404);
    const big = { ...study, body: { text: 'x'.repeat(600 * 1024) } };
    expect((await shares(req('POST', big), '', env)).status).toBe(413);
  });

  it('serves a page with a preview card that goes on to the app, keeping the #', async () => {
    const env = { FILES: bucket().files };
    const { id } = (await (await shares(req('POST', { ...study, title: 'Grace <3' }), '', env)).json()) as { id: string };
    const page = await sharePage(new Request(`https://branded4life.net/s/${id}`), id, env);
    const html = await page.text();
    expect(page.status).toBe(200);
    expect(html).toContain('<meta property="og:title" content="Grace &lt;3">');
    expect(html).toContain(`location.replace("/StudyBible/shared/${id}" + location.hash)`);
    expect((await sharePage(new Request('https://branded4life.net/s/zzzzzzzzzz'), 'zzzzzzzzzz', env)).status).toBe(404);
  });
});
