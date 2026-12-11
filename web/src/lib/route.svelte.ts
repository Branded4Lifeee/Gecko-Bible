// Addresses: /read/<book code>/<chapter>, such as /read/gen/1. Anything else
// opens the last place read.
import type { Book } from './data';
import type { Place } from './settings.svelte';
import { at, local } from './base';

export function parse(path: string, books: Book[]): Place | null {
  const m = /^\/read\/([a-z0-9]+)\/(\d+)(?:\/(\d+))?\/?$/i.exec(local(path));
  if (!m) return null;
  const book = books.find((b) => b.code.toLowerCase() === m[1].toLowerCase());
  const chapter = Number(m[2]);
  if (!book || chapter < 1 || chapter > book.chapters) return null;
  const verse = Number(m[3]);
  return verse ? { book: book.id, chapter, verse } : { book: book.id, chapter };
}

export function href(place: Place, books: Book[]): string {
  const b = books.find((x) => x.id === place.book);
  return at(`read/${(b?.code ?? 'gen').toLowerCase()}/${place.chapter}${place.verse ? `/${place.verse}` : ''}`);
}

/** The chapter after or before [place], running on into the next or last book. */
export function step(place: Place, by: 1 | -1, books: Book[]): Place | null {
  const i = books.findIndex((b) => b.id === place.book);
  if (i < 0) return null;
  const chapter = place.chapter + by;
  if (chapter >= 1 && chapter <= books[i].chapters) return { book: place.book, chapter };
  const next = books[i + by];
  if (!next) return null;
  return { book: next.id, chapter: by === 1 ? 1 : next.chapters };
}
