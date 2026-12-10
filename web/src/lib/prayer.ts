// Daily prayer from the Book of Common Prayer (1979): where a date falls in the
// church year, what the Daily Office appoints for it, the psalms and the collect.
// A port of lib/prayer/church_year.dart, lib/data/prayerbook.dart and
// lib/prayer/scripture_ref.dart, reading the files the build makes in data/prayer/.
import { at } from './base';
import type { Book } from './data';

/** The line that goes with the prayer book wherever it is used. */
export const PRAYER_BOOK_CREDIT =
  'The Book of Common Prayer (1979), public domain. Text from the E-text edition of 1993, as corrected for the bcp reader by Vittv (MIT license). The Daily Office lectionary tables are from Reuben L. Lillie’s daily-office project (MIT license). The prayers, the catechism, the pastoral offices, Holy Baptism, the Holy Eucharist, the liturgies for special days and the episcopal services are read from the print pages of the bcponline BCP-Source project.';

// The church year ---------------------------------------------------------------

const DAY = 86400000;
const days = (y: number, m: number, d: number) => Math.floor(Date.UTC(y, m - 1, d) / DAY);
const dateOf = (n: number) => new Date(n * DAY);
/** 0 for Sunday through 6 for Saturday. */
const weekdayOf = (n: number) => (((n + 4) % 7) + 7) % 7;

const WEEKDAYS = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const ORDINALS = ['', 'First', 'Second', 'Third', 'Fourth', 'Fifth', 'Sixth', 'Seventh', 'Eighth'];

/** Easter Day by the Gregorian reckoning, as a day count. */
export function easterDays(year: number): number {
  const a = year % 19;
  const b = Math.floor(year / 100);
  const c = year % 100;
  const d = Math.floor(b / 4);
  const e = b % 4;
  const f = Math.floor((b + 8) / 25);
  const g = Math.floor((b - f + 1) / 3);
  const h = (19 * a + b - d - g + 15) % 30;
  const i = Math.floor(c / 4);
  const k = c % 4;
  const l = (32 + 2 * e + 2 * i - h - k) % 7;
  const m = Math.floor((a + 11 * h + 22 * l) / 451);
  const month = Math.floor((h + l - 7 * m + 114) / 31);
  const day = ((h + l - 7 * m + 114) % 31) + 1;
  return days(year, month, day);
}

/** The First Sunday of Advent that begins the church year in [year]. */
export function adventDays(year: number): number {
  const eve = days(year, 12, 24);
  return eve - weekdayOf(eve) - 21;
}

export type Season = 'advent' | 'christmas' | 'epiphany' | 'lent' | 'holyWeek' | 'easter' | 'pentecost' | 'afterPentecost';

export const SEASON_TITLES: Record<Season, string> = {
  advent: 'Advent',
  christmas: 'Christmas',
  epiphany: 'Epiphany',
  lent: 'Lent',
  holyWeek: 'Holy Week',
  easter: 'Easter',
  pentecost: 'Pentecost',
  afterPentecost: 'The Season after Pentecost',
};

export interface ChurchDay {
  /** The day as a count of days. */
  date: number;
  season: Season;
  /** 1 or 2: the year of the two-year cycle of the Daily Office. */
  year: number;
  week: string;
  day: string;
  collect: string;
  eveWeek?: string;
  eveDay?: string;
  holyDay?: string;
  eveOf?: string;
}

export const weekdayName = (d: ChurchDay) => WEEKDAYS[weekdayOf(d.date)];

/** The name of a week in the lectionary, from its key. */
export function weekLabel(week: string): string {
  const numbered = /^(advent|epiphany|lent|easter)(\d)$/.exec(week);
  if (numbered) {
    const [, season, n] = numbered;
    if (season === 'easter' && n === '1') return 'Easter Week';
    return `Week of ${n} ${season[0].toUpperCase()}${season.slice(1)}`;
  }
  const proper = /^proper(\d+)$/.exec(week);
  if (proper) return `Proper ${proper[1]}`;
  return (
    {
      christmas: 'Christmas Day and following',
      epiphany0: 'The Epiphany and following',
      epiphanyLast: 'Week of the Last Epiphany',
      ashwed: 'Ash Wednesday and following',
      holy: 'Holy Week',
      pentecost: 'The Day of Pentecost',
      trinity: 'Trinity Sunday',
    } as Record<string, string>
  )[week] ?? week;
}

