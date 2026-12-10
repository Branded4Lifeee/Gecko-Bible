// Study paths (lib/study/paths_content.dart, paths_screen.dart): readings in
// order, each with a note, a question and things to look into.
import { at } from './base';
import type { Book, Verse } from './data';
import { chapter as loadChapter } from './data';
import type { Place } from './settings.svelte';
import { getValue, setValue, pathSteps, type StepRow } from './user/store';

/** [kind, label, ...]: word (label, strong), place (name), compare (label, first, second), verse (reference). */
export type Look = ['word', string, string] | ['place', string] | ['compare', string, string, string] | ['verse', string];

export interface PathStep {
  title: string;
  read: string[];
  note: string;
  question: string;
  looks: Look[];
}

export interface StudyPath {
  /** Never changed once released: progress and answers are saved under it. */
  id: string;
  group: string;
  title: string;
  opening: string;
  steps: PathStep[];
}

let loaded: Promise<StudyPath[]> | null = null;
export function studyPaths(): Promise<StudyPath[]> {
  loaded ??= fetch(at('data/paths.json')).then((r) => {
    if (!r.ok) throw new Error(`paths: ${r.status}`);
    return r.json() as Promise<StudyPath[]>;
  });
  loaded.catch(() => (loaded = null));
  return loaded;
}

const BOOK_PATH = 'book.';

/** A path through one book, a chapter at a time. */
export function bookPath(book: Book): StudyPath {
  return {
    id: `${BOOK_PATH}${book.id}`,
    group: 'A book',
    title: `${book.name}, chapter by chapter`,
    opening: book.intro,
    steps: Array.from({ length: book.chapters }, (_, i) => ({
      title: book.chapters === 1 ? book.name : `Chapter ${i + 1}`,
      read: [`${book.name} ${i + 1}`],
      note: '',
      question: 'What stands out to you? Is there anything to look into?',
      looks: [],
    })),
  };
}

/** The path saved under [id], or null. */
export function findPath(paths: StudyPath[], books: Book[], id: string | null | undefined): StudyPath | null {
  if (!id) return null;
  if (id.startsWith(BOOK_PATH)) {
    const n = Number(id.slice(BOOK_PATH.length));
    const book = books.find((b) => b.id === n);
    return book ? bookPath(book) : null;
  }
  return paths.find((p) => p.id === id) ?? null;
}

/** "John 1:1-18", "John 3:16" or "Psalms 23", taken apart. The book's name is given in full. */
export function readingRange(books: Book[], reading: string): { place: Place; from: number; to: number } | null {
  const m = /^(.+?) (\d+)(?::(\d+)(?:-(\d+))?)?$/.exec(reading);
  if (!m) return null;
  const book = books.find((b) => b.name === m[1]);
  const chapter = Number(m[2]);
  if (!book || chapter < 1 || chapter > book.chapters) return null;
  const from = m[3] ? Number(m[3]) : null;
  const to = m[4] ? Number(m[4]) : from;
  return { place: from ? { book: book.id, chapter, verse: from } : { book: book.id, chapter }, from: from ?? 0, to: to ?? 1000 };
}

/** The verses of one reading. A reading from the first verse takes a psalm's heading with it. */
export async function readingVerses(books: Book[], reading: string): Promise<Verse[]> {
  const r = readingRange(books, reading);
  if (!r) return [];
  const from = r.from <= 1 ? 0 : r.from;
  const all = await loadChapter(r.place.book, r.place.chapter);
  return all.filter((v) => {
    const n = parseInt(v.label, 10);
    return n >= from && n <= r.to;
  });
}

/** How many steps are done, and the first that is not ([steps] once all are done). */
export function progress(saved: Map<number, StepRow>, path: StudyPath): { done: number; next: number } {
  let done = 0;
  let next: number | null = null;
  path.steps.forEach((_, i) => {
    if (saved.get(i)?.done) done++;
    else next ??= i;
  });
  return { done, next: next ?? path.steps.length };
}

export const activePath = () => getValue<string>('activePath');
export const setActivePath = (id: string) => setValue('activePath', id);
export { pathSteps };
