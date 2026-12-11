// Sync between devices: the code, the locking, the join, the server, and two
// whole devices syncing through the server. The rule above all: nothing typed
// on either device may be lost.
import 'fake-indexeddb/auto';
import { IDBFactory } from 'fake-indexeddb';
import { describe, expect, it, vi } from 'vitest';
import { formatCode, newCode, parseCode, deriveKeys, lock, unlock, SyncCodeError } from '../src/lib/user/synccode';
import { mergeSync, joinText, EMPTY } from '../src/lib/user/merge';
import { readBackup, writeBackup, type BackupData, type Mark } from '../src/lib/user/backup';
import { sync, type Env } from '../worker/sync';

const mark = (note: string, highlight: number | null = null): Mark => ({ highlight, bookmarked: false, note, folder: '' });
const data = (over: Partial<BackupData>): BackupData => ({ ...EMPTY, ...over });
const note = (v: number, text: string, highlight: number | null = null) => ({ book: 43, chapter: 3, verse: v, mark: mark(text, highlight) });
const notes = (d: BackupData) => Object.fromEntries(d.marks.map((m) => [m.verse, m.mark.note]));

describe('sync code', () => {
  it('reads back what it writes', () => {
    for (let i = 0; i < 50; i++) {
      const code = newCode();
      expect(code).toMatch(/^[0-9A-Z]{5}(-[0-9A-Z]{5}){4}$/);
      expect(formatCode(parseCode(code))).toBe(code);
    }
  });
  it('takes lower case, spaces and the look-alike letters', () => {
    const code = formatCode(new Uint8Array(15).fill(7));
    const typed = code.toLowerCase().replace(/-/g, ' ').replace(/1/g, 'l').replace(/0/g, 'o');
    expect(formatCode(parseCode(typed))).toBe(code);
  });
  it('catches a mistyped letter', () => {
    const code = newCode();
    const i = 3;
    const wrong = code.slice(0, i) + (code[i] === 'A' ? 'B' : 'A') + code.slice(i + 1);
    expect(() => parseCode(wrong)).toThrow(SyncCodeError);
    for (let p = 0; p < 25; p++) {
      if (code.replace(/-/g, '')[p] === 'Z') continue;
      const plain = code.replace(/-/g, '');
      expect(() => parseCode(plain.slice(0, p) + 'Z' + plain.slice(p + 1))).toThrow(SyncCodeError);
    }
    expect(() => parseCode(code.slice(0, 20))).toThrow(SyncCodeError);
  });
});

describe('locking', () => {
  it('locks and unlocks, and another code cannot open it', async () => {
    const k = await deriveKeys(newCode());
    expect(k.id).toMatch(/^[0-9a-f]{32}$/);
    expect(k.auth).toMatch(/^[A-Za-z0-9_-]{43}$/);
    const backup = writeBackup(data({ marks: [note(16, 'For God so loved the world')] }));
    const locked = await lock(k, backup);
    expect(new TextDecoder().decode(locked)).not.toContain('loved');
    expect((await unlock(k, locked)).backup).toBe(backup);
    await expect(unlock(await deriveKeys(newCode()), locked)).rejects.toThrow(SyncCodeError);
    locked[40] ^= 1;
    await expect(unlock(k, locked)).rejects.toThrow(SyncCodeError);
  });
  it('makes the same keys from the same code', async () => {
    const code = newCode();
    const [a, b] = await Promise.all([deriveKeys(code), deriveKeys(code.toLowerCase())]);
    expect(a.id).toBe(b.id);
    expect(a.auth).toBe(b.auth);
  });
});

