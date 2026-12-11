// One search for everything, as lib/search_screen.dart: references, books,
// people and places, feelings, dictionary entries, notes and verses. It all
// runs in the browser from the exported files; nothing typed is sent anywhere.
import { at } from './base';
import { chapter, type Book, type Name } from './data';
import type { Place } from './settings.svelte';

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

// References ------------------------------------------------------------------

const SHORT_NAMES: Record<string, string> = {
  mt: 'matthew',
  mk: 'mark',
  lk: 'luke',
  jn: 'john',
  jas: 'james',
  php: 'philippians',
  phm: 'philemon',
  songofsongs: 'song',
  songofsolomon: 'song',
};

/** Reads a typed reference such as "John 3:16" or "1 cor 13". */
export function reference(text: string, books: Book[]): Place | null {
  const m = /^\s*(.*?[A-Za-z])\.?\s*(\d+)(?:(?:\s*[:.]\s*|\s+)(\d+))?\s*$/.exec(text);
  if (!m) return null;
  const plain = (s: string) => s.toLowerCase().replaceAll(' ', '');
  const typed = plain(m[1]);
  const wanted = SHORT_NAMES[typed] ?? typed;
  const book = books.find((b) => plain(b.name) === wanted) ?? books.find((b) => plain(b.name).startsWith(wanted));
  const chapter = Number(m[2]);
  if (!book || chapter < 1 || chapter > book.chapters) return null;
  const verse = m[3] ? Number(m[3]) : undefined;
  return verse ? { book: book.id, chapter, verse } : { book: book.id, chapter };
}

// Verse ids, as in the word index: book * 10^7 + chapter * 10^4 + verse.

export const verseId = (book: number, chapter: number, verse: number) => book * 1e7 + chapter * 1e4 + verse;
export const fromId = (id: number) => ({ book: Math.floor(id / 1e7), chapter: Math.floor((id % 1e7) / 1e4), verse: id % 1e4 });

// Verses ----------------------------------------------------------------------

/** The words of a search: words in "quotes" are kept together. */
export function terms(text: string): string[] {
  return [...text.matchAll(/"([^"]+)"|([^\s"]+)/g)].map((m) => (m[1] ?? m[2]).trim()).filter(Boolean);
}

const escape = (s: string) => s.replace(/[.*+?^${}()|[\]\\/]/g, '\\$&');

/** As find's pattern in lib/data/bible_repository.dart. */
export function pattern(term: string, whole = false): RegExp {
  const starts = /^\w/.test(term) ? '(?<![A-Za-z])' : '';
  const ends = whole && /\w$/.test(term) ? '(?![A-Za-z])' : '';
  return new RegExp(`${starts}${escape(term)}${ends}`, 'i');
}

let wordList: Promise<string[]> | null = null;
function allWords() {
  wordList ??= load<Record<string, number>>('search/words.json').then((w) => Object.keys(w).sort());
  return wordList;
}

const shardOf = (word: string) => (/^[a-z]{1,2}/.exec(word)?.[0] ?? '_');

async function postings(word: string): Promise<number[]> {
  const shard = await load<Record<string, number[]>>(`search/${shardOf(word)}.json`);
  const gaps = shard[word] ?? [];
  const ids: number[] = [];
  let id = 0;
  for (const g of gaps) ids.push((id += g));
  return ids;
}

/** Verses with a word that starts with [token], or that is exactly [token]. */
async function versesWith(token: string, exact: boolean): Promise<Set<number>> {
  if (exact) return new Set(await postings(token));
  const words = await allWords();
  let lo = 0;
  let hi = words.length;
  while (lo < hi) {
    const mid = (lo + hi) >> 1;
    if (words[mid] < token) lo = mid + 1;
    else hi = mid;
  }
  const found = new Set<number>();
  for (let i = lo; i < words.length && words[i].startsWith(token); i++) for (const id of await postings(words[i])) found.add(id);
  return found;
}

/**
 * The letters of a term as indexed words. Each starts a word in the verse; it
 * is the whole word when the term goes on past it with something else.
 */
function tokens(term: string): { token: string; exact: boolean }[] {
  const lower = term.toLowerCase();
  return [...lower.matchAll(/[a-z]+/g)].map((m) => ({ token: m[0], exact: m.index + m[0].length < lower.length }));
}

export interface Found {
  /** The verses in the order they rank, as ids. */
  ids: number[];
  total: number;
  /** True when the phrase could not be ranked first: too many verses to read through. */
  rough: boolean;
}

/** Most books whose text is read to rank and check the verses found. */
const READ_BOOKS = 40;

/**
 * Verses containing every word of [text] (each at the start of a word), as
 * find in lib/data/bible_repository.dart: the exact phrase and whole words
 * rank first, then reading order. [allowed] limits the books.
 */
