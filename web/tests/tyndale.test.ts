import { describe, expect, it } from 'vitest';
import { blocksOf, piecesOf, plainOf } from '../src/lib/tyndale';
import { differences } from '../src/lib/diff';

describe('tyndale markup', () => {
  it('splits blocks and inline styles', () => {
    expect(blocksOf('# Head\n- item\n> said\nplain').map((b) => b.kind)).toEqual(['heading', 'item', 'quotation', 'paragraph']);
    const p = piecesOf('<b>1:1</b> see <a r="58.1.1">John 1:1</a> &amp; <q>more</q>');
    expect(p.map((x) => x.text)).toEqual(['1:1', ' see ', 'John 1:1', ' ', '&', ' ', 'more']);
    expect(p[0].bold).toBe(true);
    expect(p[2].link).toEqual({ book: 58, chapter: 1, verse: 1 });
    expect(p[3].link).toBeNull();
    expect(p[6].quoted).toBe(true);
    expect(plainOf('<i>a</i>b')).toBe('ab');
  });
});

describe('word differences', () => {
  it('marks words not in the main text, ignoring case and punctuation', () => {
    expect(differences('For God so loved the world,', 'For God so loved the World that')).toEqual([
      ['For', false], ['God', false], ['so', false], ['loved', false], ['the', false], ['World', false], ['that', true],
    ]);
  });
});