describe('joining two devices', () => {
  it('first sync keeps everything from both', () => {
    const a = data({ marks: [note(16, 'Loved'), note(17, 'Not to condemn')], read: [[43, 3, 5]], following: ['mcheyne'] });
    const b = data({ marks: [note(16, 'Gave his Son'), note(18, 'Believes')], read: [[43, 3, 3], [1, 1, 9]], following: ['luke'] });
    const { data: m, conflicts } = mergeSync(EMPTY, a, b);
    expect(notes(m)).toEqual({ 16: 'Loved\n\nGave his Son', 17: 'Not to condemn', 18: 'Believes' });
    expect(conflicts).toBe(1);
    expect(m.read).toEqual([[1, 1, 9], [43, 3, 3]]);
    expect(m.following.sort()).toEqual(['luke', 'mcheyne']);
  });
  it('takes a change or a deletion made on one side', () => {
    const base = data({ marks: [note(16, 'Loved'), note(17, 'Condemn')], memory: [[43, 3, 16, 1, 100]] });
    const local = data({ marks: [note(16, 'Loved much')], memory: [[43, 3, 16, 1, 100]] });
    const remote = data({ marks: [note(16, 'Loved'), note(17, 'Condemn')], memory: [] });
    const { data: m, conflicts } = mergeSync(base, local, remote);
    expect(notes(m)).toEqual({ 16: 'Loved much' });
    expect(m.memory).toEqual([]);
    expect(conflicts).toBe(0);
  });
  it('keeps an edit over a deletion', () => {
    const base = data({ marks: [note(16, 'Loved')] });
    const { data: m } = mergeSync(base, data({}), data({ marks: [note(16, 'Loved the world')] }));
    expect(notes(m)).toEqual({ 16: 'Loved the world' });
  });
  it('joins changes to different parts of one mark', () => {
    const base = data({ marks: [note(16, 'Loved')] });
    const { data: m } = mergeSync(base, data({ marks: [note(16, 'Loved', 2)] }), data({ marks: [note(16, 'Loved much')] }));
    expect(m.marks[0].mark).toEqual(mark('Loved much', 2));
  });
  it('does not repeat joined text when joined again', () => {
    expect(joinText('a', joinText('a', 'b'))).toBe('a\n\nb');
    expect(joinText('', 'b')).toBe('b');
  });
  it('joins lists, plan days, journals and answers', () => {
    const base = data({ lists: [{ name: 'Comfort', items: [[19, 23, 0]] }], plans: { mcheyne: [0, 1] }, steps: [['p', 0, false, '']] });
    const local = data({
      lists: [{ name: 'Comfort', items: [[19, 23, 0], [43, 14, 1]] }],
      plans: { mcheyne: [0, 1, 2] },
      steps: [['p', 0, true, 'Light first']],
      sermons: [{ id: 's1', title: 'Sunday', date: '2026-12-06', text: 'Grace', at: 5 }],
    });
    const remote = data({
      lists: [{ name: 'Comfort', items: [[46, 13, 4]] }, { name: 'Hope', items: [[45, 8, 28]] }],
      plans: { mcheyne: [0, 1, 3] },
      steps: [['p', 0, false, 'God spoke']],
      sermons: [{ id: 's1', title: 'Sunday service', date: '2026-12-06', text: 'Grace and truth', at: 9 }],
    });
    const { data: m } = mergeSync(base, local, remote);
    expect(m.lists).toEqual([
      { name: 'Comfort', items: [[46, 13, 4], [43, 14, 1]] },
      { name: 'Hope', items: [[45, 8, 28]] },
    ]);
    expect(m.plans).toEqual({ mcheyne: [0, 1, 2, 3] });
    expect(m.steps).toEqual([['p', 0, true, 'Light first\n\nGod spoke']]);
    expect(m.sermons).toEqual([{ id: 's1', title: 'Sunday service', date: '2026-12-06', text: 'Grace and truth', at: 9 }]);
  });
  it('gives the same text on both devices once they agree', () => {
    const a = data({ marks: [note(16, 'A')], lists: [{ name: 'X', items: [] }, { name: 'Y', items: [] }] });
    const b = data({ marks: [note(17, 'B')], lists: [{ name: 'Y', items: [] }] });
    const first = mergeSync(EMPTY, a, b).data;
    const text = writeBackup(first);
    // The other device joins the server's copy with what it already had.
    const again = mergeSync(readBackup(text), readBackup(text), readBackup(text)).data;
    expect(writeBackup(again)).toBe(text);
    expect(writeBackup(mergeSync(EMPTY, readBackup(text), readBackup(text)).data)).toBe(text);
  });
});

