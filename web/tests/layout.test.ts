import { describe, expect, it } from 'vitest';
import { lines, letter } from '../src/lib/layout';

describe('verse layout', () => {
  it('sets running text as one line', () => {
    expect(lines('In the beginning.', null)).toEqual([{ level: 0, pieces: [{ text: 'In the beginning.' }] }]);
  });
  it('splits poetry into lines and places a note mark after its word', () => {
    const text = 'The LORD is my shepherd; I shall not want.';
    const out = lines(text, { l: [[0, 1], [25, 2]], n: [[24, 'See Revelation 7:17.']] });
    expect(out).toEqual([
      { level: 1, pieces: [{ text: 'The LORD is my shepherd;' }, { note: 0 }] },
      { level: 2, pieces: [{ text: 'I shall not want.' }] },
    ]);
  });
  it('leaves the marks out when notes are hidden', () => {
    const out = lines('Let there be light.', { n: [[5, 'x']] }, false);
    expect(out[0].pieces).toEqual([{ text: 'Let there be light.' }]);
  });
  it('names notes as the app does', () => {
    expect([letter(0), letter(25), letter(26), letter(27)]).toEqual(['a', 'z', 'aa', 'ab']);
  });
});
