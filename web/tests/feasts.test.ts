// Feasts and Daily Light: the app's own checks (test/calendar_kinds_test.dart,
// test/daily_light_test.dart), repeated here.
import { beforeAll, describe, expect, it, vi } from 'vitest';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { allFeasts, feastsOfYear, upcomingFeasts, dailyLight, readingOf, type Feast, type DailyReading } from '../src/lib/feasts';

const dir = join(__dirname, '..', 'public', 'data');
const have = existsSync(join(dir, 'feasts.json')) && existsSync(join(dir, 'held', 'daily-light.json'));
const ymd = (n: number) => new Date(n * 86400000).toISOString().slice(0, 10);

describe.skipIf(!have)('feasts and Daily Light', () => {
  let feasts: Feast[];
  let light: Map<number, DailyReading>;
  const day = (id: string, year: number) => ymd(feastsOfYear(feasts, year).find((f) => f.feast.id === id)!.day);

  beforeAll(async () => {
    vi.stubGlobal('fetch', async (url: string) => {
      const file = join(dir, String(url).replace(/^.*?\/data\//, ''));
      return existsSync(file) ? new Response(readFileSync(file)) : new Response('', { status: 404 });
    });
    feasts = await allFeasts();
    light = await dailyLight();
  });

  it('church feasts fall on their known days', () => {
    expect(day('easter', 2025)).toBe('2025-04-20');
    expect(day('easter', 2026)).toBe('2026-04-05');
    expect(day('ashwed', 2026)).toBe('2026-02-18');
    expect(day('palm', 2026)).toBe('2026-03-29');
    expect(day('goodfriday', 2026)).toBe('2026-04-03');
    expect(day('ascension', 2026)).toBe('2026-05-14');
    expect(day('pentecost', 2026)).toBe('2026-05-24');
    expect(day('trinity', 2026)).toBe('2026-05-31');
    expect(day('advent', 2025)).toBe('2025-11-30');
    expect(day('advent', 2026)).toBe('2026-11-29');
    expect(day('christmas', 2026)).toBe('2026-12-25');
  });

  it('Jewish feasts fall on their known days', () => {
    expect(day('purim', 2025)).toBe('2025-03-14');
    expect(day('passover', 2025)).toBe('2025-04-13');
    expect(day('shavuot', 2025)).toBe('2025-06-02');
    expect(day('roshhashanah', 2025)).toBe('2025-09-23');
    expect(day('yomkippur', 2025)).toBe('2025-10-02');
    expect(day('sukkot', 2025)).toBe('2025-10-07');
    expect(day('hanukkah', 2025)).toBe('2025-12-15');
    expect(day('purim', 2026)).toBe('2026-03-03');
    expect(day('passover', 2026)).toBe('2026-04-02');
    expect(day('shavuot', 2026)).toBe('2026-05-22');
    expect(day('roshhashanah', 2026)).toBe('2026-09-12');
    expect(day('yomkippur', 2026)).toBe('2026-09-21');
    expect(day('sukkot', 2026)).toBe('2026-09-26');
    expect(day('hanukkah', 2026)).toBe('2026-12-05');
    expect(day('passover', 2027)).toBe('2027-04-22');
    expect(day('hanukkah', 2027)).toBe('2027-12-25');
    expect(day('passover', 2024)).toBe('2024-04-23');
  });

  it('every feast is in every year, in order, and upcoming skips the past', () => {
    expect(feasts).toHaveLength(18);
    for (const year of [2025, 2026, 2030]) {
      const found = feastsOfYear(feasts, year);
      expect(found).toHaveLength(18);
      for (let i = 1; i < found.length; i++) expect(found[i].day).toBeGreaterThanOrEqual(found[i - 1].day);
    }
    expect(upcomingFeasts(feasts, new Date(2026, 11, 8), 3).map((f) => f.feast.id)).toEqual(['christmas', 'epiphany', 'ashwed']);
    expect(upcomingFeasts(feasts, new Date(2026, 11, 25), 1)[0].feast.id).toBe('christmas');
    expect(upcomingFeasts(feasts, new Date(2026, 0, 1), 20, ['jewish']).every((f) => f.feast.kind === 'jewish')).toBe(true);
  });

  it('Daily Light has a morning and an evening for every day, 29 February too', () => {
    expect(light.size).toBe(732);
    for (let n = 0; n < 366; n++) {
      const date = new Date(2024, 0, 1 + n);
      for (const evening of [false, true]) {
        const r = readingOf(light, date, evening);
        expect([r.month, r.day, r.evening]).toEqual([date.getMonth() + 1, date.getDate(), evening]);
      }
    }
    const first = readingOf(light, new Date(2025, 0, 1), false);
    expect(first.key.text.startsWith('This one thing I do')).toBe(true);
    expect(first.key.place?.label).toBe('Philippians 3:13,14');
    expect(first.key.place?.book).toBe(65);
    expect(first.matched).toBe(true);
    expect(first.paragraphs).toHaveLength(2);
    expect(first.places).toHaveLength(6);
    expect(first.paragraphs[0][0].place?.label).toBe('John 17:24');
    expect(readingOf(light, new Date(2025, 0, 1), true).key.text.startsWith('The Lord, he it is that doth go')).toBe(true);
  });
});
