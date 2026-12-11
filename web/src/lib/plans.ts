// Reading plans, as lib/data/reading_plan.dart, lib/data/progress.dart and the
// plan parts of lib/settings.dart. Progress is kept as the app keeps it, so a
// backup carries it both ways: the finished days of each plan (counting from
// zero), the plans followed, the one last worked on, and when each was taken up.
import { at } from './base';
import type { Book } from './data';
import { chaptersRead, getValue, setValue, type OwnPlan } from './user/store';

export interface Passage {
  book: number;
  chapter: number;
}

export interface Plan {
  key: string;
  title: string;
  /** The heading it is listed under; empty for a reader's own plan. */
  group: string;
  days: number;
  /** Each track is read alongside the others: runs of books, first and last id. */
  tracks?: [number, number][][];
  /** Set out day by day, such as "1.9,10 55.3". */
  listing?: string[];
  /** A reader's own plan: what to read, in order. */
  chapters?: Passage[];
}

let catalogue: Promise<Plan[]> | null = null;
let lengthTable: Promise<Record<string, number[]>> | null = null;

const json = <T>(path: string) =>
  fetch(at(`data/${path}`)).then((r) => {
    if (!r.ok) throw new Error(`${path}: ${r.status}`);
    return r.json() as Promise<T>;
  });

export function readyMade(): Promise<Plan[]> {
  catalogue ??= json<Plan[]>('plans.json').catch((e) => {
    catalogue = null;
    throw e;
  });
  return catalogue;
}

export function lengths(): Promise<Record<string, number[]>> {
  lengthTable ??= json<Record<string, number[]>>('lengths.json').catch((e) => {
    lengthTable = null;
    throw e;
  });
  return lengthTable;
}

export const ownPlan = (p: OwnPlan): Plan => ({
  key: p.key,
  title: p.title,
  group: '',
  days: p.days,
  chapters: p.chapters.map(([book, chapter]) => ({ book, chapter })),
});

/** The ready-made plans and the reader's own. */
export async function allPlans(): Promise<Plan[]> {
  const [made, own] = await Promise.all([readyMade(), getValue<OwnPlan[]>('ownPlans')]);
  return [...made, ...(own ?? []).filter((p) => p.key.startsWith('own.') && p.days > 0).map(ownPlan)];
}

/**
 * The chapters to read on each day, so that each day is about the same amount
 * of reading, not just the same number of chapters. [size] gives the length of
 * a chapter; without it every chapter counts the same.
 */
export function schedule(plan: Plan, books: Book[], size: (p: Passage) => number = () => 1): Passage[][] {
  if (plan.listing) {
    return plan.listing.map((day) =>
      day.split(' ').flatMap((reading) => {
        const [book, chapters] = reading.split('.');
        return chapters.split(',').map((c) => ({ book: Number(book), chapter: Number(c) }));
      }),
    );
  }
  const result: Passage[][] = Array.from({ length: plan.days }, () => []);
  const lists: Passage[][] = [
    ...(plan.chapters ? [plan.chapters] : []),
    ...(plan.tracks ?? []).map((runs) =>
      books
        .filter((b) => runs.some(([first, last]) => b.id >= first && b.id <= last))
        .flatMap((b) => Array.from({ length: b.chapters }, (_, i) => ({ book: b.id, chapter: i + 1 }))),
    ),
  ];
  const days = plan.days;
  for (const chapters of lists) {
    const total = chapters.reduce((sum, p) => sum + size(p), 0);
    let done = 0;
    let next = 0;
    for (let day = 0; day < days; day++) {
      const target = (total * (day + 1)) / days;
      // A track shorter than the plan cannot fill every day.
      const daysAfter = days - day - 1;
      const fills = chapters.length >= days;
      let taken = 0;
      while (next < chapters.length) {
        if (fills && taken > 0 && chapters.length - next <= daysAfter) break;
        const length = size(chapters[next]);
        // Stop when adding this chapter would overshoot more than it helps.
        const wanted = done + length / 2 <= target;
        if (!wanted && !(fills && taken === 0) && daysAfter > 0) break;
        result[day].push(chapters[next++]);
        done += length;
        taken++;
      }
    }
  }
  return result;
}

