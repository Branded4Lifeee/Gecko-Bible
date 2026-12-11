// Chapters counted as read (chaptersSeen in the app): those marked read, and
// those in a ticked day of any reading plan.
import type { Book } from './data';
import { chaptersRead } from './user/store';
import { allPlans, daysRead, planDays } from './plans';

export async function chaptersSeen(books: Book[]): Promise<Set<string>> {
  const s = new Set((await chaptersRead()).keys());
  for (const plan of await allPlans().catch(() => [])) {
    const ticked = await daysRead(plan.key);
    if (!ticked.size) continue;
    const days = await planDays(plan, books);
    for (const d of ticked) for (const p of days[d] ?? []) s.add(`${p.book}.${p.chapter}`);
  }
  return s;
}
