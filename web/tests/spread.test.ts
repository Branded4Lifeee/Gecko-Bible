import { describe, expect, it } from 'vitest';
import { stripBooks, chapterCounts, byBook, bars, wordPlaces } from '../src/lib/spread';
import type { Book, Name } from '../src/lib/data';

const mk = (id: number, name: string, chapters: number, canons = 'JPCOE') => ({ id, name, chapters, canons }) as unknown as Book;
const books = [mk(1, 'Genesis', 50), mk(40, 'Tobit', 14, 'COE'), mk(41, 'Judith', 16, 'COE'), mk(58, 'John', 21)];
const uses = [
  { book: 58, chapter: 3, verse: 16 },
  { book: 58, chapter: 3, verse: 17 },
  { book: 1, chapter: 1, verse: 1 },
  { book: 41, chapter: 2, verse: 4 },
];

describe('the same word across the whole Bible', () => {
  it('lays out the canon, and any other book that uses the word', () => {
    expect(stripBooks(books, uses).map((b) => b.name)).toEqual(['Genesis', 'Judith', 'John']);
  });

  it('counts verses by chapter and by book, in Bible order', () => {
    expect(chapterCounts(uses).get('58.3')).toBe(2);
    expect(byBook(uses, books).map((x) => [x.book.name, x.n])).toEqual([['Genesis', 1], ['Judith', 1], ['John', 2]]);
  });

  it('gives each chapter a bar, brightest where it is used most', () => {
    const shown = stripBooks(books, uses);
    const b = bars(shown, chapterCounts(uses), 1000);
    expect(b).toHaveLength(50 + 16 + 21);
    expect(b.at(-1)!.x + b.at(-1)!.w).toBeCloseTo(1000, 5);
    const john3 = b.find((x) => x.book === 58 && x.chapter === 3)!;
    const gen1 = b.find((x) => x.book === 1 && x.chapter === 1)!;
    expect(john3.level).toBe(1);
    expect(gen1.level).toBeGreaterThan(0);
    expect(gen1.level).toBeLessThan(1);
    expect(b.find((x) => x.book === 1 && x.chapter === 2)!.level).toBe(0);
  });

  it('finds the places on the map that those verses name, most named first', async () => {
    const place = (id: number, name: string, lat: number | null) => ({ id, name, kind: 'Place', summary: '', lat, lon: lat }) as Name;
    const jerusalem = place(1, 'Jerusalem', 31.7);
    const names: Record<string, Name[]> = {
      '58.3.16': [jerusalem, place(2, 'Nowhere', null)],
      '58.3.17': [jerusalem, place(3, 'Bethany', 31.77)],
    };
    const found = await wordPlaces(uses, async (b, c, v) => ({ named: names[`${b}.${c}.${v}`] ?? [] }));
    expect(found.map((p) => [p.name.name, p.n])).toEqual([['Jerusalem', 2], ['Bethany', 1]]);
    expect(await wordPlaces(uses, async (b, c, v) => ({ named: names[`${b}.${c}.${v}`] ?? [] }), 1)).toHaveLength(1);
  });
});
