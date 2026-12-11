// Reading the exported files (tool/build_web_data.py). Each file is fetched
// once per visit and kept in memory; the browser's HTTP cache keeps it between visits.

export interface Book {
  id: number;
  code: string;
  name: string;
  section: string;
  chapters: number;
  intro: string;
  canons: string;
  date: string;
  from: number | null;
  to: number | null;
}

import type { Setting } from './layout';
import { at } from './base';

export type Lang = 'he' | 'arc' | 'el' | null;

export interface Verse {
  label: string;
  heading: string | null;
  english: string;
  original: string | null;
  lang: Lang;
  setting: Setting | null;
}

type RawVerse = [string, string | null, string, string | null, Lang, Setting | null];

export interface Engraving {
  n: number;
  title: string;
  passage: string;
  book: number;
  chapter: number;
  from: number;
  to: number;
  image: string;
}

export interface Manifest {
  books: number;
  verses: number;
  translations: Record<string, { books: number[]; held: boolean }>;
}

// Names as in the app (Translation in lib/data/bible_repository.dart).
export const TRANSLATIONS: Record<string, { short: string; title: string }> = {
  kjv: { short: 'KJV', title: 'King James' },
  asv: { short: 'ASV', title: 'American Standard' },
  spanish: { short: 'RV 1909', title: 'Spanish: Reina-Valera 1909' },
  german: { short: 'Luther 1912', title: 'German: Luther 1912' },
  french: { short: 'LSG 1910', title: 'French: Louis Segond 1910' },
  italian: { short: 'Riveduta 1927', title: 'Italian: Riveduta 1927' },
  vietnamese: { short: 'Vietnamese', title: 'Vietnamese: Cadman' },
};

export const TRANSLATION_LANG: Record<string, string> = {
  kjv: 'en', asv: 'en', spanish: 'es', german: 'de', french: 'fr', italian: 'it', vietnamese: 'vi',
};

const cache = new Map<string, Promise<unknown>>();

export class HeldError extends Error {}

export function load<T>(path: string): Promise<T> {
  let p = cache.get(path) as Promise<T> | undefined;
  if (!p) {
    p = fetch(at(`data/${path}`)).then((r) => {
      if (r.status === 451) throw new HeldError(path);
      if (!r.ok) throw new Error(`${path}: ${r.status}`);
      return r.json() as Promise<T>;
    });
    p.catch(() => cache.delete(path));
    cache.set(path, p);
  }
  return p;
}

export const books = () => load<Book[]>('books.json');
export const manifest = () => load<Manifest>('manifest.json');
/** The app's sources and credits (lib/about_screen.dart), as [name, detail]. */
export const credits = () => load<[string, string][]>('credits.json');

export async function chapter(book: number, chapter: number): Promise<Verse[]> {
  const all = await load<RawVerse[][]>(`text/${book}.json`);
  return (all[chapter - 1] ?? []).map(([label, heading, english, original, lang, setting]) => ({
    label, heading, english, original, lang, setting: setting ?? null,
  }));
}

export const allEngravings = () => load<Engraving[]>('art.json');

export async function engravings(book: number, chapter: number): Promise<Engraving[]> {
  const all = await load<Engraving[]>('art.json');
  return all.filter((a) => a.book === book && a.chapter === chapter);
}

export interface Skipped {
  number: number;
  text: string | null;
  source: string;
}

/**
 * Verse numbers the main text skips in a chapter (oldest manuscripts lack
 * them), read from the King James where it is offered, or else from Murdock's
 * English of the Peshitta. As omittedText in lib/data/bible_repository.dart.
 */
export async function skipped(book: number, chapter: number, kjvHeld: boolean): Promise<Skipped[]> {
  const all = await load<Record<string, Record<string, Record<string, string | null>>>>('omitted.json');
  const here = all[book]?.[chapter];
  if (!here) return [];
  const kjv = kjvHeld ? new Map<number, string>() : await translated('kjv', book, chapter).catch(() => new Map<number, string>());
  return Object.entries(here).map(([n, peshitta]) => {
    const number = Number(n);
    const k = kjv.get(number)?.trim();
    if (k) return { number, text: k, source: 'King James Version' };
    return { number, text: peshitta, source: 'Murdock’s English of the Peshitta' };
  });
}

/** Another translation of a chapter, by verse number. Empty where it lacks the book or chapter. */
export async function translated(code: string, book: number, chapter: number): Promise<Map<number, string>> {
  const m = await manifest();
  if (!m.translations[code]?.books.includes(book)) return new Map();
  const path = code === 'kjv' ? `kjv/${book}.json` : `tr/${code}/${book}.json`;
  const all = await load<[number, string][][]>(path);
  return new Map(all[chapter - 1] ?? []);
}

/** Starts fetching a book's text without waiting, so the next chapter opens at once. */
export function warm(book: number) {
  void load(`text/${book}.json`).catch(() => {});
}

