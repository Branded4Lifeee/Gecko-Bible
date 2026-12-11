import { describe, expect, it } from 'vitest';
import { findRefs } from '../src/lib/sermons';
import { readBackup, writeBackup } from '../src/lib/user/backup';
import type { Book } from '../src/lib/data';

const mk = (id: number, name: string, chapters: number) => ({ id, name, chapters, code: name.slice(0, 3).toUpperCase() }) as unknown as Book;
const books = [mk(43, 'John', 21), mk(45, 'Romans', 16), mk(46, '1 Corinthians', 16), mk(19, 'Psalms', 150)];

describe('references typed in notes', () => {
  it('finds verses, ranges and whole chapters', () => {
    const f = findRefs('We read in John 3:16 and Romans 8:28-30, then 1 Corinthians 13.', books);
    expect(f.map((x) => [x.book, x.chapter, x.first, x.last])).toEqual([[43, 3, 16, 16], [45, 8, 28, 30], [46, 13, 0, 0]]);
  });
  it('skips numbers that are not references', () => {
    expect(findRefs('There were 12 men and 5 loaves; at 3:16 pm.', books)).toEqual([]);
  });
  it('finds a book after other words', () => {
    expect(findRefs('As we see in Psalm 23', books)[0]?.chapter).toBe(23);
    expect(findRefs('see Psalms 23:1', books)[0]?.chapter).toBe(23);
  });
});

describe('sermons in a backup', () => {
  it('are kept and read back, and an old backup has none', () => {
    const base = readBackup('{"geckoBible":1,"marks":[]}');
    expect(base.sermons).toEqual([]);
    const text = writeBackup({ ...base, sermons: [{ id: 'a1', title: 'Grace', date: '2026-12-13', text: 'John 3:16', at: 5 }] });
    expect(readBackup(text).sermons).toEqual([{ id: 'a1', title: 'Grace', date: '2026-12-13', text: 'John 3:16', at: 5 }]);
    expect(JSON.parse(writeBackup(base)).sermons).toBeUndefined();
  });
});
