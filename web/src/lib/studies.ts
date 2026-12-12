// Studies of the reader's own: passages in order, each with a note, made from
// their notes, from a theme followed through the Bible, or by hand, and shared
// by a branded4life.net/s/ link that anyone can open and follow step by step.
// Kept in kv `studies` (in backups and sync, as MyStudy).
import type { Book } from './data';
import { getValue, setValue, allMarks, type MyStudy } from './user/store';
import { makeShare, updateShare, canEdit, type Share } from './shares';
import type { ThemeStep } from './theme';
import { msg } from './i18n/msg';

export type { MyStudy };
export type Step = MyStudy['steps'][number];

const KEY = 'studies';
const MOST_STEPS = 2000;
const LONGEST_NOTE = 20000;

export async function studies(): Promise<MyStudy[]> {
  return (await getValue<MyStudy[]>(KEY)) ?? [];
}
export async function getStudy(id: string): Promise<MyStudy | undefined> {
  return (await studies()).find((s) => s.id === id);
}
export async function saveStudy(study: MyStudy) {
  const all = await studies();
  const i = all.findIndex((s) => s.id === study.id);
  // A plain copy: the study may be a page's live state, which IndexedDB cannot keep.
  const next: MyStudy = { ...(JSON.parse(JSON.stringify(study)) as MyStudy), at: Date.now() };
  if (i < 0) all.push(next);
  else all[i] = next;
  await setValue(KEY, all);
  return next;
}
export async function deleteStudy(id: string) {
  await setValue(KEY, (await studies()).filter((s) => s.id !== id));
}
/** Only the step reached changes: no new "changed" time, so sync keeps the newer words. */
export async function setStep(id: string, step: number) {
  const all = await studies();
  const s = all.find((x) => x.id === id);
  if (!s || s.step === step) return;
  s.step = step;
  await setValue(KEY, all);
}

const newId = () => `s${Date.now().toString(36)}${Math.floor(Math.random() * 1296).toString(36)}`;

export function blank(title: string, steps: Step[] = [], intro = ''): MyStudy {
  return { id: newId(), title, intro, steps, share: '', from: '', step: 0, at: Date.now() };
}

/** Bible order: the order the books are listed in. */
function sorter(books: Book[]) {
  const rank = new Map(books.map((b, i) => [b.id, i]));
  return (a: Step, b: Step) => (rank.get(a[0]) ?? 1e6) - (rank.get(b[0]) ?? 1e6) || a[1] - b[1] || a[2] - b[2];
}

/** The folders the reader's notes are kept in, with how many notes each has ('' is no folder). */
export async function noteFolders(): Promise<{ folder: string; count: number }[]> {
  const counts = new Map<string, number>();
  for (const r of await allMarks()) if (r.note.trim()) counts.set(r.folder, (counts.get(r.folder) ?? 0) + 1);
  return [...counts].map(([folder, count]) => ({ folder, count })).sort((a, b) => a.folder.localeCompare(b.folder));
}

/** A study of the reader's notes (in one folder, or all of them when null), in Bible order. */
export async function fromNotes(books: Book[], folder: string | null, title: string): Promise<MyStudy> {
  const steps: Step[] = [];
  for (const r of await allMarks()) {
    if (!r.note.trim() || (folder !== null && r.folder !== folder)) continue;
    steps.push([r.book, r.chapter, r.verse, r.chapter, r.verse, r.note]);
  }
  return blank(title, steps.sort(sorter(books)));
}

/** A study of a theme's passages, in the order they come, with room for a note on each. */
export function fromTheme(title: string, steps: ThemeStep[]): MyStudy {
  return blank(
    title,
    steps.map((s) => [s.book, s.chapter, s.verse, s.endChapter, s.endVerse, '']),
    '',
  );
}

/** What a step is called, such as "John 3:16-18" or "Psalm 23". */
export function stepName(books: Book[], s: Step): string {
  const [book, chapter, verse, endChapter, endVerse] = s;
  const name = books.find((b) => b.id === book)?.name ?? '';
  if (verse === 0) return endChapter === chapter ? `${name} ${chapter}` : `${name} ${chapter}-${endChapter}`;
  if (endChapter !== chapter) return endVerse === 0 ? `${name} ${chapter}:${verse}-${endChapter}` : `${name} ${chapter}:${verse}-${endChapter}:${endVerse}`;
  return endVerse === verse || endVerse === 0 ? `${name} ${chapter}:${verse}` : `${name} ${chapter}:${verse}-${endVerse}`;
}

