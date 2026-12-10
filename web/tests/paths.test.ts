// Study paths: every reading opens a real passage, and progress counts as the app does.
import { beforeAll, describe, expect, it, vi } from 'vitest';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { studyPaths, readingRange, bookPath, findPath, progress, type StudyPath } from '../src/lib/paths';
import type { Book } from '../src/lib/data';

const dir = join(__dirname, '..', 'public', 'data');
const have = existsSync(join(dir, 'paths.json'));

describe.skipIf(!have)('study paths', () => {
  let paths: StudyPath[];
  let books: Book[];
  beforeAll(async () => {
    vi.stubGlobal('fetch', async (url: string) => {
      const file = join(dir, String(url).replace(/^.*?\/data\//, ''));
      return existsSync(file) ? new Response(readFileSync(file)) : new Response('', { status: 404 });
    });
    paths = await studyPaths();
    books = JSON.parse(readFileSync(join(dir, 'books.json'), 'utf8'));
  });

  it('reads every path, and every reading and verse to look at is in the Bible', () => {
    expect(paths.map((p) => p.id)).toEqual(['new', 'left-out', 'enoch', 'more-books', 'abraham', 'david', 'paul', 'prayer', 'forgiveness', 'worry', 'words']);
    for (const p of paths) {
      for (const s of p.steps) {
        for (const r of s.read) expect(readingRange(books, r), `${p.id}: ${r}`).not.toBeNull();
        for (const l of s.looks) {
          if (l[0] === 'verse') expect(readingRange(books, l[1]), l[1]).not.toBeNull();
          if (l[0] === 'compare') for (const r of [l[2], l[3]]) expect(readingRange(books, r), r).not.toBeNull();
        }
      }
    }
  });

  it('a book path has a step for each chapter, and counts progress', () => {
    const ruth = books.find((b) => b.name === 'Ruth')!;
    const p = bookPath(ruth);
    expect(p.steps).toHaveLength(4);
    expect(findPath(paths, books, `book.${ruth.id}`)?.title).toBe('Ruth, chapter by chapter');
    expect(progress(new Map([[0, { done: true, answer: '' }], [2, { done: true, answer: '' }]]), p)).toEqual({ done: 2, next: 1 });
    expect(progress(new Map([0, 1, 2, 3].map((i) => [i, { done: true, answer: '' }])), p)).toEqual({ done: 4, next: 4 });
  });
});