const keyOf = (n: number) => {
  const d = dateOf(n);
  return `${MONTHS[d.getUTCMonth()]} ${d.getUTCDate()}`;
};

/** Where a date (year, month 1–12, day) stands in the church year. */
export function churchDayOf(
  y: number,
  mo: number,
  dd: number,
  hasHolyDay: (key: string) => boolean,
  hasEve: (key: string) => boolean,
): ChurchDay {
  const today = days(y, mo, dd);
  const weekday = weekdayOf(today);
  const sunday = today - weekday;

  let start = y;
  if (today < adventDays(start)) start -= 1;
  const advent = adventDays(start);
  const nextAdvent = adventDays(start + 1);
  // Year One begins at Advent before an odd-numbered year.
  const cycle = start % 2 === 0 ? 1 : 2;

  const easterYear = start + 1;
  const easter = easterDays(easterYear);
  const christmas = days(start, 12, 25);
  const epiphany = days(easterYear, 1, 6);
  const baptism = epiphany + (7 - weekdayOf(epiphany));
  const ashWednesday = easter - 46;
  const lent1 = ashWednesday + 4;
  const palm = easter - 7;
  const pentecost = easter + 49;
  const trinity = pentecost + 7;
  const ascension = easter + 39;

  const make = (season: Season, week: string, day: string, collect: string, eveWeek?: string, eveDay?: string): ChurchDay => {
    // A holy day takes the place of the ordinary readings, except on a Sunday
    // (the Feasts of the Lord and All Saints' excepted) and in the great weeks.
    const dateKey = keyOf(today);
    const greatWeek = today >= palm && today < easter + 7;
    const outranksSunday = new Set(['Feb 2', 'Aug 6', 'Nov 1']);
    const observed = hasHolyDay(dateKey) && !greatWeek && (weekday !== 0 || outranksSunday.has(dateKey));
    const tomorrowKey = keyOf(today + 1);
    const tomorrowGreat = today + 1 >= palm && today + 1 < easter + 7;
    const tomorrowSunday = weekdayOf(today + 1) === 0;
    const eve = hasEve(dateKey) && !tomorrowGreat && (!tomorrowSunday || outranksSunday.has(tomorrowKey));
    return {
      date: today,
      season,
      year: cycle,
      week,
      day,
      collect,
      ...(eveWeek ? { eveWeek } : {}),
      ...(eveDay ? { eveDay } : {}),
      ...(observed ? { holyDay: dateKey } : {}),
      ...(eve ? { eveOf: dateKey } : {}),
    };
  };
  const ordinalSunday = (n: number, after: string) => `${ORDINALS[n]} Sunday ${after}`;

  if (today >= advent && today < christmas) {
    const n = Math.min(4, Math.max(1, Math.floor((sunday - advent) / 7) + 1));
    const collect = `${ORDINALS[n]} Sunday of Advent`;
    if (today === christmas - 1) return make('advent', 'advent4', 'Dec 24', collect);
    return make('advent', `advent${n}`, WEEKDAYS[weekday], collect);
  }

  if (today >= christmas && today < epiphany) {
    const firstSunday = christmas + (7 - weekdayOf(christmas));
    const d = dateOf(today);
    const month = d.getUTCMonth() + 1;
    const date = d.getUTCDate();
    let day: string;
    let collect: string;
    if (today === christmas) {
      day = 'Dec 25';
      collect = 'The Nativity of Our Lord: Christmas Day';
    } else if (weekday === 0 && !(month === 1 && date === 1)) {
      day = month === 12 ? 'sun1' : 'sun2';
      collect = month === 12 ? 'First Sunday after Christmas Day' : 'Second Sunday after Christmas Day';
    } else {
      day = keyOf(today);
      if (month === 1 && date === 1) collect = 'The Holy Name';
      else if (month === 1 && sunday > firstSunday) collect = 'Second Sunday after Christmas Day';
      else if (today > firstSunday) collect = 'First Sunday after Christmas Day';
      else collect = 'The Nativity of Our Lord: Christmas Day';
    }
    return make('christmas', 'christmas', day, collect);
  }

  if (today >= epiphany && today < baptism) {
    const eve = today === baptism - 1;
    return make('epiphany', 'epiphany0', keyOf(today), 'The Epiphany', eve ? 'epiphany0' : undefined, eve ? 'Saturday' : undefined);
  }

  if (today >= baptism && today < ashWednesday) {
    const lastSunday = ashWednesday - 3;
    if (sunday === lastSunday) return make('epiphany', 'epiphanyLast', WEEKDAYS[weekday], 'Last Sunday after the Epiphany');
    const n = Math.floor((sunday - baptism) / 7) + 1;
    const collect = n === 1 ? 'First Sunday after the Epiphany: The Baptism of our Lord' : `${ORDINALS[n]} Sunday after the Epiphany`;
    return make('epiphany', `epiphany${n}`, WEEKDAYS[weekday], collect);
  }

  if (today >= ashWednesday && today < palm) {
    if (today < lent1) return make('lent', 'ashwed', WEEKDAYS[weekday], 'Ash Wednesday');
    const n = Math.floor((sunday - lent1) / 7) + 1;
    return make('lent', `lent${n}`, WEEKDAYS[weekday], ordinalSunday(n, 'in Lent'));
  }

  if (today >= palm && today < easter) {
    const collect = [
      'Sunday of the Passion: Palm Sunday',
      'Monday in Holy Week',
      'Tuesday in Holy Week',
      'Wednesday in Holy Week',
      'Maundy Thursday',
      'Good Friday',
      'Holy Saturday',
    ][weekday];
    return make('holyWeek', 'holy', WEEKDAYS[weekday], collect);
  }

  if (today >= easter && today < easter + 7) {
    return make('easter', 'easter1', WEEKDAYS[weekday], weekday === 0 ? 'Easter Day' : `${WEEKDAYS[weekday]} in Easter Week`);
  }

  if (today > easter && today < pentecost) {
    const n = Math.floor((sunday - easter) / 7) + 1;
    // Ascension Day's collect serves until the Sunday after it.
    const collect =
      n === 6 && today >= ascension
        ? 'Ascension Day'
        : n === 7
          ? 'Seventh Sunday of Easter: The Sunday after Ascension Day'
          : `${ORDINALS[n]} Sunday of Easter`;
    return make('easter', `easter${n}`, WEEKDAYS[weekday], collect);
  }

  if (today === pentecost) return make('pentecost', 'pentecost', 'Sunday', 'The Day of Pentecost: Whitsunday');

  if (today > pentecost && today < nextAdvent) {
    const trinityCollect = 'First Sunday after Pentecost: Trinity Sunday';
    if (today === trinity) return make('afterPentecost', 'trinity', 'Sunday', trinityCollect);
    // The Proper nearest to the day the week follows.
    const may11 = days(easterYear, 5, 11);
    const ref = today <= trinity + 6 ? (today < trinity ? pentecost : trinity) : sunday;
    // Dart's round() goes away from zero at a half.
    const x = (ref - may11) / 7;
    const n = Math.min(29, Math.max(1, 1 + Math.sign(x) * Math.round(Math.abs(x))));
    const collect = today < trinity ? 'The Day of Pentecost: Whitsunday' : today <= trinity + 6 ? trinityCollect : `Proper ${n}`;
    const eve = today === trinity - 1;
    return make('afterPentecost', `proper${n}`, WEEKDAYS[weekday], collect, eve ? 'trinity' : undefined, eve ? 'Saturday' : undefined);
  }

  throw new Error(`${y}-${mo}-${dd} is outside the church year`);
}