export function direction(lang: Lang): 'rtl' | 'ltr' {
  return lang === 'he' || lang === 'arc' ? 'rtl' : 'ltr';
}

// The study layers (tool/build_web_data.py), each loaded when a verse is studied.

export interface Word {
  text: string;
  translit: string;
  gloss: string;
  strong: string;
  morph: string;
}

export interface CrossRef {
  book: number;
  chapter: number;
  verse: number;
  end: number | null;
  /** Printed by an editor rather than voted; loose means a mention in a note. */
  loose?: boolean;
}

export interface Name {
  id: number;
  name: string;
  kind: string;
  summary: string;
  lat: number | null;
  lon: number | null;
}

export interface LexiconEntry {
  strong: string;
  lemma: string;
  translit: string;
  gloss: string;
  definition: string;
}

const optional = <T>(p: Promise<T>, empty: T) => p.catch(() => empty);

export async function words(book: number, chapter: number, verse: number): Promise<Word[]> {
  const all = await optional(load<Record<string, Record<string, string[][]>>>(`words/${book}.json`), {});
  return (all[chapter]?.[verse] ?? []).map(([text, translit, gloss, strong, morph]) => ({ text, translit, gloss, strong, morph }));
}

export async function crossRefs(book: number, chapter: number, verse: number): Promise<CrossRef[]> {
  type Raw = [number, number, number, number | null, number];
  const all = await optional(load<Record<string, Record<string, Raw[]> & { l?: Record<string, Raw[]> }>>(`xref/${book}.json`), {});
  const here = all[chapter];
  if (!here) return [];
  const voted = ((here[verse] as Raw[] | undefined) ?? []).map(([b, c, v, e]) => ({ book: b, chapter: c, verse: v, end: e }));
  const printed = [...(here.l?.[verse] ?? []), ...(here.l?.['-1'] ?? [])].map(([b, c, v, e, loose]) => ({ book: b, chapter: c, verse: v, end: e, loose: !!loose }));
  const seen = new Set<string>();
  return [...voted, ...printed].filter((r) => {
    const k = `${r.book}.${r.chapter}.${r.verse}.${r.end}`;
    if (seen.has(k)) return false;
    seen.add(k);
    return true;
  });
}

/** The comment covering a verse: the nearest one starting at or before it. */
export async function commentary(source: 'mh' | 'jfb', book: number, chapter: number, verse: number): Promise<string | null> {
  const all = await optional(load<Record<string, [number, string][]>>(`${source}/${book}.json`), {});
  let found: string | null = null;
  for (const [from, body] of all[chapter] ?? []) if (from <= verse) found = body;
  return found;
}

let nameList: Promise<Map<number, Name>> | null = null;
function allNames() {
  nameList ??= load<[number, string, string, string, number | null, number | null][]>('names.json').then(
    (rows) => new Map(rows.map(([id, name, kind, summary, lat, lon]) => [id, { id, name, kind, summary, lat, lon }])),
  );
  return nameList;
}

/** People and places named in a verse, then those only guessed at. */
export async function namesIn(book: number, chapter: number, verse: number): Promise<{ named: Name[]; guessed: Name[] }> {
  const all = await optional(load<Record<string, Record<string, number[]> & { g?: Record<string, number[]> }>>(`names/${book}.json`), {});
  const here = all[chapter];
  if (!here) return { named: [], guessed: [] };
  const map = await allNames();
  const pick = (ids: number[] | undefined) => (ids ?? []).map((id) => map.get(id)).filter((n): n is Name => !!n);
  const named = pick(here[verse] as number[] | undefined);
  return { named, guessed: pick(here.g?.[verse]).filter((g) => !named.some((n) => n.id === g.id)) };
}

function shard(strong: string): string | null {
  const m = /^([HG])(\d+)/.exec(strong);
  return m ? `${m[1]}${Math.floor(Number(m[2]) / 500)}` : null;
}

export async function lexicon(strong: string): Promise<LexiconEntry | null> {
  const k = shard(strong);
  if (!k) return null;
  const all = await optional(load<Record<string, [string, string, string, string]>>(`lex/${k}.json`), {});
  const e = all[strong];
  return e ? { strong, lemma: e[0], translit: e[1], gloss: e[2], definition: e[3] } : null;
}

/** Every verse that uses a word, in Bible order. */
export async function occurrences(strong: string): Promise<{ book: number; chapter: number; verse: number }[]> {
  const k = shard(strong);
  if (!k) return [];
  const all = await optional(load<Record<string, string[]>>(`occ/${k}.json`), {});
  return (all[strong] ?? []).map((s) => {
    const [book, chapter, verse] = s.split('.').map(Number);
    return { book, chapter, verse };
  });
}

/** The words of one verse, for previews. */
export async function verseText(book: number, chapter: number, verse: number): Promise<string> {
  const v = await chapter_(book, chapter);
  return v.find((x) => parseInt(x.label, 10) === verse)?.english ?? '';
}
const chapter_ = (b: number, c: number) => chapter(b, c);
