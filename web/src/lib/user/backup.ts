// The backup file, in exactly the shape the Android app writes and reads
// (makeBackup and restoreBackup in lib/data/backup.dart, export and restore in
// lib/data/user_data.dart), so a reader can move between the two.
// Reading is strict: everything is checked before anything is saved.

import { msg } from '../i18n/msg';

export interface Mark {
  highlight: number | null;
  bookmarked: boolean;
  note: string;
  folder: string;
}

/** A sermon or teaching note: the notes are plain text, with verses typed as references. */
export interface Sermon {
  id: string;
  title: string;
  date: string;
  text: string;
  at: number;
}

/** A prayer kept in the journal: what was asked, and when it was answered. */
export interface Prayer {
  id: string;
  text: string;
  date: string;
  answered: string;
  note: string;
  at: number;
}

/**
 * A study: passages in order, each with a note. Made by the reader (from their
 * notes, a theme, or by hand), or followed from someone's share link (from).
 * Steps are [book, chapter, verse, end chapter, end verse, note]; verse 0 is a whole chapter.
 */
export interface MyStudy {
  id: string;
  title: string;
  intro: string;
  steps: [number, number, number, number, number, string][];
  /** The share link this device made for it, or ''. */
  share: string;
  /** The share link it was followed from, or '' for the reader's own. */
  from: string;
  /** The step the reader is on. */
  step: number;
  at: number;
}

export interface OwnPlan {
  key: string;
  title: string;
  days: number;
  chapters: [number, number][];
}

/** Everything a backup holds, checked. */
export interface BackupData {
  marks: { book: number; chapter: number; verse: number; mark: Mark }[];
  read: [number, number, number][];
  lists: { name: string; items: [number, number, number][] }[];
  memory: [number, number, number, number, number][];
  steps: [string, number, boolean, string][];
  plans: Record<string, number[]>;
  ownPlans: OwnPlan[];
  following: string[];
  activePlan: string | null;
  vocab: string;
  sermons?: Sermon[];
  prayers?: Prayer[];
  studies?: MyStudy[];
}

export const HIGHLIGHTS = 4;
/** Days between practices of a verse learned by heart, by box (memoryGaps). */
export const MEMORY_GAPS = [0, 1, 3, 7, 14, 30, 90];
export const VOCAB_TOP = 5;

export class BackupError extends Error {}

const isInt = (v: unknown): v is number => typeof v === 'number' && Number.isInteger(v);
const isStr = (v: unknown): v is string => typeof v === 'string';

function damaged(): never {
  throw new BackupError(msg('Damaged backup'));
}

function list(data: Record<string, unknown>, key: string): unknown[] {
  const v = data[key];
  if (v === undefined || v === null) return [];
  if (!Array.isArray(v)) damaged();
  return v;
}