// The prayer book's files ----------------------------------------------------------

type Office = { psalms: { am: string[]; pm: string[] }; read: { am: [string, string][]; pm: [string, string][] }; title?: string; note?: string };
interface Lectionary {
  dolect: Record<string, Office>;
  holyday: Record<string, { title: string; collect: string; data: Office }>;
  psalmday: Record<string, [string[], string[]]>;
}

const cache = new Map<string, Promise<unknown>>();
function load<T>(path: string): Promise<T> {
  let p = cache.get(path) as Promise<T> | undefined;
  if (!p) {
    p = fetch(at(`data/prayer/${path}`)).then((r) => {
      if (!r.ok) throw new Error(`${path}: ${r.status}`);
      return r.json() as Promise<T>;
    });
    p.catch(() => cache.delete(path));
    cache.set(path, p);
  }
  return p;
}

export const lectionary = () => load<Lectionary>('lectionary.json');

export interface OfficeReading {
  label: string;
  citation: string;
}
export interface OfficeAppointment {
  psalms: string[];
  readings: OfficeReading[];
}
export interface DayAppointment {
  title: string;
  morning: OfficeAppointment;
  evening: OfficeAppointment;
  note: string;
}

/** Where a date stands in the church year, using the prayer book's holy days. */
export function churchDay(lect: Lectionary, y: number, m: number, d: number): ChurchDay {
  const has = (key: string, eve: boolean) => {
    const h = lect.holyday[key];
    return !!h && h.title.startsWith('Eve of') === eve;
  };
  return churchDayOf(y, m, d, (k) => has(k, false), (k) => has(k, true));
}

