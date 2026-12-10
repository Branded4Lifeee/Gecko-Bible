// Reading plans: the same checks as the app's tests (test/bible_repository_test.dart,
// test/tools_test.dart, test/plans_share_test.dart), and ticking days as chapters are read.
import 'fake-indexeddb/auto';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import * as store from '../src/lib/user/store';
import { schedule, planDays, readyMade, follow, setActive, daysRead, chapterRead, followed, activePlan, unfollow, runs, type Plan } from '../src/lib/plans';
import type { Book } from '../src/lib/data';

const dir = join(__dirname, '..', 'public', 'data');
const have = existsSync(join(dir, 'plans.json'));
const read = (p: string) => JSON.parse(readFileSync(join(dir, p), 'utf8'));

describe.skipIf(!have)('reading plans', () => {
  let books: Book[] = [];
  let plans: Plan[] = [];
  let lengths: Record<string, number[]> = {};
  const size = (p: { book: number; chapter: number }) => lengths[p.book][p.chapter - 1];

  beforeAll(async () => {
    vi.stubGlobal('fetch', async (url: string) => {
      const file = join(dir, String(url).replace(/^.*?\/data\//, ''));
      return existsSync(file) ? new Response(readFileSync(file)) : new Response('', { status: 404 });
    });
    books = read('books.json');
    lengths = read('lengths.json');
    plans = await readyMade();
  });

  beforeEach(async () => {
    await store.closeForTests();
    await new Promise<void>((r) => {
      const q = indexedDB.deleteDatabase(store.DB_NAME);
      q.onsuccess = q.onerror = q.onblocked = () => r();
    });
  });

  it('lists every plan once, under a heading, John first', () => {
    const keys = plans.map((p) => p.key);
    expect(new Set(keys).size).toBe(keys.length);
    expect(keys.length).toBe(57);
    expect(keys[0]).toBe('john');
    for (const p of plans) expect(p.group, p.key).not.toBe('');
  });

  it('covers every chapter once, with a reading each day', () => {
    for (const plan of plans) {
      const days = schedule(plan, books, size);
      expect(days, plan.key).toHaveLength(plan.days);
      expect(days.every((d) => d.length > 0), plan.key).toBe(true);
      for (const p of days.flat()) {
        const b = books.find((x) => x.id === p.book);
        expect(b, `${plan.key} ${p.book}`).toBeDefined();
        expect(p.chapter).toBeGreaterThanOrEqual(1);
        expect(p.chapter).toBeLessThanOrEqual(b!.chapters);
      }
      if (plan.listing) continue;
      const planned = days.flat().map((p) => `${p.book}.${p.chapter}`);
      const wanted = books
        .filter((b) => plan.tracks!.some((runs) => runs.some(([a, z]) => b.id >= a && b.id <= z)))
        .reduce((n, b) => n + b.chapters, 0);
      expect(planned.length, plan.key).toBe(wanted);
      expect(new Set(planned).size, plan.key).toBe(wanted);
    }
  });

  it('balances the length of each day', () => {
    const year = schedule(plans.find((p) => p.key === 'bible')!, books, size);
    const sizes = year.map((d) => d.reduce((n, p) => n + size(p), 0)).sort((a, b) => a - b);
    // Nine days in ten are within half again of the middle day.
    expect(sizes[Math.floor((sizes.length * 9) / 10)]).toBeLessThan(sizes[Math.floor(sizes.length / 2)] * 1.5);
  });

  it('reads Luke a chapter a day, and M’Cheyne four readings a day', async () => {
    const luke = await planDays(plans.find((p) => p.key === 'luke')!, books);
    expect(luke).toHaveLength(24);
    luke.forEach((d, i) => expect(d).toEqual([{ book: 57, chapter: i + 1 }]));
    const mc = schedule(plans.find((p) => p.key === 'mccheyne')!, books);
    expect(mc).toHaveLength(365);
    expect(mc.every((d) => d.length >= 4)).toBe(true);
    expect(mc[0]).toEqual([{ book: 1, chapter: 1 }, { book: 55, chapter: 1 }, { book: 15, chapter: 1 }, { book: 59, chapter: 1 }]);
    expect(runs([{ book: 1, chapter: 9 }, { book: 1, chapter: 10 }, { book: 55, chapter: 3 }], books).map((r) => r.label)).toEqual(['Genesis 9–10', 'Matthew 3']);
  });

  it('ticks a day when its chapters are read after the plan was taken up', async () => {
    await store.markRead(57, 1, 1000);
    await follow('luke', 2000);
    // Read before the plan was taken up: does not count.
    await chapterRead(57, 1, books);
    expect([...(await daysRead('luke'))]).toEqual([]);
    await store.markRead(57, 1, 3000);
    await chapterRead(57, 1, books);
    expect([...(await daysRead('luke'))]).toEqual([0]);
    expect(await activePlan()).toBe('luke');
    // The day's ticks travel in the backup, as the app writes them.
    const backup = JSON.parse(await store.makeBackup());
    expect(backup.plans.luke).toEqual([0]);
    expect(backup.following).toEqual(['luke']);
    expect(backup.activePlan).toBe('luke');
  });

  it('follows and stops following', async () => {
    await setActive('john');
    await setActive('mark');
    expect(await followed()).toEqual(['john', 'mark']);
    await unfollow('mark');
    expect(await followed()).toEqual(['john']);
    expect(await activePlan()).toBe('john');
  });
});
