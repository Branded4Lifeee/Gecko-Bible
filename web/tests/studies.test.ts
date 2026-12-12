// Studies of one's own: made from notes or a theme, shared as a link body, kept in backups and joined by sync.
import 'fake-indexeddb/auto';
import { beforeEach, describe, expect, it } from 'vitest';
import * as store from '../src/lib/user/store';
import { readBackup, writeBackup } from '../src/lib/user/backup';
import { mergeSync, EMPTY } from '../src/lib/user/merge';
import { fromNotes, fromTheme, shareBody, readBody, stepName, typedStep, saveStudy, studies, setStep, type MyStudy } from '../src/lib/studies';
import { resolveRef } from '../src/lib/refs';
import type { Book } from '../src/lib/data';

const mk = (id: number, name: string, chapters: number, code: string) => ({ id, name, chapters, code }) as unknown as Book;
const books = [mk(1, 'Genesis', 50, 'GEN'), mk(19, 'Psalms', 150, 'PSA'), mk(43, 'John', 21, 'JHN'), mk(45, 'Romans', 16, 'ROM')];

beforeEach(async () => {
  await store.closeForTests();
  indexedDB.deleteDatabase(store.DB_NAME);
});

describe('making a study', () => {
  it('takes notes from one folder or all, in Bible order', async () => {
    const note = (n: string, folder: string) => ({ highlight: null, bookmarked: false, note: n, folder });
    await store.saveMark(45, 8, 28, note('All things', 'Hope'));
    await store.saveMark(43, 3, 16, note('So loved', 'Hope'));
    await store.saveMark(1, 1, 1, note('In the beginning', ''));
    await store.saveMark(19, 23, 1, { ...note('', 'Hope'), highlight: 1 });
    const hope = await fromNotes(books, 'Hope', 'Hope');
    expect(hope.steps).toEqual([[43, 3, 16, 3, 16, 'So loved'], [45, 8, 28, 8, 28, 'All things']]);
    expect((await fromNotes(books, null, 'All')).steps.map((s) => s[0])).toEqual([1, 43, 45]);
  });
  it('takes a theme, and names passages', () => {
    const s = fromTheme('Grace', [{ book: 45, chapter: 3, verse: 24, endChapter: 3, endVerse: 26 }, { book: 19, chapter: 23, verse: 0, endChapter: 23, endVerse: 0 }]);
    expect(s.steps.map((x) => stepName(books, x))).toEqual(['Romans 3:24-26', 'Psalms 23']);
    expect(s.steps[0][5]).toBe('');
  });
  it('reads typed passages', () => {
    expect(typedStep('John 3:16-18', books, resolveRef)).toEqual([43, 3, 16, 3, 18, '']);
    expect(typedStep('rom 8 28', books, resolveRef)).toEqual([45, 8, 28, 8, 28, '']);
    expect(typedStep('Psalms 23', books, resolveRef)).toEqual([19, 23, 0, 23, 0, '']);
    expect(typedStep('nowhere 9', books, resolveRef)).toBeNull();
  });
});

describe('a shared study', () => {
  it('goes by book codes and comes back the same, leaving out what this version lacks', () => {
    const s = fromTheme('Grace', [{ book: 45, chapter: 3, verse: 24, endChapter: 3, endVerse: 26 }]);
    s.steps[0][5] = 'Freely given';
    s.intro = 'Start here';
    const body = shareBody(books, s);
    expect(body.steps).toEqual([['ROM', 3, 24, 3, 26, 'Freely given']]);
    const back = readBody(books, JSON.parse(JSON.stringify({ ...body, steps: [...body.steps, ['XYZ', 1, 1, 1, 1, ''], ['JHN', 99, 1, 99, 1, '']] })));
    expect(back).toEqual({ intro: 'Start here', steps: s.steps, skipped: 2 });
    expect(() => readBody(books, { v: 2 })).toThrow();
  });
});

describe('studies in backups and sync', () => {
  const study = (over: Partial<MyStudy>): MyStudy => ({ id: 'a', title: 'Grace', intro: '', steps: [[45, 3, 24, 3, 24, 'n']], share: '', from: '', step: 0, at: 1, ...over });
  it('are written and read back', async () => {
    const text = writeBackup({ ...EMPTY, studies: [study({ share: 'abcdefghij' })] });
    expect(readBackup(text).studies).toEqual([study({ share: 'abcdefghij' })]);
    expect(readBackup(writeBackup(EMPTY)).studies).toEqual([]);
    expect(readBackup('{"geckoBible":1,"marks":[]}').studies).toBeUndefined();
  });
  it('are not lost when a version without studies syncs', () => {
    const base = { ...EMPTY, studies: [study({})] };
    const oldApp = readBackup('{"geckoBible":1,"marks":[]}');
    expect(mergeSync(base, base, oldApp).data.studies).toEqual([study({})]);
    expect(mergeSync(base, { ...EMPTY, studies: [] }, oldApp).data.studies).toEqual([]);
  });
  it('restore and sync keep the newer copy and the furthest step', async () => {
    await saveStudy(study({}));
    const backup = await store.makeBackup();
    expect(readBackup(backup).studies?.[0].title).toBe('Grace');
    const m = mergeSync(EMPTY, { ...EMPTY, studies: [study({ title: 'Old', at: 1, step: 4 })] }, { ...EMPTY, studies: [study({ title: 'New', at: 9, step: 2 })] }).data;
    expect(m.studies).toEqual([study({ title: 'New', at: 9, step: 4 })]);
    await setStep('a', 3);
    expect((await studies())[0].step).toBe(3);
  });
});