const office = (data: Office | undefined, which: 'am' | 'pm'): OfficeAppointment =>
  data ? { psalms: data.psalms[which], readings: data.read[which].map(([label, citation]) => ({ label, citation })) } : { psalms: [], readings: [] };

/** The psalms and readings the Daily Office appoints for a day. */
export function appointment(lect: Lectionary, day: ChurchDay): DayAppointment {
  const base = lect.dolect[`${day.year}|${day.week}|${day.day}`];
  let title = base?.title ?? '';
  let morning = office(base, 'am');
  let evening = office(base, 'pm');
  let note = base?.note ?? '';
  if (day.holyDay) {
    const holy = lect.holyday[day.holyDay]?.data;
    if (holy) {
      title = holy.title ?? '';
      morning = office(holy, 'am');
      evening = office(holy, 'pm');
      note = '';
    }
  }
  if (day.eveWeek && day.eveDay) {
    const eve = lect.dolect[`${day.year}|${day.eveWeek}|${day.eveDay}`];
    if (eve) evening = office(eve, 'pm');
  }
  if (day.eveOf) {
    const eve = lect.holyday[day.eveOf]?.data;
    if (eve) evening = office(eve, 'pm');
  }
  if (!title) title = `${weekdayName(day)} in ${weekLabel(day.week)}`;
  return { title, morning, evening, note };
}

export interface Collect {
  title: string;
  text: string;
  notes: string;
}

type Collects = Record<string, Record<string, Record<string, [string, string]>>>;

/** The collect of the day, from the holy day when there is one. */
export async function collectOf(lect: Lectionary, day: ChurchDay, traditional: boolean): Promise<Collect | null> {
  const all = await load<Collects>('collects.json');
  const rite = all[traditional ? 'traditional' : 'contemporary'] ?? {};
  const named = (title: string, group: string): Collect | null => {
    const c = rite[group]?.[title];
    return c ? { title, text: c[0], notes: c[1] } : null;
  };
  if (day.holyDay) {
    const title = lect.holyday[day.holyDay]?.collect ?? '';
    const holy = title ? named(title, 'holy-days') : null;
    if (holy) return holy;
  }
  return named(day.collect, 'church-year');
}

// Psalms -------------------------------------------------------------------------

export interface PsalmRef {
  number: number;
  /** Verses to read, as [first, last, may be left out]; empty is the whole psalm. */
  ranges: [number, number, boolean][];
  optional: boolean;
}

/** A psalm as the lectionary names it: "119:1–24", "110:1–5(6–7)", "[100]". */
export function parsePsalm(text: string): PsalmRef | null {
  let body = text.trim();
  const optional = body.startsWith('[') && body.endsWith(']');
  if (optional) body = body.slice(1, -1);
  body = body.replace(/[–—]/g, '-');
  const colon = body.indexOf(':');
  const head = colon < 0 ? body : body.slice(0, colon);
  if (!/^\d+$/.test(head)) return null;
  const ranges: [number, number, boolean][] = [];
  if (colon >= 0) {
    for (const m of body.slice(colon + 1).matchAll(/(\()?(\d+)(?:-(\d+))?(\))?/g)) {
      const first = Number(m[2]);
      ranges.push([first, m[3] ? Number(m[3]) : first, !!m[1]]);
    }
  }
  return { number: Number(head), ranges, optional };
}

