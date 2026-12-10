// Daily prayer: the app's own checks (test/prayerbook_test.dart), repeated here.
import { beforeAll, describe, expect, it, vi } from 'vitest';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { easterDays, adventDays, churchDay, appointment, collectOf, lectionary, parsePsalm, psalmLabel, psalm, parseCitation, weekLabel, type ChurchDay } from '../src/lib/prayer';
import type { Book } from '../src/lib/data';

const dir = join(__dirname, '..', 'public', 'data');
const have = existsSync(join(dir, 'prayer', 'lectionary.json'));
const ymd = (n: number) => new Date(n * 86400000).toISOString().slice(0, 10);

describe.skipIf(!have)('daily prayer', () => {
  let lect: Awaited<ReturnType<typeof lectionary>>;
  let books: Book[];
  const on = (y: number, m: number, d: number): ChurchDay => churchDay(lect, y, m, d);

  beforeAll(async () => {
    vi.stubGlobal('fetch', async (url: string) => {
      const file = join(dir, String(url).replace(/^.*?\/data\//, ''));
      return existsSync(file) ? new Response(readFileSync(file)) : new Response('', { status: 404 });
    });
    lect = await lectionary();
    books = JSON.parse(readFileSync(join(dir, 'books.json'), 'utf8'));
  });

  it('finds Easter and the first Sunday of Advent', () => {
    expect(ymd(easterDays(2024))).toBe('2024-03-31');
    expect(ymd(easterDays(2025))).toBe('2025-04-20');
    expect(ymd(easterDays(2026))).toBe('2026-04-05');
    expect(ymd(easterDays(2027))).toBe('2027-03-28');
    expect(ymd(adventDays(2025))).toBe('2025-11-30');
    expect(ymd(adventDays(2026))).toBe('2026-11-29');
    expect(ymd(adventDays(2022))).toBe('2022-11-27');
  });

  it('places the days of the church year', () => {
    expect(on(2026, 12, 7).year).toBe(1);
    expect(on(2027, 11, 27).year).toBe(1);
    expect(on(2027, 11, 28).year).toBe(2);
    expect(on(2025, 12, 7).year).toBe(2);
    const d = on(2026, 12, 7);
    expect([d.season, d.week, d.day, d.collect, weekLabel(d.week)]).toEqual(['advent', 'advent2', 'Monday', 'Second Sunday of Advent', 'Week of 2 Advent']);
    expect(on(2026, 12, 24).day).toBe('Dec 24');
    expect(on(2026, 12, 27).day).toBe('sun1');
    expect(on(2026, 12, 29).day).toBe('Dec 29');
    expect(on(2027, 1, 1).collect).toBe('The Holy Name');
    expect(on(2027, 1, 6).week).toBe('epiphany0');
    expect(on(2026, 11, 30).holyDay).toBe('Nov 30');
    expect(on(2026, 12, 27).holyDay).toBeUndefined();
    expect(on(2025, 2, 2).holyDay).toBe('Feb 2');
    expect(on(2025, 2, 1).eveOf).toBe('Feb 1');
    expect(on(2027, 3, 19).holyDay).toBe('Mar 19');
    expect(on(2027, 3, 25).holyDay).toBeUndefined();
    expect(on(2027, 2, 10).week).toBe('ashwed');
    expect(on(2027, 3, 21).collect).toBe('Sunday of the Passion: Palm Sunday');
    expect(on(2027, 3, 30).collect).toBe('Tuesday in Easter Week');
    expect(on(2027, 5, 8).collect).toBe('Ascension Day');
    expect(on(2027, 5, 9).collect).toMatch(/^Seventh Sunday of Easter/);
    expect(on(2027, 5, 16).week).toBe('pentecost');
    expect(on(2026, 5, 31).week).toBe('trinity');
    expect(on(2026, 5, 30).eveWeek).toBe('trinity');
    expect(on(2026, 6, 1).week).toBe('proper4');
    expect(on(2026, 6, 7).collect).toBe('Proper 5');
    expect(on(2026, 11, 22).week).toBe('proper29');
  });

  it('finds readings and a collect for every day for years', async () => {
    for (let t = Date.UTC(2024, 11, 1); t < Date.UTC(2032, 0, 1); t += 86400000) {
      const d = new Date(t);
      const day = on(d.getUTCFullYear(), d.getUTCMonth() + 1, d.getUTCDate());
      const a = appointment(lect, day);
      const label = `${ymd(day.date)} ${day.week}/${day.day}`;
      expect(a.title, label).not.toBe('');
      expect(a.morning.psalms.length && a.morning.readings.length && a.evening.psalms.length && a.evening.readings.length, label).toBeTruthy();
      for (const traditional of [true, false]) expect(await collectOf(lect, day, traditional), label).not.toBeNull();
    }
  });

  it('appoints the readings the app does', async () => {
    const a = appointment(lect, on(2026, 12, 7));
    expect(a.morning.psalms).toEqual(['25']);
    expect(a.evening.psalms).toEqual(['9', '15']);
    expect(a.morning.readings.map((r) => r.citation)).toEqual(['Isa 5:8–12, 18–23', '1 Thess 5:1–11']);
    expect(a.evening.readings).toEqual([{ label: 'Gospel', citation: 'Luke 21:20–28' }]);
    expect(appointment(lect, on(2025, 12, 8)).morning.readings.map((r) => r.label)).toEqual(['First reading', 'Gospel']);
    expect(appointment(lect, on(2026, 11, 30)).title).toBe('Saint Andrew the Apostle');
    expect(appointment(lect, on(2026, 8, 5)).evening.readings[0].citation).not.toBe(appointment(lect, on(2026, 8, 4)).evening.readings[0].citation);
    expect(appointment(lect, on(2027, 3, 26)).morning.readings.map((r) => r.label)).toContain('Alternative first reading');
    const old = await collectOf(lect, on(2026, 12, 7), true);
    expect(old?.title).toBe('Second Sunday of Advent');
    expect(old?.text).toContain('thy messengers');
    expect((await collectOf(lect, on(2026, 12, 7), false))?.text).toContain('your messengers');
  });

  it('reads psalms and their parts', async () => {
    const p23 = await psalm(parsePsalm('23')!);
    expect(p23).toHaveLength(6);
    expect(p23[0].text).toMatch(/^The LORD is my shepherd/);
    const ref = parsePsalm('110:1–5(6–7)')!;
    const v = await psalm(ref);
    expect(v.map((x) => x.number)).toEqual([1, 2, 3, 4, 5, 6, 7]);
    expect(v.filter((x) => x.optional).map((x) => x.number)).toEqual([6, 7]);
    expect(psalmLabel(ref)).toBe('Psalm 110:1–5(6–7)');
    expect(parsePsalm('[100]')).toEqual({ number: 100, ranges: [], optional: true });
  });

  it('reads the lectionary’s Bible citations', () => {
    const p = (t: string) => parseCitation(t, books)!;
    expect(p('Isa 59:15b–21')).toEqual([{ book: books.find((b) => b.code === 'ISA')!.id, chapter: 59, first: 15, last: 21 }]);
    expect(p('Wis 1:16–2:1, 12–22').map((r) => [r.chapter, r.first, r.last])).toEqual([[1, 16, 9999], [2, 1, 1], [2, 12, 22]]);
    expect(p('Gal 3:23–29; 4:4–7').map((r) => r.chapter)).toEqual([3, 4]);
    expect(p('John 17:1–11(12–26)').map((r) => [r.first, r.last])).toEqual([[1, 11], [12, 26]]);
    expect(p('Jude 1–16')[0]).toMatchObject({ chapter: 1, last: 16 });
    expect(parseCitation('Hezekiah 1:1', books)).toBeNull();
    expect(parseCitation('Luke 99:1', books)).toBeNull();
    expect(parseCitation('Luke', books)).toBeNull();
  });
});
