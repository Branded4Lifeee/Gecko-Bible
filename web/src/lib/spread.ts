// The same word across the whole Bible: where the verses that use an original
// word fall, chapter by chapter from Genesis to Revelation, book by book, and
// the places those verses name. The app shows the same (lib/study/word_heat.dart,
// lib/study/word_screen.dart).
import type { Book, Name } from './data';

export type Use = { book: number; chapter: number; verse: number };

/** The books on the strip, in Bible order: the Protestant canon, and any other book that uses the word. */
export function stripBooks(books: Book[], uses: Use[]): Book[] {
  const used = new Set(uses.map((u) => u.book));
  return books.filter((b) => b.chapters > 0 && (b.canons.includes('P') || used.has(b.id)));
}

/** How many verses use the word, by "book.chapter". */
export function chapterCounts(uses: Use[]): Map<string, number> {
  const out = new Map<string, number>();
  for (const u of uses) out.set(`${u.book}.${u.chapter}`, (out.get(`${u.book}.${u.chapter}`) ?? 0) + 1);
  return out;
}

/** Every book that uses the word, in Bible order, with how many verses. */
export function byBook(uses: Use[], books: Book[]): { book: Book; n: number }[] {
  const n = new Map<number, number>();
  for (const u of uses) n.set(u.book, (n.get(u.book) ?? 0) + 1);
  return books.filter((b) => n.has(b.id)).map((book) => ({ book, n: n.get(book.id)! }));
}

/** One bar for each chapter along a strip [width] wide, with a small gap between books. */
export function bars(books: Book[], counts: Map<string, number>, width: number, gap = 1.5) {
  const cells = books.reduce((s, b) => s + b.chapters, 0);
  const cell = (width - gap * Math.max(0, books.length - 1)) / Math.max(1, cells);
  const top = Math.max(1, ...counts.values());
  const out: { book: number; chapter: number; x: number; w: number; n: number; level: number }[] = [];
  let at = 0;
  books.forEach((b, i) => {
    for (let c = 1; c <= b.chapters; c++) {
      const n = counts.get(`${b.id}.${c}`) ?? 0;
      out.push({ book: b.id, chapter: c, x: (at + c - 1) * cell + i * gap, w: cell, n, level: n ? 0.35 + 0.65 * Math.sqrt(n / top) : 0 });
    }
    at += b.chapters;
  });
  return out;
}

/**
 * The places that can be put on a map named in those verses, the most often
 * named first, with how many of the verses name each. A very common word is
 * looked at in [most] verses spread evenly through its uses, so it stays quick.
 */
export async function wordPlaces(uses: Use[], namesIn: (book: number, chapter: number, verse: number) => Promise<{ named: Name[] }>, most = 1500): Promise<{ name: Name; n: number }[]> {
  const found = new Map<number, { name: Name; n: number }>();
  const step = Math.max(1, uses.length / most);
  const picked = uses.length <= most ? uses : Array.from({ length: most }, (_, i) => uses[Math.floor(i * step)]);
  for (const u of picked) {
    for (const name of (await namesIn(u.book, u.chapter, u.verse)).named) {
      if (name.lat == null || name.lon == null) continue;
      const had = found.get(name.id);
      found.set(name.id, { name, n: (had?.n ?? 0) + 1 });
    }
  }
  return [...found.values()].sort((a, b) => b.n - a.n || a.name.name.localeCompare(b.name.name));
}