/** "Psalm 119:1–24". */
export function psalmLabel(ref: PsalmRef): string {
  const parts = ref.ranges.map(([first, last, opt]) => `${opt ? '(' : ''}${first}${last === first ? '' : `–${last}`}${opt ? ')' : ''}`);
  return `Psalm ${ref.number}${parts.length ? `:${parts.join('')}` : ''}`;
}

export interface PsalmVerse {
  number: number;
  /** With a * where the verse is divided. */
  text: string;
  optional: boolean;
}

export async function psalm(ref: PsalmRef): Promise<PsalmVerse[]> {
  const all = await load<Record<string, [number, string][]>>('psalter.json');
  const out: PsalmVerse[] = [];
  for (const [number, text] of all[ref.number] ?? []) {
    let optional = false;
    let wanted = !ref.ranges.length;
    for (const [first, last, maybe] of ref.ranges) {
      if (number >= first && number <= last) {
        wanted = true;
        optional = optional || maybe;
      }
    }
    if (wanted) out.push({ number, text, optional });
  }
  return out;
}

/** "Psalm 25 · Isa 5:8–12, 18–23 · 1 Thess 5:1–11". */
export function officeSummary(o: OfficeAppointment): string {
  return [...o.psalms.map((t) => {
    const r = parsePsalm(t);
    return r ? psalmLabel(r) : t;
  }), ...o.readings.map((r) => r.citation)].join(' · ');
}

// Services ----------------------------------------------------------------------

export interface ServiceItem {
  kind: string;
  text: string;
  speaker?: string | null;
  citation?: string | null;
}
export interface Service {
  id: string;
  name: string;
  sections: { key: string; items: ServiceItem[] }[];
}

export const service = (id: string) => load<Service>(`${id}.json`);

export const OFFICES = [
  { key: 'morning', title: 'Morning Prayer', traditional: 'morning-rite-one', modern: 'morning-rite-two' },
  { key: 'noonday', title: 'Noonday Prayer', traditional: 'noonday', modern: 'noonday' },
  { key: 'evening', title: 'Evening Prayer', traditional: 'evening-rite-one', modern: 'evening-rite-two' },
  { key: 'compline', title: 'Compline', traditional: 'compline', modern: 'compline' },
] as const;

/** The sentences of the opening that belong to a season, from the day. */
export function sentenceSeasons(day: ChurchDay): string[] {
  const season = {
    advent: 'advent',
    christmas: 'christmas',
    epiphany: 'epiphany',
    lent: 'lent',
    holyWeek: 'holy week',
    easter: 'easter',
    pentecost: 'easter',
    afterPentecost: '',
  }[day.season];
  return [season, ...(day.week === 'trinity' && day.day === 'Sunday' ? ['trinity'] : []), ...(day.holyDay ? ['all saints'] : []), 'at any time'];
}

export const SECTION_TITLES: Record<string, string> = {
  opening: 'Opening',
  confession: 'Confession of sin',
  invitatory: 'The invitatory and the psalter',
  psalms: 'The psalms',
  lessons: 'The lessons',
  creed: 'The Apostles’ Creed',
  prayers: 'The prayers',
  'suffrages-a': 'Suffrages A',
  'suffrages-b': 'Suffrages B, and the collects',
  'selection-from-the-psalter': 'A psalm',
  'bible-reading': 'A reading',
  canticle: 'A canticle',
  'blessing-or-dismissal': 'Blessing and dismissal',
};

/** Morning until four in the afternoon, as the app has it. */
export const eveningAt = (d: Date) => d.getHours() >= 16;

// Readings ----------------------------------------------------------------------

export interface VerseRange {
  book: number;
  chapter: number;
  first: number;
  last: number;
}
const END = 9999;

