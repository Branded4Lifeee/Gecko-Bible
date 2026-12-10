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

function load<T>(path: string): Promise<T> {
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

export async function chapter(book: number, chapter: number): Promise<Verse[]> {
  const all = await load<RawVerse[][]>(`text/${book}.json`);
  return (all[chapter - 1] ?? []).map(([label, heading, english, original, lang, setting]) => ({
    label, heading, english, original, lang, setting: setting ?? null,
  }));
}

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
