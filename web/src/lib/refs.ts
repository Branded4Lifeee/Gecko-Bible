// References as the app's lists write them (lib/data/refs.dart): plain ones
// such as "Matthew 13:3" and coded ones such as "AJ07 13" for Josephus.
import type { Book } from './data';
import type { Place } from './settings.svelte';
import { reference } from './search';

export function resolveRef(text: string, books: Book[]): Place | null {
  const plain = text.trim().replace(/\s*[–—-]\s*\d+(?::\d+)?$/, '');
  const coded = /^([A-Z0-9]{2,6})\s+(\d+)(?::(\d+))?$/.exec(plain);
  if (coded) {
    const book = books.find((b) => b.code === coded[1]);
    const chapter = Number(coded[2]);
    if (book && chapter >= 1 && chapter <= book.chapters) return coded[3] ? { book: book.id, chapter, verse: Number(coded[3]) } : { book: book.id, chapter };
  }
  return reference(plain, books);
}

/** A reference written the way people say it: "AJ12 7" becomes "Antiquities 12:7". */
export function spoken(text: string, books: Book[]): string {
  const p = resolveRef(text, books);
  if (!p) return text;
  const name = books.find((b) => b.id === p.book)?.name ?? '';
  const josephus = /^(Antiquities|Jewish War), Book (\d+)$/.exec(name);
  const verse = p.verse ? `:${p.verse}` : '';
  const said = josephus ? `${josephus[1]} ${josephus[2]}:${p.chapter}${verse}` : `${name} ${p.chapter}${verse}`;
  return said + (/[–—-]\s*\d+(?::\d+)?$/.exec(text.trim())?.[0] ?? '');
}

/** "John 3:16", or "Jude 4" in a book of one chapter. */
export function placeName(p: { book: number; chapter: number; verse?: number | null }, books: Book[]): string {
  const b = books.find((x) => x.id === p.book);
  if (!b) return '';
  if (!p.verse) return `${b.name} ${p.chapter}`;
  return b.chapters === 1 ? `${b.name} ${p.verse}` : `${b.name} ${p.chapter}:${p.verse}`;
}
