import { describe, expect, it } from 'vitest';
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { readRefs, stepVerses, themeSteps, type ThemePart } from '../src/lib/theme';

const data = join(__dirname, '..', 'public', 'data');

describe('follow a theme', () => {
  it('reads ranges and whole chapters', () => {
    expect(readRefs('43.3.16 43.3.16-3.18 19.23.0')).toEqual([
      { book: 43, chapter: 3, verse: 16, endChapter: 3, endVerse: 16 },
      { book: 43, chapter: 3, verse: 16, endChapter: 3, endVerse: 18 },
      { book: 19, chapter: 23, verse: 0, endChapter: 23, endVerse: 0 },
    ]);
  });

  it('lists each passage once, in the order of the books', () => {
    const parts: ThemePart[] = [
      [0, 'Of God', '', '45.5.8 1.3.15 45.5.8'],
      [1, 'In Christ', '', '43.1.14 1.1.1'],
    ];
    const steps = themeSteps(parts, [1, 43, 45]);
    expect(steps.map((s) => `${s.book}.${s.chapter}.${s.verse}`)).toEqual(['1.1.1', '1.3.15', '43.1.14', '45.5.8']);
  });

  it('reads verses next to each other as one passage', () => {
    const steps = themeSteps([[0, '', '', '1.2.16 1.2.17 1.2.19 1.2.18-2.20 1.3.0']], [1]);
    expect(steps.map((s) => `${s.chapter}:${s.verse}-${s.endVerse}`)).toEqual(['2:16-20', '3:0-0']);
  });

  it('shows a passage, or the start of a whole chapter', () => {
    expect(stepVerses({ book: 1, chapter: 1, verse: 3, endChapter: 1, endVerse: 5 }, 31)).toEqual([3, 4, 5]);
    expect(stepVerses({ book: 1, chapter: 1, verse: 0, endChapter: 1, endVerse: 0 }, 31)).toEqual([1, 2, 3, 4, 5, 6, 7, 8]);
    expect(stepVerses({ book: 1, chapter: 1, verse: 30, endChapter: 2, endVerse: 3 }, 31)).toEqual([30, 31]);
  });

  it('every topic in the exported data can be followed', () => {
    const dir = join(data, 'topics');
    let files: string[];
    try {
      files = readdirSync(dir).filter((f) => /^\d+\.json$/.test(f));
    } catch {
      return; // the data is built in CI before the tests
    }
    const books: { id: number }[] = JSON.parse(readFileSync(join(data, 'books.json'), 'utf8'));
    const ids = new Set(books.map((b) => b.id));
    const order = books.map((b) => b.id);
    for (const file of files) {
      const topics: Record<string, ThemePart[]> = JSON.parse(readFileSync(join(dir, file), 'utf8'));
      for (const parts of Object.values(topics)) {
        for (const s of themeSteps(parts, order)) expect(ids.has(s.book)).toBe(true);
      }
    }
  });
});
