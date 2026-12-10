// Search finds what the app's search finds (lib/data/bible_repository.dart),
// checked against a plain read of every verse.
import { beforeAll, describe, expect, it, vi } from 'vitest';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { reference, findVerses, terms, pattern, verseId, namesLike, dictionary, entryBody } from '../src/lib/search';
import { matchFeelings, needsUrgentHelp } from '../src/lib/feelings';

const dir = join(__dirname, '..', 'public', 'data');
const read = (p: string) => JSON.parse(readFileSync(join(dir, p), 'utf8'));
const have = existsSync(join(dir, 'search', 'words.json'));

type Raw = [string, string | null, string][][];

describe.skipIf(!have)('search', () => {
  let books: { id: number; name: string; chapters: number; section: string }[] = [];
  const all: { id: number; english: string }[] = [];

  beforeAll(() => {
    vi.stubGlobal('fetch', async (url: string) => {
      const path = String(url).replace(/^.*?\/data\//, '');
      const file = join(dir, path);
      if (!existsSync(file)) return new Response('', { status: 404 });
      return new Response(readFileSync(file), { status: 200 });
    });
    books = read('books.json');
    for (const b of books) {
      const text: Raw = read(`text/${b.id}.json`);
      text.forEach((ch, i) => {
        for (const [label, , english] of ch) all.push({ id: verseId(b.id, i + 1, parseInt(label, 10)), english });
      });
    }
  });

  /** find in lib/data/bible_repository.dart, over every verse. */
  function plain(text: string, allowed?: Set<number>) {
    const list = terms(text);
    const starts = list.map((t) => pattern(t));
    const whole = list.map((t) => pattern(t, true));
    const phrase = list.length > 1 ? pattern(list.join(' '), true) : null;
    const found: [number, number, number][] = [];
    all.forEach(({ id, english }, order) => {
      if (allowed && !allowed.has(Math.floor(id / 1e7))) return;
      if (!starts.every((p) => p.test(english))) return;
      let score = whole.filter((p) => p.test(english)).length;
      if (phrase?.test(english)) score += list.length + 1;
      found.push([score, order, id]);
    });
    found.sort((a, b) => b[0] - a[0] || a[1] - b[1]);
    return [...new Set(found.map((f) => f[2]))];
  }

  it('reads references as the app does', () => {
    expect(reference('John 3:16', books as never)).toEqual({ book: 58, chapter: 3, verse: 16 });
    expect(reference('jn 3', books as never)).toEqual({ book: 58, chapter: 3 });
    expect(reference('1 cor 13', books as never)?.chapter).toBe(13);
    expect(reference('Psalm 23', books as never)?.book).toBe(books.find((b) => b.name === 'Psalms')!.id);
    expect(reference('Genesis 51', books as never)).toBeNull();
    expect(reference('love', books as never)).toBeNull();
  });

  for (const q of ['anxious', 'Bethlehem', 'living water', '"living water"', 'jesus wept', "god's", 'anx', 'baptism', 'lamb of god', 'Enoch']) {
    it(`finds the same verses for ${q}`, async () => {
      const found = await findVerses(q);
      expect(found.rough).toBe(false);
      expect(found.ids).toEqual(plain(q));
    });
  }

  it('keeps to the chosen books', async () => {
    const nt = new Set(books.filter((b) => b.section === 'New Testament').map((b) => b.id));
    const found = await findVerses('shepherd', nt);
    expect(found.ids).toEqual(plain('shepherd', nt));
    expect(found.ids.length).toBeGreaterThan(5);
  });

  it('finds every verse even when too many to rank closely', async () => {
    const found = await findVerses('the lord');
    expect(found.rough).toBe(true);
    expect(new Set(found.ids)).toEqual(new Set(plain('the lord')));
  });

  it('finds people, places and dictionary entries', async () => {
    const names = await namesLike('bethlehem');
    expect(names[0].name.toLowerCase()).toContain('bethlehem');
    expect(names[0].first).not.toBeNull();
    const entries = await dictionary('baptism');
    expect(entries.map((e) => e.source)).toContain('Easton');
    expect((await entryBody(entries[0])).length).toBeGreaterThan(50);
  });

  it('reads feelings and danger as the app does', () => {
    expect(matchFeelings('I am so anxious')[0].name).toBe('Anxious');
    expect(matchFeelings('not anxious')).toHaveLength(0);
    expect(matchFeelings('not happy')[0].name).toBe('Sad');
    expect(matchFeelings('I lost my mom')[0].name).toBe('Grieving');
    expect(needsUrgentHelp('i want to die')).toBe(true);
    expect(needsUrgentHelp('living water')).toBe(false);
  });
});
