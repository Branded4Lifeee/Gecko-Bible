// Checks the exported files (tool/build_web_data.py) hold what the app holds.
import { describe, expect, it } from 'vitest';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

const dir = join(__dirname, '..', 'public', 'data');
const read = (p: string) => JSON.parse(readFileSync(join(dir, p), 'utf8'));
const have = existsSync(join(dir, 'books.json'));

describe.skipIf(!have)('exported data', () => {
  it('has all 232 books, in order, with unique codes', () => {
    const books = read('books.json');
    expect(books).toHaveLength(232);
    expect(books[0].name).toBe('Genesis');
    expect(new Set(books.map((b: { code: string }) => b.code.toLowerCase())).size).toBe(232);
  });
  it('has every chapter of every book, none empty', () => {
    for (const b of read('books.json')) {
      const text = read(`text/${b.id}.json`);
      expect(text, b.name).toHaveLength(b.chapters);
      for (const [i, ch] of text.entries()) expect(ch.length, `${b.name} ${i + 1}`).toBeGreaterThan(0);
    }
  });
  it('keeps the original under the verse', () => {
    const gen = read('text/1.json');
    expect(gen[0][0][2]).toBe('In the beginning God created the heavens and the earth.');
    expect(gen[0][0][4]).toBe('he');
    const john = read('text/58.json');
    expect(john[0][0][4]).toBe('el');
  });
  it('keeps the King James apart from the other translations', () => {
    expect(existsSync(join(dir, 'kjv', '1.json'))).toBe(true);
    expect(existsSync(join(dir, 'tr', 'kjv'))).toBe(false);
    expect(readdirSync(join(dir, 'tr')).sort()).toEqual(['asv', 'french', 'german', 'italian', 'spanish', 'vietnamese']);
  });
});