describe('many devices, many orders', () => {
  it('always ends in step, with every note kept unless someone changed it', () => {
    let seed = 7;
    const rand = (n: number) => ((seed = (seed * 1103515245 + 12345) % 2147483648) % n);
    for (let round = 0; round < 60; round++) {
      let server: string | null = null;
      const devices = Array.from({ length: 3 }, () => ({ local: data({}), base: EMPTY }));
      const written = new Map<string, number>(); // token -> verse
      const replaced = new Set<string>();
      let token = 0;
      const syncDevice = (d: (typeof devices)[number]) => {
        const theirs = server ? readBackup(server) : EMPTY;
        const merged = mergeSync(d.base, d.local, theirs).data;
        server = writeBackup(merged);
        d.local = readBackup(server);
        d.base = readBackup(server);
      };
      for (let step = 0; step < 40; step++) {
        const d = devices[rand(3)];
        if (rand(3) === 0) {
          syncDevice(d);
          continue;
        }
        const v = 1 + rand(4);
        const old = d.local.marks.find((m) => m.verse === v)?.mark.note ?? '';
        const kind = rand(3);
        let next: string;
        const t = `t${token++}`;
        if (kind === 0) {
          old.split(/\s+/).filter(Boolean).forEach((x) => replaced.add(x));
          next = t;
        } else if (kind === 1) next = old ? `${old} ${t}` : t;
        else {
          old.split(/\s+/).filter(Boolean).forEach((x) => replaced.add(x));
          next = '';
        }
        if (next) written.set(t, v);
        d.local = { ...d.local, marks: [...d.local.marks.filter((m) => m.verse !== v), ...(next ? [note(v, next)] : [])] };
      }
      // Everyone syncs twice: all agree, and nothing unreplaced is missing.
      for (let i = 0; i < 2; i++) devices.forEach(syncDevice);
      for (const d of devices) expect(writeBackup(d.local)).toBe(server);
      const final = readBackup(server!);
      for (const [t, v] of written) {
        if (replaced.has(t)) continue;
        const text = final.marks.find((m) => m.verse === v)?.mark.note ?? '';
        expect(text.split(/\s+/), `round ${round}: ${t} on verse ${v}`).toContain(t);
      }
    }
  });
});

// A bucket in memory that keeps etags and conditions as R2 does.
function bucket() {
  const m = new Map<string, { bytes: Uint8Array; etag: string; uploaded: Date; meta?: Record<string, string> }>();
  let n = 0;
  const obj = (k: string) => {
    const o = m.get(k)!;
    return { etag: o.etag, httpEtag: `"${o.etag}"`, uploaded: o.uploaded, size: o.bytes.length, customMetadata: o.meta, arrayBuffer: async () => o.bytes.slice().buffer };
  };
  const files: Env['FILES'] = {
    head: async (k) => (m.has(k) ? obj(k) : null),
    get: async (k) => (m.has(k) ? obj(k) : null),
    put: async (k, v, o) => {
      const have = m.get(k);
      if (o?.onlyIf?.etagMatches && have?.etag !== o.onlyIf.etagMatches) return null;
      if (o?.onlyIf?.etagDoesNotMatch === '*' && have) return null;
      m.set(k, { bytes: new Uint8Array(v instanceof Uint8Array ? v : new Uint8Array(v)), etag: `e${++n}`, uploaded: new Date(), meta: o?.customMetadata });
      return obj(k);
    },
    delete: async (keys) => void [keys].flat().forEach((k) => m.delete(k)),
    list: async ({ prefix }) => ({ objects: [...m.keys()].filter((k) => k.startsWith(prefix)).map((key) => ({ key, uploaded: m.get(key)!.uploaded, size: m.get(key)!.bytes.length })), truncated: false }),
  };
  return { files, m };
}

