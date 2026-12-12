// Sermon and teaching notes: plain text kept on the device, with verses typed
// as references (John 3:16, Romans 8:28-30) that open out under the paragraph.
// Kept in a backup with everything else.
import { getValue, setValue, type Sermon, type Prayer } from './user/store';
import type { Book } from './data';
import { chapter as loadChapter } from './data';
import { reference } from './search';

export type { Sermon };

const KEY = 'sermons';

export async function sermons(): Promise<Sermon[]> {
  return ((await getValue<Sermon[]>(KEY)) ?? []).slice().sort((a, b) => b.date.localeCompare(a.date) || b.at - a.at);
}

export const newId = () => Array.from(crypto.getRandomValues(new Uint8Array(8)), (b) => (b % 36).toString(36)).join('');

export async function saveSermon(s: Sermon) {
  const all = (await getValue<Sermon[]>(KEY)) ?? [];
  const i = all.findIndex((x) => x.id === s.id);
  const next = { ...s, at: Date.now() };
  if (i < 0) all.push(next);
  else all[i] = next;
  await setValue(KEY, all);
}

export async function deleteSermon(id: string) {
  await setValue(KEY, ((await getValue<Sermon[]>(KEY)) ?? []).filter((x) => x.id !== id));
}

export interface Found {
  book: number;
  chapter: number;
  first: number;
  last: number;
  /** What was typed. */
  text: string;
  /** Where it starts, in the text typed. */
  at: number;
}

/** The references typed in [text]: "John 3:16", "1 Cor 13", "Rom 8:28-30". A chapter alone is the whole chapter. */
export function findRefs(text: string, books: Book[]): Found[] {
  const out: Found[] = [];
  const num = /(\d{1,3})(?:\s*:\s*(\d{1,3})(?:\s*[-–]\s*(\d{1,3}))?)?(?![\d:])/g;
  for (const m of text.matchAll(num)) {
    const before = text.slice(0, m.index);
    // Up to three words before the number are the book's name, the fewest that make a book.
    const words = [...before.matchAll(/[A-Za-z0-9]+\.?/g)].slice(-4);
    for (let k = Math.min(3, words.length); k >= 1; k--) {
      const picked = words.slice(-k);
      const name = picked.map((w) => w[0]).join(' ');
      // Only the end of the text before the number counts: nothing but spaces between.
      if (before.slice((picked[k - 1].index ?? 0) + picked[k - 1][0].length).trim() !== '') continue;
      if (!/[A-Za-z]/.test(name)) continue;
      const verse = m[2];
      const place = reference(`${name} ${m[1]}${verse ? `:${verse}` : ''}`, books);
      if (!place) continue;
      const first = place.verse ?? 0;
      const last = m[3] ? Number(m[3]) : first;
      const start = picked[0].index ?? 0;
      out.push({ book: place.book, chapter: place.chapter, first, last: last < first ? first : last, text: text.slice(start, (m.index ?? 0) + m[0].length), at: start });
      break;
    }
  }
  return out;
}

/** The verses a reference points to, from the chapter's text. A chapter alone gives its first twelve verses. */
export async function versesOf(f: Found): Promise<{ n: string; text: string }[]> {
  const ch = await loadChapter(f.book, f.chapter).catch(() => []);
  const whole = f.first === 0;
  const out: { n: string; text: string }[] = [];
  for (const v of ch) {
    const n = parseInt(v.label, 10);
    if (!n || !v.english.trim()) continue;
    const through = Number(/-(\d+)$/.exec(v.label)?.[1] ?? n);
    if (whole ? out.length < 12 : n <= f.last && through >= f.first) out.push({ n: v.label, text: v.english.trim() });
  }
  return out;
}

/** The paragraphs of a set of notes, as Read with verses shows them. */
export const paragraphs = (text: string) =>
  text
    .split(/\n{2,}|\n(?=#|- )/)
    .map((t) => t.trim())
    .filter(Boolean);

/** One screen of a sermon on the presenter: the title, a point from the notes, or one verse. */
export type Slide = { kind: 'title' | 'note'; text: string } | { kind: 'verse'; text: string; label: string };

/**
 * A sermon as screens to step through: its title, then each paragraph followed
 * by every verse typed in it, one verse a screen. [name] gives the reference of
 * a verse, such as "John 3:16".
 */
export async function sermonSlides(
  s: Pick<Sermon, 'title' | 'text'>,
  books: Book[],
  name: (book: number, chapter: number, verse: number) => string,
  verses: (f: Found) => Promise<{ n: string; text: string }[]> = versesOf,
): Promise<Slide[]> {
  const out: Slide[] = [];
  if (s.title.trim()) out.push({ kind: 'title', text: s.title.trim() });
  for (const para of paragraphs(s.text)) {
    out.push({ kind: 'note', text: para.replace(/^(#+|-)\s*/, '') });
    const seen = new Set<string>();
    for (const f of findRefs(para, books)) {
      const k = `${f.book}.${f.chapter}.${f.first}.${f.last}`;
      if (seen.has(k)) continue;
      seen.add(k);
      for (const v of await verses(f)) out.push({ kind: 'verse', text: v.text.replace(/\s+/g, ' '), label: name(f.book, f.chapter, parseInt(v.n, 10)) });
    }
  }
  return out;
}

/**
 * Turns a line of sermon notes into a prayer in the journal, waiting to be
 * answered, with [note] saying where it came from. Gives back its id.
 */
export async function prayFor(text: string, note: string, now = new Date()): Promise<string> {
  const id = newId();
  const mine = (await getValue<Prayer[]>('prayers')) ?? [];
  const date = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate()).padStart(2, '0')}`;
  await setValue('prayers', [...mine, { id, text: text.replace(/^(#+|-)\s*/, '').trim(), date, answered: '', note, at: now.getTime() }]);
  return id;
}
