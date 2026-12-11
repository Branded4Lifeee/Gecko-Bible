// Tyndale Open Study Notes (lib/data/tyndale.dart, lib/study/tyndale_text.dart):
// notes on verses, each book's introduction, and articles on people and themes.
import { load } from './data';

export const TYNDALE_CREDIT =
  'Adapted from Tyndale Open Study Notes. The original work by Tyndale House Publishers is available for free at tyndaleopenresources.com. © 2022 Tyndale House Publishers, CC BY-SA 4.0. Formatting changed; the words are as published.';

export interface StudyNote {
  chapter: number;
  verse: number;
  endChapter: number;
  endVerse: number;
  body: string;
}

export interface BookIntro {
  purpose: string;
  author: string;
  date: string;
  setting: string;
  body: string;
}

export interface Article {
  id: number;
  kind: 'person' | 'theme';
  title: string;
  body: string;
}

interface TyndaleBook {
  notes: [number, number, number, number, string][];
  intro?: BookIntro;
}

const bookOf = (book: number) => load<TyndaleBook>(`tyndale/${book}.json`).catch(() => ({ notes: [] }) as TyndaleBook);

export const isRange = (n: StudyNote) => n.endChapter !== n.chapter || n.endVerse !== n.verse;

export function noteLabel(n: StudyNote): string {
  if (n.endChapter !== n.chapter) return `${n.chapter}:${n.verse}–${n.endChapter}:${n.endVerse}`;
  return n.endVerse === n.verse ? `${n.chapter}:${n.verse}` : `${n.chapter}:${n.verse}–${n.endVerse}`;
}

/** The notes on a verse: its own first, then wider passages starting there, then the rest. */
export async function notesAt(book: number, chapter: number, verse: number): Promise<StudyNote[]> {
  const { notes } = await bookOf(book);
  const found = notes
    .map(([c1, v1, c2, v2, body]) => ({ chapter: c1, verse: v1, endChapter: c2, endVerse: v2, body }))
    .filter((n) => {
      const afterStart = chapter > n.chapter || (chapter === n.chapter && verse >= n.verse);
      const beforeEnd = chapter < n.endChapter || (chapter === n.endChapter && verse <= n.endVerse);
      return afterStart && beforeEnd;
    });
  const starts = (n: StudyNote) => n.chapter === chapter && n.verse === verse;
  return [
    ...found.filter((n) => !isRange(n)),
    ...found.filter((n) => isRange(n) && starts(n)),
    ...found.filter((n) => isRange(n) && !starts(n)),
  ];
}

export async function intro(book: number): Promise<BookIntro | null> {
  return (await bookOf(book)).intro ?? null;
}

export function introFacts(i: BookIntro): [string, string][] {
  return ([['Purpose', i.purpose], ['Author', i.author], ['Date', i.date], ['Setting', i.setting]] as [string, string][]).filter(([, t]) => t);
}

let articleList: Promise<Article[]> | null = null;
export function articles(): Promise<Article[]> {
  articleList ??= load<[number, 'person' | 'theme', string, string][]>('tyndale/articles.json').then((rows) =>
    rows.map(([id, kind, title, body]) => ({ id, kind, title, body })),
  );
  return articleList;
}

// The markup: lines are paragraphs, "# " a heading, "- " an item, "> " a
// quotation; inline <b>, <i>, <q>, <sc>, <h> (Hebrew) and <a r="b.c.v">.
export type BlockKind = 'paragraph' | 'heading' | 'item' | 'quotation';
export interface Block {
  kind: BlockKind;
  text: string;
}
export interface Piece {
  text: string;
  bold: boolean;
  italic: boolean;
  quoted: boolean;
  capitals: boolean;
  hebrew: boolean;
  link: { book: number; chapter: number; verse: number } | null;
}

export function blocksOf(body: string): Block[] {
  return body
    .split('\n')
    .filter((line) => line.trim())
    .map((line) =>
      line.startsWith('# ')
        ? { kind: 'heading', text: line.slice(2) }
        : line.startsWith('- ')
          ? { kind: 'item', text: line.slice(2) }
          : line.startsWith('> ')
            ? { kind: 'quotation', text: line.slice(2) }
            : { kind: 'paragraph', text: line },
    );
}

const TAG = /<(\/?)(b|i|q|sc|h|a)(?: r="(\d+)\.(\d+)\.(\d+)")?>|&(amp|lt|gt);/g;
const ENTITY: Record<string, string> = { amp: '&', lt: '<', gt: '>' };

export function piecesOf(line: string): Piece[] {
  const pieces: Piece[] = [];
  let bold = 0, italic = 0, quoted = 0, capitals = 0, hebrew = 0;
  let link: Piece['link'] = null;
  let at = 0;
  const add = (text: string) => {
    if (text) pieces.push({ text, bold: bold > 0, italic: italic > 0, quoted: quoted > 0, capitals: capitals > 0, hebrew: hebrew > 0, link });
  };
  for (const m of line.matchAll(TAG)) {
    add(line.slice(at, m.index));
    at = m.index! + m[0].length;
    if (m[6]) {
      add(ENTITY[m[6]]);
      continue;
    }
    const step = m[1] === '/' ? -1 : 1;
    switch (m[2]) {
      case 'b': bold += step; break;
      case 'i': italic += step; break;
      case 'q': quoted += step; break;
      case 'sc': capitals += step; break;
      case 'h': hebrew += step; break;
      case 'a': link = step < 0 ? null : { book: +m[3], chapter: +m[4], verse: +m[5] }; break;
    }
  }
  add(line.slice(at));
  return pieces;
}

export const plainOf = (line: string) => piecesOf(line).map((p) => p.text).join('');