describe('the sync server', () => {
  const body = (s: string) => new Uint8Array([...new TextEncoder().encode('B4L1'), ...new TextEncoder().encode(s.padEnd(40, '.'))]);
  const call = (env: { FILES: Env['FILES'] }, k: { id: string; auth: string }, method: string, extra: Record<string, string> = {}, b?: Uint8Array, sub = '') =>
    sync(new Request('https://x/', { method, headers: { authorization: `Bearer ${k.auth}`, ...extra }, body: b as BodyInit | undefined }), `/${k.id}${sub}`, env);

  it('saves, guards and keeps earlier copies', async () => {
    const { files, m } = bucket();
    const env = { FILES: files };
    const k = await deriveKeys(newCode());
    expect((await call(env, k, 'GET')).status).toBe(404);
    expect((await call(env, k, 'PUT', {}, body('one'))).status).toBe(412);
    const made = await call(env, k, 'PUT', { 'if-none-match': '*' }, body('one'));
    expect(made.status).toBe(201);
    const etag = made.headers.get('etag')!;
    expect((await call(env, k, 'PUT', { 'if-none-match': '*' }, body('two'))).status).toBe(412);
    // Another code, or the right name with the wrong password, is refused.
    const other = await deriveKeys(newCode());
    expect((await call(env, { id: k.id, auth: other.auth }, 'GET')).status).toBe(403);
    expect((await call(env, { id: k.id, auth: other.auth }, 'DELETE')).status).toBe(403);
    // Saving needs the copy it joined.
    expect((await call(env, k, 'PUT', { 'if-match': '"stale"' }, body('two'))).status).toBe(412);
    const saved = await call(env, k, 'PUT', { 'if-match': etag }, body('two'));
    expect(saved.status).toBe(200);
    const got = await call(env, k, 'GET');
    expect(new TextDecoder().decode(await got.arrayBuffer())).toContain('two');
    expect(got.headers.get('etag')).toBe(saved.headers.get('etag'));
    // The copy it replaced is kept.
    const old = (await (await call(env, k, 'GET', {}, undefined, '/old')).json()) as { copies: { at: number }[] };
    expect(old.copies).toHaveLength(1);
    const back = await call(env, k, 'GET', {}, undefined, `/old/${String(old.copies[0].at).padStart(13, '0')}`);
    expect(new TextDecoder().decode(await back.arrayBuffer())).toContain('one');
    // Nothing but locked copies is taken.
    expect((await call(env, k, 'PUT', { 'if-match': saved.headers.get('etag')! }, new TextEncoder().encode('plain text, not locked at all.....'))).status).toBe(400);
    // Turning it off everywhere removes it all.
    expect((await call(env, k, 'DELETE')).status).toBe(200);
    expect([...m.keys()]).toEqual([`sync/${k.id}/gone`]);
    // A device still holding the code is told, and cannot start it again.
    expect((await call(env, k, 'PUT', { 'if-none-match': '*' }, body('three'))).status).toBe(410);
  });
  it('turns away a missing password and odd names', async () => {
    const env = { FILES: bucket().files };
    expect((await sync(new Request('https://x/'), '/0123456789abcdef0123456789abcdef', env)).status).toBe(401);
    expect((await sync(new Request('https://x/', { headers: { authorization: `Bearer ${'a'.repeat(43)}` } }), '/nothex', env)).status).toBe(404);
  });
});

