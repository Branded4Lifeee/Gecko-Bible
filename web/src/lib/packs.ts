// Study packs: a ready-made course that takes up, in one tap, a reading plan, a
// theme to follow through the Bible (Topics) and verses to learn by heart. The
// same packs, with the same keys, are in the app (lib/study/study_packs.dart), so
// a backup or sync carries a pack's plan both ways: it is kept as a plan of the
// reader's own, `own.pack-<id>`.
import { msg } from './i18n/index.svelte';
import { follow, saveOwnPlan, setActive, allPlans } from './plans';
import { learn, isLearning } from './user/store';

export interface Pack {
  id: string;
  title: string;
  about: string;
  /** The chapters to read, one day each, in order: [book, chapter]. */
  chapters: [number, number][];
  /** A Nave's topic id, followed passage by passage. */
  topic: number;
  topicName: string;
  /** Verses to learn by heart: [book, chapter, verse]. */
  verses: [number, number, number][];
}

const run = (book: number, from: number, to: number): [number, number][] => Array.from({ length: to - from + 1 }, (_, i) => [book, from + i]);
const psalms = (...ns: number[]): [number, number][] => ns.map((n) => [19, n]);

export const PACKS: Pack[] = [
  {
    id: 'romans',
    title: msg('Romans, a chapter a day'),
    about: msg('The good news set out from start to finish, with what it means to be made right with God.'),
    chapters: run(60, 1, 16),
    topic: 2890,
    topicName: msg('Justification'),
    verses: [[60, 3, 23], [60, 5, 8], [60, 6, 23], [60, 8, 1], [60, 8, 28], [60, 12, 2]],
  },
  {
    id: 'hard-times',
    title: msg('Psalms for hard times'),
    about: msg('Psalms prayed in fear, grief and waiting, and the trust they come back to.'),
    chapters: psalms(13, 23, 27, 31, 34, 40, 42, 46, 56, 61, 62, 71, 77, 86, 91, 103, 116, 121, 130, 139, 142),
    topic: 4734,
    topicName: msg('Suffering'),
    verses: [[19, 34, 18], [19, 46, 1], [19, 55, 22], [19, 23, 4], [19, 121, 2]],
  },
  {
    id: 'john',
    title: msg('Meet Jesus in John'),
    about: msg('The fourth Gospel in three weeks: who Jesus is, and why it matters to believe.'),
    chapters: run(58, 1, 21),
    topic: 1783,
    topicName: msg('Faith'),
    verses: [[58, 1, 1], [58, 3, 16], [58, 11, 25], [58, 14, 6], [58, 15, 5]],
  },
  {
    id: 'proverbs',
    title: msg('A month of Proverbs'),
    about: msg('One chapter for each day of the month: plain wisdom for work, words and friends.'),
    chapters: run(20, 1, 31),
    topic: 5156,
    topicName: msg('Wisdom'),
    verses: [[20, 3, 5], [20, 3, 6], [20, 4, 23], [20, 16, 3], [20, 18, 10]],
  },
  {
    id: 'mark',
    title: msg('Mark, the Gospel in action'),
    about: msg('The shortest Gospel, fast and full of what Jesus did.'),
    chapters: run(56, 1, 16),
    topic: 3386,
    topicName: msg('Miracles'),
    verses: [[56, 1, 15], [56, 8, 34], [56, 10, 45], [56, 11, 24]],
  },
  {
    id: 'hope',
    title: msg('Comfort and hope in Isaiah'),
    about: msg('Isaiah 40 to 66: comfort for people far from home, and the servant who would come.'),
    chapters: run(23, 40, 66),
    topic: 2378,
    topicName: msg('Hope'),
    verses: [[23, 40, 31], [23, 41, 10], [23, 43, 2], [23, 53, 5], [23, 55, 8]],
  },
];

export const planKey = (p: Pack) => `own.pack-${p.id}`;
export const findPack = (id: string | null | undefined) => PACKS.find((p) => p.id === id) ?? null;

/** The place in a theme being followed, as Topics keeps it. */
export const THEME_KEY = (topic: number) => `b4l.theme.${topic}`;
export function themePlace(topic: number): number {
  try {
    const n = Number(localStorage.getItem(THEME_KEY(topic)) ?? 0);
    return Number.isFinite(n) && n > 0 ? n : 0;
  } catch {
    return 0;
  }
}

/** Whether the pack's plan has been taken up. */
export async function started(p: Pack): Promise<boolean> {
  return (await allPlans()).some((plan) => plan.key === planKey(p));
}

/**
 * Takes up a pack: its plan becomes one of the reader's own and the one worked
 * on, and its verses are added to Learn by heart. Verses already being learned
 * keep their place. The title is kept in the reader's language at the time.
 */
export async function startPack(p: Pack, title: string) {
  await saveOwnPlan({ key: planKey(p), title, days: p.chapters.length, chapters: p.chapters });
  await follow(planKey(p));
  await setActive(planKey(p));
  for (const [book, chapter, verse] of p.verses) {
    if (!(await isLearning(book, chapter, verse))) await learn(book, chapter, verse);
  }
}