/** A plan's days with chapters weighed by their length, as the app does. */
export async function planDays(plan: Plan, books: Book[]): Promise<Passage[][]> {
  const table = await lengths();
  return schedule(plan, books, (p) => table[p.book]?.[p.chapter - 1] ?? 1);
}

/** About 1,000 letters a minute is an unhurried reading pace. */
export async function minutes(chapters: Passage[]): Promise<number> {
  const table = await lengths();
  return Math.ceil(chapters.reduce((sum, p) => sum + (table[p.book]?.[p.chapter - 1] ?? 0), 0) / 1000);
}

/** One label and starting chapter for each unbroken run within a book. */
export function runs(chapters: Passage[], books: Book[]): { label: string; start: Passage }[] {
  const found: [Passage, Passage][] = [];
  for (const p of chapters) {
    const last = found[found.length - 1];
    if (last && last[1].book === p.book) last[1] = p;
    else found.push([p, p]);
  }
  return found.map(([first, last]) => ({
    label: `${books.find((b) => b.id === first.book)?.name ?? ''} ${first.chapter}${last.chapter === first.chapter ? '' : `–${last.chapter}`}`,
    start: first,
  }));
}

// Progress -------------------------------------------------------------------

export async function daysRead(key: string): Promise<Set<number>> {
  return new Set((await getValue<number[]>(`plan.${key}`)) ?? []);
}

export async function setDayRead(key: string, day: number, read: boolean) {
  const days = await daysRead(key);
  if (read) days.add(day);
  else days.delete(day);
  await setValue(`plan.${key}`, [...days].sort((a, b) => a - b));
  void import('./groups').then((g) => g.report(key, day, read));
}

export const activePlan = () => getValue<string>('activePlan');

/** The plans shown on Today, in the order they were taken up. */
export async function followed(): Promise<string[]> {
  return (await getValue<string[]>('following')) ?? [];
}

/** When a plan was taken up, in milliseconds. */
export async function planStart(key: string): Promise<number> {
  return (await getValue<number>(`planStart.${key}`)) ?? 0;
}

export async function follow(key: string, now = Date.now()) {
  const keys = await followed();
  if (keys.includes(key)) return;
  // Chapters read before this day do not count towards a new plan.
  if (!(await daysRead(key)).size) await setValue(`planStart.${key}`, now);
  await setValue('following', [...keys, key]);
}

/** Working on a plan also follows it. */
export async function setActive(key: string) {
  await follow(key);
  if ((await activePlan()) !== key) await setValue('activePlan', key);
}

export async function unfollow(key: string) {
  const keys = (await followed()).filter((k) => k !== key);
  if ((await activePlan()) === key) await setValue('activePlan', keys[0] ?? null);
  await setValue('following', keys);
}

/** The first day not yet ticked; equal to the plan's length when finished. */
export function nextDay(plan: Plan, read: Set<number>): number {
  let next = 0;
  while (next < plan.days && read.has(next)) next++;
  return next;
}

/**
 * After a chapter is read: ticks any day of a followed plan that it
 * completes, when every chapter of that day was read since the plan was taken up.
 */
export async function chapterRead(book: number, chapter: number, books: Book[]) {
  const keys = await followed();
  if (!keys.length) return;
  const plans = (await allPlans()).filter((p) => keys.includes(p.key));
  const read = await chaptersRead();
  for (const plan of plans) {
    const since = await planStart(plan.key);
    const ticked = await daysRead(plan.key);
    const days = await planDays(plan, books);
    for (const [day, chapters] of days.entries()) {
      if (ticked.has(day) || !chapters.some((p) => p.book === book && p.chapter === chapter)) continue;
      if (chapters.every((p) => (read.get(`${p.book}.${p.chapter}`) ?? -1) >= since)) {
        await setDayRead(plan.key, day, true);
        await setActive(plan.key);
      }
    }
  }
}

/** Keeps a plan the reader made, replacing any with the same key. */
export async function saveOwnPlan(plan: OwnPlan) {
  const own = (await getValue<OwnPlan[]>('ownPlans')) ?? [];
  await setValue('ownPlans', [...own.filter((p) => p.key !== plan.key), plan]);
}

export async function deleteOwnPlan(key: string) {
  await unfollow(key);
  await setValue(`plan.${key}`, []);
  const own = (await getValue<OwnPlan[]>('ownPlans')) ?? [];
  await setValue('ownPlans', own.filter((p) => p.key !== key));
}