// Sharing --------------------------------------------------------------------

/** The body of a "study" share. Books go by their codes, as share codes do, so the app can read them. */
export interface StudyBody {
  v: 1;
  intro: string;
  steps: [string, number, number, number, number, string][];
}

export function shareBody(books: Book[], s: MyStudy): StudyBody {
  const code = new Map(books.map((b) => [b.id, b.code]));
  return {
    v: 1,
    intro: s.intro,
    steps: s.steps.filter((x) => code.has(x[0])).map(([b, c, v, ec, ev, note]) => [code.get(b)!, c, v, ec, ev, note]),
  };
}

/** The steps in a shared study, leaving out books this version does not have. */
export function readBody(books: Book[], body: unknown): { intro: string; steps: Step[]; skipped: number } {
  const b = body as Partial<StudyBody> | null;
  if (!b || typeof b !== 'object' || b.v !== 1 || !Array.isArray(b.steps)) throw new Error(msg('This study could not be read.'));
  const byCode = new Map(books.map((x) => [x.code, x]));
  const int = (n: unknown): n is number => typeof n === 'number' && Number.isInteger(n) && n >= 0;
  const steps: Step[] = [];
  let skipped = 0;
  for (const x of b.steps.slice(0, MOST_STEPS)) {
    if (!Array.isArray(x) || x.length !== 6) continue;
    const [code, c, v, ec, ev, note] = x;
    const book = typeof code === 'string' ? byCode.get(code) : undefined;
    if (!book || !int(c) || !int(v) || !int(ec) || !int(ev) || c < 1 || c > book.chapters || typeof note !== 'string') {
      skipped++;
      continue;
    }
    steps.push([book.id, c, v, Math.max(c, Math.min(ec, book.chapters)), ev, note.slice(0, LONGEST_NOTE)]);
  }
  return { intro: typeof b.intro === 'string' ? b.intro.slice(0, LONGEST_NOTE) : '', steps, skipped };
}

/** Puts the study up at its link (made once; later changes update the same link). Returns the link. */
export async function publish(books: Book[], s: MyStudy): Promise<string> {
  const body = shareBody(books, s);
  if (s.share && (await canEdit(s.share))) {
    await updateShare(s.share, 'study', s.title, body);
    return `${location.origin}/s/${s.share}`;
  }
  const made = await makeShare('study', s.title, body);
  await saveStudy({ ...s, share: made.id });
  return made.url;
}

/** The reader's copy of a study shared with them, made or brought up to date. */
export async function follow(books: Book[], share: Share): Promise<MyStudy> {
  const { intro, steps } = readBody(books, share.body);
  const id = `f-${share.id}`;
  const had = await getStudy(id);
  return saveStudy({ id, title: share.title, intro, steps, share: '', from: share.id, step: had ? Math.min(had.step, Math.max(0, steps.length - 1)) : 0, at: Date.now() });
}

/** A typed passage, such as "rom 8 28", "John 3:16-18" or "Psalm 23", as a step with no note yet. */
export function typedStep(text: string, books: Book[], resolve: (t: string, b: Book[]) => { book: number; chapter: number; verse?: number } | null): Step | null {
  const p = resolve(text, books);
  if (!p) return null;
  const verse = p.verse ?? 0;
  const end = /[–—-]\s*(\d+)(?::(\d+))?\s*$/.exec(text.trim());
  let endChapter = p.chapter;
  let endVerse = verse;
  if (end && end[2]) {
    endChapter = Number(end[1]);
    endVerse = Number(end[2]);
  } else if (end) {
    if (verse) endVerse = Number(end[1]);
    else endChapter = Number(end[1]);
  }
  if (endChapter < p.chapter || (endChapter === p.chapter && verse && endVerse < verse)) {
    endChapter = p.chapter;
    endVerse = verse;
  }
  return [p.book, p.chapter, verse, endChapter, endVerse, ''];
}