export async function findVerses(text: string, allowed?: Set<number> | null): Promise<Found> {
  const list = terms(text);
  if (!list.length) return { ids: [], total: 0, rough: false };
  const parts = list.map(tokens);
  if (parts.some((p) => !p.length)) return { ids: [], total: 0, rough: false };

  let candidates: number[] | null = null;
  for (const t of parts.flat().sort((a, b) => b.token.length - a.token.length)) {
    const set = await versesWith(t.token, t.exact);
    candidates = (candidates ?? [...set]).filter((id) => set.has(id));
    if (!candidates.length) break;
  }
  let ids = (candidates ?? []).filter((id) => !allowed || allowed.has(Math.floor(id / 1e7))).sort((a, b) => a - b);

  // A term that is one plain word is found exactly by the index; anything
  // more, and the phrase that ranks first, needs the verse itself.
  // A term with more than letters must be checked in the verse, however many.
  const plain = list.every((t) => /^[A-Za-z]+$/.test(t));
  const phrased = list.length > 1;
  const bookCount = new Set(ids.map((id) => Math.floor(id / 1e7))).size;

  if (!plain || (phrased && bookCount <= READ_BOOKS)) {
    const starts = list.map((t) => pattern(t));
    const whole = list.map((t) => pattern(t, true));
    const phrase = list.length > 1 ? pattern(list.join(' '), true) : null;
    const scored: [number, number][] = [];
    const texts = await verseTexts(ids);
    for (const id of ids) {
      const english = texts.get(id) ?? '';
      if (!starts.every((p) => p.test(english))) continue;
      let score = whole.filter((p) => p.test(english)).length;
      if (phrase?.test(english)) score += list.length + 1;
      scored.push([score, id]);
    }
    scored.sort((a, b) => b[0] - a[0] || a[1] - b[1]);
    return { ids: scored.map((s) => s[1]), total: scored.length, rough: false };
  }

  // Whole words from the index alone.
  const wholes = await Promise.all(list.map((t) => (/^[A-Za-z]+$/.test(t) ? postings(t.toLowerCase()).then((p) => new Set(p)) : null)));
  const score = (id: number) => wholes.filter((w) => w?.has(id)).length;
  const scores = new Map(ids.map((id) => [id, score(id)]));
  ids = ids.sort((a, b) => scores.get(b)! - scores.get(a)! || a - b);
  return { ids, total: ids.length, rough: phrased };
}

/** The English of each verse, read from the chapters they are in. */
export async function verseTexts(ids: number[]): Promise<Map<number, string>> {
  const chapters = new Map<string, number[]>();
  for (const id of ids) {
    const { book, chapter } = fromId(id);
    const k = `${book}.${chapter}`;
    (chapters.get(k) ?? chapters.set(k, []).get(k)!).push(id);
  }
  const out = new Map<number, string>();
  await Promise.all(
    [...chapters.keys()].map(async (k) => {
      const [b, c] = k.split('.').map(Number);
      const verses = await chapter(b, c).catch(() => []);
      const wanted = new Set(chapters.get(k));
      for (const v of verses) {
        const id = verseId(b, c, parseInt(v.label, 10));
        if (!wanted.has(id)) continue;
        out.set(id, out.has(id) ? `${out.get(id)} ${v.english}` : v.english);
      }
    }),
  );
  return out;
}

// People and places -----------------------------------------------------------

export interface NameUse extends Name {
  uses: number;
  first: Place | null;
  /** The first verse naming it, as a verse id: reading order. */
  firstId: number | null;
}

let names: Promise<NameUse[]> | null = null;
export function allNames() {
  names ??= load<[number, string, string, string, number | null, number | null, number, number | null][]>('names.json').then((rows) =>
    rows.map(([id, name, kind, summary, lat, lon, uses, first]) => ({
      id,
      // The source marks namesakes with underscores, as in Beth-horon_Lower.
      name: name.replaceAll('_', ' '),
      kind,
      summary,
      lat,
      lon,
      uses,
      first: first ? fromId(first) : null,
      firstId: first,
    })),
  );
  return names;
}

/** People and places whose name starts with [text]: an exact name first, then the most often named. */
export async function namesLike(text: string, limit = 20): Promise<NameUse[]> {
  const typed = text.trim().replace(/[%\\_]/g, '').toLowerCase();
  if (!typed) return [];
  const all = await allNames();
  return all
    .filter((n) => n.name.toLowerCase().startsWith(typed))
    .sort((a, b) => Number(b.name.toLowerCase() === typed) - Number(a.name.toLowerCase() === typed) || b.uses - a.uses)
    .slice(0, limit);
}

// Dictionaries ----------------------------------------------------------------

export interface Entry {
  term: string;
  source: 'Easton' | 'Smith';
  shard: string;
}

let entryList: Promise<Entry[]> | null = null;

/** Entries of Easton's and Smith's dictionaries whose heading starts with [prefix]. */
export async function dictionary(prefix: string, limit = 12): Promise<Entry[]> {
  const typed = prefix.trim().toLowerCase();
  entryList ??= load<[string, 'Easton' | 'Smith', string][]>('dict/terms.json').then((rows) => rows.map(([term, source, shard]) => ({ term, source, shard })));
  const all = await entryList;
  const out: Entry[] = [];
  for (const e of all) {
    if (e.term.toLowerCase().startsWith(typed)) out.push(e);
    if (out.length >= limit) break;
  }
  return out;
}

export async function entryBody(e: Entry): Promise<string> {
  const all = await load<Record<string, string>>(`dict/${e.shard}.json`);
  const body = all[`${e.source}|${e.term}`] ?? '';
  // Some entries repeat their heading as a first line.
  return body.replace(new RegExp(`^${escape(e.term)}\\s*`, 'i'), '');
}
