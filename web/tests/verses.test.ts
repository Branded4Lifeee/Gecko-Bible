// The verse of the day and the passage lookup that other websites and the
// browser add-on use (worker/verses.ts, addon/names.json).
import { describe, expect, it } from 'vitest';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { ALIASES, parsePassage } from '../worker/verses';
import NAMES from '../addon/names.json';

const data = join(__dirname, '..', 'public', 'data');
const have = existsSync(join(data, 'daily.json'));
const read = (f: string) => (have ? JSON.parse(readFileSync(join(data, f), 'utf8')) : []);
const books = read('books.json');
const daily = read('daily.json') as [string, string, string, number, number][];

const at = (text: string) => {
  const p = parsePassage(text, books);
  return p && `${p.book.name} ${p.chapter}:${p.from ?? '-'}-${p.to ?? '-'}`;
};

describe.skipIf(!have)('passages', () => {
  it('reads the usual ways of writing a reference', () => {
    expect(at('John 3:16')).toBe('John 3:16-16');
    expect(at('Jn 3.16')).toBe('John 3:16-16');
    expect(at('1 Cor. 13:4-7')).toBe('1 Corinthians 13:4-7');
    expect(at('1Cor 13:4–7')).toBe('1 Corinthians 13:4-7');
    expect(at('First John 4:8')).toBe('1 John 4:8-8');
    expect(at('II Kings 2:11')).toBe('2 Kings 2:11-11');
    expect(at('Ps 23')).toBe('Psalms 23:---');
    expect(at('Psalm 23:1')).toBe('Psalms 23:1-1');
    expect(at('Song of Solomon 8:7')).toBe('Song 8:7-7');
    expect(at('Jude 3')).toBe('Jude 1:3-3');
    expect(at('Tobit 1:1')).toBe('Tobit 1:1-1');
    expect(at('Phil 4:13')).toBe('Philippians 4:13-13');
    expect(at('Col 3:23')).toBe('Colossians 3:23-23');
  });
  it('turns away what is not a passage', () => {
    expect(at('Hello 1:1')).toBeNull();
    expect(at('John 22:1')).toBeNull();
    expect(at('John 3:16-10')).toBeNull();
    expect(at('')).toBeNull();
  });
  it('names only books the site has', () => {
    const names = new Set(books.map((b: { name: string }) => b.name));
    for (const name of Object.keys(NAMES)) expect(names.has(name), name).toBe(true);
    for (const name of ALIASES.values()) expect(names.has(name), name).toBe(true);
  });
});

describe.skipIf(!have)('verse of the day', () => {
  it('has every verse of the app list, each with its words', () => {
    expect(daily.length).toBeGreaterThan(200);
    for (const [ref, text, code, chapter, verse] of daily) {
      expect(text.length, ref).toBeGreaterThan(10);
      const book = books.find((b: { code: string }) => b.code === code);
      expect(book, ref).toBeTruthy();
      expect(chapter).toBeGreaterThanOrEqual(1);
      expect(verse).toBeGreaterThanOrEqual(1);
    }
    expect(new Set(daily.map((d) => d[0])).size).toBe(daily.length);
  });
  it('drops quotation marks a verse leaves open', () => {
    const romans = daily.find((d) => d[0] === 'Romans 10:9')!;
    expect(romans[1].startsWith('…that')).toBe(true);
  });
});
