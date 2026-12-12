import { msg } from './i18n/msg';
// The feasts of the church year and the Jewish year (lib/data/calendar.dart),
// and Daily Light on the Daily Path (lib/data/daily_light.dart).
import { at } from './base';
import { easterDays, adventDays } from './prayer';

export type FeastKind = 'church' | 'jewish';
export const KIND_TITLES: Record<FeastKind, string> = { church: msg('Church'), jewish: msg('Jewish') };

export interface Feast {
  id: string;
  name: string;
  kind: FeastKind;
  about: string;
  /** [reference to open, label to show]. */
  readings: [string, string][];
}

/** A feast on a day; the day is a count of days since 1 January 1970. */
export interface FeastDay {
  feast: Feast;
  day: number;
}

const cache = new Map<string, Promise<unknown>>();
function load<T>(path: string): Promise<T> {
  let p = cache.get(path) as Promise<T> | undefined;
  if (!p) {
    p = fetch(at(`data/${path}`)).then((r) => {
      if (!r.ok) throw new Error(`${path}: ${r.status}`);
      return r.json() as Promise<T>;
    });
    p.catch(() => cache.delete(path));
    cache.set(path, p);
  }
  return p;
}

export const allFeasts = () => load<Feast[]>('feasts.json');

// The Hebrew calendar: the fixed rules of the Talmudic calendar (Dershowitz and
// Reingold). Days counted from 1 January of year 1, then moved to 1970.
const HEBREW_EPOCH = -1373427;
const UNIX_EPOCH = 719163;

const leap = (year: number) => (7 * year + 1) % 19 < 7;

function elapsed(year: number): number {
  const months = Math.floor((235 * year - 234) / 19);
  const parts = 12084 + 13753 * months;
  let days = 29 * months + Math.floor(parts / 25920);
  if ((3 * (days + 1)) % 7 < 3) days += 1;
  return days;
}

function correction(year: number): number {
  const before = elapsed(year - 1);
  const now = elapsed(year);
  const after = elapsed(year + 1);
  if (after - now === 356) return 2;
  if (now - before === 382) return 1;
  return 0;
}

const newYear = (year: number) => HEBREW_EPOCH + elapsed(year) + correction(year);
const length = (year: number) => newYear(year + 1) - newYear(year);
const marheshvan = (year: number) => ([355, 385].includes(length(year)) ? 30 : 29);
const kislev = (year: number) => ([353, 383].includes(length(year)) ? 29 : 30);

const DAY = 86400000;
export const dayOf = (y: number, m: number, d: number) => Math.floor(Date.UTC(y, m - 1, d) / DAY);
export const todayCount = (now = new Date()) => dayOf(now.getFullYear(), now.getMonth() + 1, now.getDate());

/** The day each feast falls on in the civil [year]: {id: day}. */
export function feastDays(year: number): Record<string, number> {
  const spring = year + 3760;
  const autumn = year + 3761;
  // 1 Nisan: after Tishri to Adar (a leap year has two Adars).
  const nisan = newYear(spring) + 30 + marheshvan(spring) + kislev(spring) + 29 + 30 + (leap(spring) ? 59 : 29) - UNIX_EPOCH;
  const tishri = newYear(autumn) - UNIX_EPOCH;
  const easter = easterDays(year);
  return {
    epiphany: dayOf(year, 1, 6),
    ashwed: easter - 46,
    palm: easter - 7,
    maundy: easter - 3,
    goodfriday: easter - 2,
    easter,
    ascension: easter + 39,
    pentecost: easter + 49,
    trinity: easter + 56,
    advent: adventDays(year),
    christmas: dayOf(year, 12, 25),
    purim: nisan - 16,
    passover: nisan + 14,
    shavuot: nisan + 64,
    roshhashanah: tishri,
    yomkippur: tishri + 9,
    sukkot: tishri + 14,
    hanukkah: tishri + 30 + marheshvan(autumn) + 24,
  };
}

/** Every feast in the civil [year], earliest first. */
export function feastsOfYear(feasts: Feast[], year: number): FeastDay[] {
  const found = feastDays(year);
  return feasts.filter((f) => f.id in found).map((feast) => ({ feast, day: found[feast.id] })).sort((a, b) => a.day - b.day);
}

/** The next [count] feasts on or after [from], of the kinds given. */
export function upcomingFeasts(
  feasts: Feast[],
  from: Date,
  count = 14,
  kinds: FeastKind[] = ['church', 'jewish'],
): FeastDay[] {
  const today = todayCount(from);
  return [from.getFullYear(), from.getFullYear() + 1, from.getFullYear() + 2]
    .flatMap((y) => feastsOfYear(feasts, y))
    .filter((d) => d.day >= today && kinds.includes(d.feast.kind))
    .slice(0, count);
}

const WEEKDAYS = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

/** "Sunday, April 5, 2026". */
export function feastDate(day: number): string {
  const d = new Date(day * DAY);
  return `${WEEKDAYS[d.getUTCDay()]}, ${MONTHS[d.getUTCMonth()]} ${d.getUTCDate()}, ${d.getUTCFullYear()}`;
}

/** "April 5". */
export function feastShort(day: number): string {
  const d = new Date(day * DAY);
  return `${MONTHS[d.getUTCMonth()]} ${d.getUTCDate()}`;
}

/** "today", "tomorrow" or "in 12 days". */
export function daysUntil(day: number, from: Date): string {
  const n = day - todayCount(from);
  return n === 0 ? 'today' : n === 1 ? 'tomorrow' : `in ${n} days`;
}

// Daily Light ------------------------------------------------------------------

export interface DailyPlace {
  book: number;
  chapter: number;
  verse: number | null;
  /** Such as "Psalms 37:23,24". */
  label: string;
}
export interface DailyQuote {
  text: string;
  place: DailyPlace | null;
}
export interface DailyReading {
  month: number;
  day: number;
  evening: boolean;
  key: DailyQuote;
  paragraphs: DailyQuote[][];
  places: DailyPlace[];
  /** Whether each quotation is tied to its place; where not, the places are shown together. */
  matched: boolean;
}

interface RawReading {
  m: number;
  d: number;
  p: 'M' | 'E';
  k: [string, number | null];
  q: [string, number | null][][];
  r: { b: number; c: number; v: number | null; l: string }[];
}

export function parseDailyLight(list: RawReading[]): Map<number, DailyReading> {
  const out = new Map<number, DailyReading>();
  for (const each of list) {
    const places = each.r.map((p) => ({ book: p.b, chapter: p.c, verse: p.v ?? null, label: p.l }));
    const quote = ([text, i]: [string, number | null]): DailyQuote => ({ text, place: i == null ? null : places[i] });
    const key = quote(each.k);
    const evening = each.p === 'E';
    out.set(slot(each.m, each.d, evening), {
      month: each.m,
      day: each.d,
      evening,
      key,
      paragraphs: each.q.map((p) => p.map(quote)),
      places,
      matched: key.place != null,
    });
  }
  return out;
}

const slot = (month: number, day: number, evening: boolean) => (month * 100 + day) * 2 + (evening ? 1 : 0);

/** Daily Light. Its verses are the King James, so the server holds it back in the UK. */
export const dailyLight = () => load<RawReading[]>('held/daily-light.json').then(parseDailyLight);

export const readingOf = (light: Map<number, DailyReading>, date: Date, evening: boolean) =>
  light.get(slot(date.getMonth() + 1, date.getDate(), evening))!;

export const DAILY_LIGHT_CREDIT =
  'Daily Light on the Daily Path, by Samuel Bagster, is in the public domain. Its verses are from the King James Version.';