/** How the lectionary writes the books, by the app's codes. */
const CODES: Record<string, string> = {
  Gen: 'GEN', Exod: 'EXO', Lev: 'LEV', Num: 'NUM', Deut: 'DEU', Josh: 'JOS', Judg: 'JDG', Ruth: 'RUT',
  '1 Sam': '1SA', '2 Sam': '2SA', '1 Kgs': '1KI', '1 Kings': '1KI', '2 Kgs': '2KI', '1 Chr': '1CH', '2 Chr': '2CH',
  Ezra: 'EZR', Neh: 'NEH', Esth: 'EST', Job: 'JOB', Ps: 'PSA', Prov: 'PRO', Eccles: 'ECC', Song: 'SNG',
  Isa: 'ISA', Jer: 'JER', Lam: 'LAM', Ezek: 'EZK', Dan: 'DAN', Hos: 'HOS', Joel: 'JOL', Amos: 'AMO',
  Obad: 'OBA', Jonah: 'JON', Mic: 'MIC', Nah: 'NAM', Hab: 'HAB', Zeph: 'ZEP', Hag: 'HAG', Zech: 'ZEC',
  Mal: 'MAL', Matt: 'MAT', Mark: 'MRK', Luke: 'LUK', John: 'JHN', Acts: 'ACT', Rom: 'ROM', '1 Cor': '1CO',
  '2 Cor': '2CO', Gal: 'GAL', Eph: 'EPH', Phil: 'PHP', Col: 'COL', '1 Thess': '1TH', '2 Thess': '2TH',
  '1 Tim': '1TI', '2 Tim': '2TI', Titus: 'TIT', Phlm: 'PHM', Heb: 'HEB', Jas: 'JAS', James: 'JAS',
  '1 Pet': '1PE', '2 Pet': '2PE', '1 John': '1JN', '2 John': '2JN', '3 John': '3JN', Jude: 'JUD', Rev: 'REV',
  Tob: 'TOB', Jdt: 'JDT', Wis: 'WIS', Sir: 'SIR', Bar: 'BAR', Baruch: 'BAR', '1 Macc': '1MA', '2 Macc': '2MA', '2 Esd': '2ES',
};

/** The verses a citation names ("Isa 59:15b–21", "Gal 3:23–29; 4:4–7"), or null. */
export function parseCitation(citation: string, books: Book[]): VerseRange[] | null {
  const split = /^((?:[123] )?[A-Za-z]+)\s*(.*)$/.exec(citation.trim());
  if (!split) return null;
  const code = CODES[split[1]];
  const book = code ? books.find((b) => b.code === code) : undefined;
  if (!book) return null;
  const rest = split[2]
    .replace(/[–—]+/g, '-')
    .replace(/(\d)[a-z]\b/g, '$1')
    .replaceAll(':(', ':')
    .replace(/[()]/g, ' ')
    .trim();
  if (!rest) return null;
  const ranges: VerseRange[] = [];
  let chapter: number | null = null;
  const add = (c: number, first: number, last: number) => ranges.push({ book: book.id, chapter: c, first, last });
  for (const piece of rest.split(/[,;\s]+/)) {
    if (!piece) continue;
    const both = /^(\d+):(\d+)-(\d+):(\d+)$/.exec(piece);
    const toChapter = /^(\d+)-(\d+):(\d+)$/.exec(piece);
    const same = /^(\d+):(\d+)(?:-(\d+))?$/.exec(piece);
    const bare = /^(\d+)(?:-(\d+))?$/.exec(piece);
    if (both) {
      const [c1, v1, c2, v2] = both.slice(1).map(Number);
      if (c2 < c1) return null;
      add(c1, v1, END);
      for (let m = c1 + 1; m < c2; m++) add(m, 1, END);
      add(c2, 1, v2);
      chapter = c2;
    } else if (toChapter && chapter !== null) {
      const [first, c2, v2] = toChapter.slice(1).map(Number);
      if (c2 < chapter) return null;
      add(chapter, first, END);
      for (let m = chapter + 1; m < c2; m++) add(m, 1, END);
      add(c2, 1, v2);
      chapter = c2;
    } else if (same) {
      const c = Number(same[1]);
      const first = Number(same[2]);
      add(c, first, same[3] ? Number(same[3]) : first);
      chapter = c;
    } else if (bare) {
      const first = Number(bare[1]);
      const last = bare[2] ? Number(bare[2]) : first;
      if (chapter !== null) add(chapter, first, last);
      else if (book.chapters === 1) {
        add(1, first, last);
        chapter = 1;
      } else for (let c = first; c <= last; c++) add(c, 1, END);
    } else return null;
  }
  if (!ranges.length) return null;
  if (ranges.some((r) => r.chapter < 1 || r.chapter > book.chapters)) return null;
  return ranges;
}
