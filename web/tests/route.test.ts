import { describe, expect, it } from 'vitest';
import { parse, href, step } from '../src/lib/route.svelte';
import type { Book } from '../src/lib/data';
import { at } from '../src/lib/base';

const b = (id: number, code: string, chapters: number): Book => ({
  id, code, name: code, section: '', chapters, intro: '', canons: '', date: '', from: null, to: null,
});
const books = [b(1, 'GEN', 50), b(2, 'EXO', 40), b(82, '1EN', 108)];

describe('addresses', () => {
  it('reads and writes a place', () => {
    expect(parse(at('read/gen/3'), books)).toEqual({ book: 1, chapter: 3 });
    expect(parse(at('read/1EN/108/'), books)).toEqual({ book: 82, chapter: 108 });
    expect(href({ book: 82, chapter: 5 }, books)).toBe(at('read/1en/5'));
  });
  it('refuses places that do not exist', () => {
    expect(parse(at('read/gen/51'), books)).toBeNull();
    expect(parse(at('read/xyz/1'), books)).toBeNull();
    expect(parse('/', books)).toBeNull();
  });
  it('runs on between books', () => {
    expect(step({ book: 1, chapter: 50 }, 1, books)).toEqual({ book: 2, chapter: 1 });
    expect(step({ book: 2, chapter: 1 }, -1, books)).toEqual({ book: 1, chapter: 50 });
    expect(step({ book: 1, chapter: 1 }, -1, books)).toBeNull();
    expect(step({ book: 82, chapter: 108 }, 1, books)).toBeNull();
  });
});
