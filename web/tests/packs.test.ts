// Study packs: every chapter, verse and theme is there, the plan reads one
// chapter a day, and starting a pack takes up the plan and the verses at once.
import 'fake-indexeddb/auto';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import * as store from '../src/lib/user/store';
import { PACKS, planKey, startPack, started } from '../src/lib/packs';
import { activePlan, allPlans, followed, planDays } from '../src/lib/plans';
import type { Book } from '../src/lib/data';

const dir = join(__dirname, '..', 'public', 'data');
const have = existsSync(join(dir, 'lengths.json'));
const read = (p: string) => JSON.parse(readFileSync(join(dir, p), 'utf8'));

describe('study packs', () => {
  it('have their own ids, titles and something in each part', () => {
    expect(new Set(PACKS.map((p) => p.id)).size).toBe(PACKS.length);
    for (const p of PACKS) {
      expect(p.title).toBeTruthy();
      expect(p.chapters.length).toBeGreaterThan(3);
      expect(p.verses.length).toBeGreaterThan(2);
      expect(planKey(p)).toBe(`own.pack-${p.id}`);
    }
  });
});

describe.skipIf(!have)('study packs with the data', () => {
  let books: Book[] = [];
  let lengths: Record<string, number[]> = {};

  beforeAll(() => {
    vi.stubGlobal('fetch', async (url: string) => {
      const file = join(dir, String(url).replace(/^.*?\/data\//, ''));
      return existsSync(file) ? new Response(readFileSync(file)) : new Response('', { status: 404 });
    });
    books = read('books.json');
    lengths = read('lengths.json');
  });

  beforeEach(async () => {
    await store.closeForTests();
    await new Promise<void>((r) => {
      const q = indexedDB.deleteDatabase(store.DB_NAME);
      q.onsuccess = q.onerror = q.onblocked = () => r();
    });
  });

  it('name chapters and verses that are in the Bible, and topics Nave lists', () => {
    const index: [number, string][] = read('topics/index.json');
    for (const p of PACKS) {
      for (const [b, c] of p.chapters) expect(lengths[b]?.[c - 1] ?? 0, `${p.id} ${b}.${c}`).toBeGreaterThan(0);
      for (const [b, c, v] of p.verses) {
        const verses: [string][] = read(`text/${b}.json`)[c - 1];
        expect(verses.some((x) => x[0] === String(v)), `${p.id} ${b}.${c}.${v}`).toBe(true);
      }
      expect(index.find(([id]) => id === p.topic)?.[1]).toBe(p.topicName);
      const parts = read(`topics/${Math.floor(p.topic / 100)}.json`)[String(p.topic)];
      expect(parts.length).toBeGreaterThan(0);
    }
  });

  it('read one chapter each day, in order', async () => {
    for (const p of PACKS) {
      await startPack(p, p.title);
      const plan = (await allPlans()).find((x) => x.key === planKey(p))!;
      const days = await planDays(plan, books);
      expect(days.map((d) => d.map((x) => [x.book, x.chapter]))).toEqual(p.chapters.map((c) => [c]));
    }
  });

  it('take up the plan and the verses in one go, keeping verses already learned', async () => {
    const p = PACKS[0];
    const [b, c, v] = p.verses[0];
    await store.learn(b, c, v);
    const before = (await store.memories()).find((m) => m.book === b && m.chapter === c && m.verse === v)!;
    await store.practised(before, true);
    expect(await started(p)).toBe(false);
    await startPack(p, 'Römer');
    expect(await started(p)).toBe(true);
    expect(await followed()).toContain(planKey(p));
    expect(await activePlan()).toBe(planKey(p));
    expect((await allPlans()).find((x) => x.key === planKey(p))?.title).toBe('Römer');
    const learning = await store.memories();
    expect(learning).toHaveLength(p.verses.length);
    expect(learning.find((m) => m.book === b && m.chapter === c && m.verse === v)?.box).toBe(1);
    // Starting again changes nothing.
    await startPack(p, 'Römer');
    expect((await store.memories()).length).toBe(p.verses.length);
    expect((await followed()).filter((k) => k === planKey(p))).toHaveLength(1);
  });
});
