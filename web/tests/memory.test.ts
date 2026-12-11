import { describe, expect, it } from 'vitest';
import { gapsIn, initials, shuffled } from '../src/lib/memory';

describe('learning by heart', () => {
  it('leaves out about one in four longer words, spread through, at most six', () => {
    const text = 'For God so loved the world, that he gave his only begotten Son.';
    // Longer words: For God loved the world that gave his only begotten Son = 11, so 3 gaps.
    expect(gapsIn(text).map((g) => g.word)).toEqual(['God', 'that', 'begotten']);
    expect(gapsIn('a b c')).toEqual([]);
    expect(gapsIn('Jesus wept.').map((g) => g.word)).toEqual(['wept']);
    expect(gapsIn('word '.repeat(60)).length).toBe(6);
  });

  it('keeps first letters and punctuation', () => {
    expect(initials('The Lord is my shepherd; I shall not want.')).toBe('T L i m s; I s n w.');
    expect(initials('Don’t fear.')).toBe('D f.');
  });

  it('shuffles the same way each time for the same verse', () => {
    expect(shuffled(5, 43003016)).toEqual(shuffled(5, 43003016));
    expect([...shuffled(5, 7)].sort()).toEqual([0, 1, 2, 3, 4]);
  });
});

import { wordsOf } from '../src/lib/memory';
describe('word order', () => {
  it('offers short verses only', () => {
    expect(wordsOf('Jesus wept.')).toEqual([]);
    expect(wordsOf('For God so loved the world').length).toBe(6);
    expect(wordsOf(Array(40).fill('word').join(' '))).toEqual([]);
  });
});
