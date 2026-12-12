import 'fake-indexeddb/auto';
import { describe, expect, it } from 'vitest';
import { findRefs, paragraphs, sermonSlides, prayFor } from '../src/lib/sermons';
import { getValue, type Prayer } from '../src/lib/user/store';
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

describe('sermon mode', () => {
  const name = (b: number, c: number, v: number) => `${books.find((x) => x.id === b)?.name} ${c}:${v}`;
  const fake = async (f: { book: number; chapter: number; first: number; last: number }) =>
    Array.from({ length: f.last - f.first + 1 }, (_, i) => ({ n: String(f.first + i), text: `verse ${f.chapter}:${f.first + i}` }));

  it('steps through the title, each point, then each verse typed in it', async () => {
    const slides = await sermonSlides({ title: 'Grace', text: '# Loved first\nJohn 3:16 and John 3:16 again\n\n- Saved by grace, Romans 8:28-29' }, books, name, fake);
    expect(slides).toEqual([
      { kind: 'title', text: 'Grace' },
      { kind: 'note', text: 'Loved first\nJohn 3:16 and John 3:16 again' },
      { kind: 'verse', text: 'verse 3:16', label: 'John 3:16' },
      { kind: 'note', text: 'Saved by grace, Romans 8:28-29' },
      { kind: 'verse', text: 'verse 8:28', label: 'Romans 8:28' },
      { kind: 'verse', text: 'verse 8:29', label: 'Romans 8:29' },
    ]);
    expect(paragraphs('a\n\n\nb\n- c')).toEqual(['a', 'b', '- c']);
    expect(await sermonSlides({ title: ' ', text: '' }, books, name, fake)).toEqual([]);
  });

  it('turns a line of the notes into a prayer waiting for an answer', async () => {
    const id = await prayFor('- For the sick in our town', 'From sermon notes: Grace, 2026-12-13', new Date(2026, 11, 13, 10));
    const all = (await getValue<Prayer[]>('prayers')) ?? [];
    expect(all.find((p) => p.id === id)).toMatchObject({ text: 'For the sick in our town', date: '2026-12-13', answered: '', note: 'From sermon notes: Grace, 2026-12-13' });
  });
});