/** Reads a backup's text. Throws [BackupError] if it is not a whole, sound backup. */
export function readBackup(text: string): BackupData {
  let data: unknown;
  try {
    data = JSON.parse(text);
  } catch {
    throw new BackupError(msg('Not a Branded 4 Life backup'));
  }
  if (!data || typeof data !== 'object' || Array.isArray(data)) throw new BackupError(msg('Not a Branded 4 Life backup'));
  const d = data as Record<string, unknown>;
  if (d.geckoBible !== 1 || !Array.isArray(d.marks)) throw new BackupError(msg('Not a Branded 4 Life backup'));

  // Own plans first, as restoreBackup does.
  const ownPlans: OwnPlan[] = list(d, 'ownPlans').map((e) => {
    if (!e || typeof e !== 'object') damaged();
    const { key, title, days, chapters } = e as Record<string, unknown>;
    if (!isStr(key) || !isStr(title) || !isInt(days) || !Array.isArray(chapters) || !key.startsWith('own.') || days <= 0) damaged();
    return {
      key,
      title,
      days,
      chapters: chapters.map((c) => {
        if (!Array.isArray(c) || c.length !== 2 || !isInt(c[0]) || !isInt(c[1])) damaged();
        return [c[0], c[1]] as [number, number];
      }),
    };
  });

  const savedPlans = d.plans ?? {};
  if (!savedPlans || typeof savedPlans !== 'object' || Array.isArray(savedPlans)) damaged();
  const plans: Record<string, number[]> = {};
  for (const [key, days] of Object.entries(savedPlans as Record<string, unknown>)) {
    if (!Array.isArray(days) || days.some((x) => !isInt(x))) damaged();
    plans[key] = (days as number[]).filter((x) => x >= 0);
  }

  const folders = new Map<string, string>();
  for (const e of list(d, 'folders')) {
    if (!Array.isArray(e) || e.length !== 4 || !isInt(e[0]) || !isInt(e[1]) || !isInt(e[2]) || !isStr(e[3])) damaged();
    folders.set(`${e[0]}.${e[1]}.${e[2]}`, e[3]);
  }

  const marks = list(d, 'marks').map((e) => {
    if (!Array.isArray(e) || e.length !== 6) damaged();
    const [book, chapter, verse, highlight, bookmarked, note] = e;
    if (!isInt(book) || !isInt(chapter) || !isInt(verse) || typeof bookmarked !== 'boolean' || !isStr(note)) damaged();
    if (!(highlight === null || (isInt(highlight) && highlight >= 0 && highlight < HIGHLIGHTS))) damaged();
    return {
      book,
      chapter,
      verse,
      mark: { highlight: highlight as number | null, bookmarked, note, folder: folders.get(`${book}.${chapter}.${verse}`) ?? '' },
    };
  });

  const read = list(d, 'read').map((e) => {
    if (!Array.isArray(e) || e.length !== 3 || !e.every(isInt)) damaged();
    return e as [number, number, number];
  });

  const lists = list(d, 'lists').map((e) => {
    if (!e || typeof e !== 'object') damaged();
    const { name, items } = e as Record<string, unknown>;
    if (!isStr(name) || !Array.isArray(items)) damaged();
    return {
      name,
      items: items.map((i) => {
        if (!Array.isArray(i) || i.length !== 3 || !i.every(isInt)) damaged();
        return i as [number, number, number];
      }),
    };
  });

  const memory = list(d, 'memory').map((e) => {
    if (!Array.isArray(e) || e.length !== 5 || !e.every(isInt) || e[3] < 0 || e[3] >= MEMORY_GAPS.length) damaged();
    return e as [number, number, number, number, number];
  });

  const steps = list(d, 'steps').map((e) => {
    if (!Array.isArray(e) || e.length !== 4 || !isStr(e[0]) || !isInt(e[1]) || !isInt(e[2]) || !isStr(e[3])) damaged();
    return [e[0], e[1], e[2] === 1, e[3]] as [string, number, boolean, string];
  });

  const following = Array.isArray(d.following) ? d.following.filter(isStr) : [];
  const activePlan = isStr(d.activePlan) ? d.activePlan : null;
  const vocab = isStr(d.vocab) ? d.vocab : '';

  const sermons: Sermon[] = [];
  for (const e of Array.isArray(d.sermons) ? d.sermons : []) {
    if (!e || typeof e !== 'object') continue;
    const { id, title, date, text, at } = e as Record<string, unknown>;
    if (isStr(id) && isStr(title) && isStr(text) && isInt(at)) sermons.push({ id, title, date: isStr(date) ? date : '', text, at });
  }

  const prayers: Prayer[] = [];
  for (const e of Array.isArray(d.prayers) ? d.prayers : []) {
    if (!e || typeof e !== 'object') continue;
    const { id, text, date, answered, note, at } = e as Record<string, unknown>;
    if (isStr(id) && isStr(text) && isInt(at)) prayers.push({ id, text, date: isStr(date) ? date : '', answered: isStr(answered) ? answered : '', note: isStr(note) ? note : '', at });
  }

  // Left undefined when the copy has no studies list at all: it was written by
  // a version that does not know studies, which must not count as deleting them.
  const studies: MyStudy[] | undefined = Array.isArray(d.studies) ? [] : undefined;
  for (const e of Array.isArray(d.studies) ? d.studies : []) {
    if (!e || typeof e !== 'object') continue;
    const { id, title, intro, steps: parts, share, from, step, at } = e as Record<string, unknown>;
    if (!isStr(id) || !isStr(title) || !Array.isArray(parts) || !isInt(at)) continue;
    const good = parts.filter(
      (x): x is MyStudy['steps'][number] => Array.isArray(x) && x.length === 6 && x.slice(0, 5).every(isInt) && isStr(x[5]),
    );
    studies!.push({ id, title, intro: isStr(intro) ? intro : '', steps: good, share: isStr(share) ? share : '', from: isStr(from) ? from : '', step: isInt(step) ? step : 0, at });
  }

  return { marks, read, lists, memory, steps, plans, ownPlans, following, activePlan, vocab, sermons, prayers, studies };
}

/** Writes a backup's text in the app's shape. Marks keep the shape older versions read. */
export function writeBackup(b: BackupData): string {
  const sorted = [...b.marks].sort((x, y) => x.book - y.book || x.chapter - y.chapter || x.verse - y.verse);
  const data: Record<string, unknown> = {
    geckoBible: 1,
    marks: sorted.map(({ book, chapter, verse, mark }) => [book, chapter, verse, mark.highlight, mark.bookmarked, mark.note]),
    folders: sorted.filter((m) => m.mark.folder).map(({ book, chapter, verse, mark }) => [book, chapter, verse, mark.folder]),
    read: b.read,
    lists: b.lists,
    memory: b.memory,
    steps: b.steps.map(([path, step, done, answer]) => [path, step, done ? 1 : 0, answer]),
    plans: Object.fromEntries(Object.entries(b.plans).filter(([, d]) => d.length).map(([k, d]) => [k, [...d].sort((x, y) => x - y)])),
    ownPlans: b.ownPlans,
    following: b.following,
    activePlan: b.activePlan,
  };
  if (b.vocab) data.vocab = b.vocab;
  if (b.sermons?.length) data.sermons = b.sermons;
  if (b.prayers?.length) data.prayers = b.prayers;
  // Always written, even empty, so a copy without it is known to come from a version without studies.
  data.studies = b.studies ?? [];
  return JSON.stringify(data);
}

// Learning cards: "strong,box,due;..." (lib/data/flashcards.dart).

export function parseVocab(saved: string): Map<string, [number, number]> {
  const out = new Map<string, [number, number]>();
  for (const piece of saved.split(';')) {
    const parts = piece.split(',');
    if (parts.length !== 3 || !parts[0]) continue;
    const box = Number(parts[1]);
    const due = Number(parts[2]);
    if (!Number.isInteger(box) || !Number.isInteger(due) || box < 1 || box > VOCAB_TOP) continue;
    out.set(parts[0], [box, due]);
  }
  return out;
}

/** Keeps the further-along entry of each card. */
export function mergeVocab(mine: string, theirs: string): string {
  const states = parseVocab(mine);
  for (const [k, v] of parseVocab(theirs)) {
    const m = states.get(k);
    if (!m || v[0] > m[0]) states.set(k, v);
  }
  return [...states].map(([k, [box, due]]) => `${k},${box},${due}`).join(';');
}

/** The calendar day of [time], counted as the app counts it (dayNumber). */
export function dayNumber(time = new Date()): number {
  return Math.floor(Date.UTC(time.getFullYear(), time.getMonth(), time.getDate()) / 86400000);
}