// Two whole devices: each its own IndexedDB, syncing through the server code
// above, with the real store and sync engine.
describe('two devices', () => {
  it('stays in step and loses nothing', async () => {
    const { files } = bucket();
    vi.stubGlobal('fetch', async (input: RequestInfo | URL, init?: RequestInit) => {
      const r = new Request(new URL(String(input), 'https://b4l.test'), init);
      const path = new URL(r.url).pathname;
      return sync(r, path.slice(path.indexOf('/api/sync') + '/api/sync'.length), { FILES: files });
    });
    const dbs = { phone: new IDBFactory(), computer: new IDBFactory() };
    let current: { store: typeof import('../src/lib/user/store'); sync: typeof import('../src/lib/user/sync.svelte') } | null = null;
    async function on(device: keyof typeof dbs, start = true) {
      if (current) await current.store.closeForTests();
      vi.stubGlobal('indexedDB', dbs[device]);
      vi.resetModules();
      current = { store: await import('../src/lib/user/store'), sync: await import('../src/lib/user/sync.svelte') };
      if (start) await current.sync.startSync();
      return current;
    }
    const noteOf = async (v: number) => (await current!.store.getMark(43, 3, v)).note;

    // The phone has notes, and turns sync on.
    let d = await on('phone');
    await d.store.saveMark(43, 3, 16, mark('Phone: loved'));
    await d.store.saveMark(43, 3, 17, mark('Phone: not to condemn'));
    await d.sync.turnOn();
    const code = d.sync.syncState.code;
    expect(d.sync.syncState.state).toBe('done');

    // The computer already had notes of its own, and joins with the code.
    d = await on('computer');
    await d.store.saveMark(43, 3, 16, mark('Computer: gave his Son'));
    await d.store.saveMark(43, 3, 18, mark('Computer: believes'));
    await d.store.markRead(43, 3);
    await d.sync.turnOn(code.toLowerCase());
    expect(d.sync.syncState.state).toBe('done');
    expect(await noteOf(16)).toBe('Computer: gave his Son\n\nPhone: loved');
    expect(await noteOf(17)).toBe('Phone: not to condemn');
    expect(await noteOf(18)).toBe('Computer: believes');

    // The phone picks it all up.
    d = await on('phone');
    expect(await noteOf(18)).toBe('Computer: believes');
    expect(await d.store.isRead(43, 3)).toBe(true);

    // The phone deletes a note and changes one; the computer, not yet synced, edits another.
    await d.store.saveMark(43, 3, 17, mark(''));
    await d.store.saveMark(43, 3, 18, mark('Computer: believes. Phone: has life'));
    await d.sync.syncNow();
    d = await on('computer');
    expect(await noteOf(17)).toBe('');
    expect(await noteOf(18)).toBe('Computer: believes. Phone: has life');
    const phoneText = await d.store.makeBackup();

    // Both edit the same note before syncing: both versions are kept.
    await d.store.saveMark(43, 3, 18, mark('Computer edit'));
    await d.sync.syncNow();
    d = await on('phone', false);
    await d.store.saveMark(43, 3, 18, mark('Phone edit'));
    await d.sync.startSync();
    expect(await noteOf(18)).toBe('Phone edit\n\nComputer edit');
    expect(d.sync.syncState.joined).toBeGreaterThan(0);
    d = await on('computer');
    expect(await noteOf(18)).toBe('Phone edit\n\nComputer edit');

    // Both now hold the same work.
    const computer = await d.store.makeBackup();
    d = await on('phone');
    expect(await d.store.makeBackup()).toBe(computer);
    expect(computer).not.toBe(phoneText);

    // An earlier copy can be added back.
    const copies = await d.sync.earlierCopies();
    expect(copies.length).toBeGreaterThan(0);

    // Turning sync off everywhere; the work stays on each device.
    await d.sync.turnOffEverywhere();
    expect(await noteOf(16)).toBe('Computer: gave his Son\n\nPhone: loved');
    d = await on('computer');
    await d.sync.syncNow();
    expect(d.sync.syncState.state).toBe('off');
    expect(d.sync.syncState.message).toContain('turned off on another device');
    expect((await fetch('/StudyBible/api/sync/x')).status).toBe(404);
    expect(await noteOf(16)).toBe('Computer: gave his Son\n\nPhone: loved');
    vi.unstubAllGlobals();
  });
});
