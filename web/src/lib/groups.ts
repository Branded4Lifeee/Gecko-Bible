// Group reading plans: a plan shared by link, followed by anyone who opens it.
// No accounts. This device ticks its days under a random token kept here, and
// the plan shows only how many have read each day (worker/groups.ts).
import { getValue, setValue, type OwnPlan } from './user/store';
import { saveOwnPlan, setActive } from './plans';
import { at } from './base';
import { msg } from './i18n/msg';

export interface GroupPlan {
  title: string;
  note: string;
  days: number;
  chapters: [number, number][];
  /** The day the group starts (YYYY-MM-DD), when it has one. */
  start?: string;
  /** When the plan was shared, in milliseconds. */
  made?: number;
}
export interface Finished {
  names: string[];
  others: number;
}
export interface Counts {
  readers: number;
  days: Record<string, number>;
}

const api = (path: string) => at(`api/groups${path}`);
export const groupKey = (id: string) => `own.g-${id}`;
export const groupIdOf = (key: string) => (/^own\.g-([a-z0-9]+)$/.exec(key)?.[1] ?? null);
/** The group in a pasted link, or a bare group code; as the app's groupIdFrom. */
export const groupIdFrom = (text: string) => (/([a-z0-9]{10,16})\s*\/?\s*$/.exec(text.trim().toLowerCase())?.[1] ?? null);
/** Where a group's plan is joined from. */
export const groupLink = (id: string) => `${location.origin}${at(`group/${id}`)}`;

async function token(): Promise<string> {
  let t = await getValue<string>('groupWho');
  if (!t) {
    t = Array.from(crypto.getRandomValues(new Uint8Array(16)), (b) => (b % 36).toString(36)).join('');
    await setValue('groupWho', t);
  }
  return t;
}

/** Puts a plan of the reader's own up for a group, once; the link is the same afterwards. */
export async function share(plan: OwnPlan, note = '', start?: string): Promise<string> {
  const made = await getValue<string>(`groupOf.${plan.key}`);
  if (made) return made;
  const r = await fetch(api(''), {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ title: plan.title, note, days: plan.days, chapters: plan.chapters, ...(start ? { start } : {}) }),
  });
  if (!r.ok) throw new Error(((await r.json().catch(() => null)) as { error?: string } | null)?.error ?? msg('Could not share this plan.'));
  const { id } = (await r.json()) as { id: string };
  await setValue(`groupOf.${plan.key}`, id);
  return id;
}

export async function fetchGroup(id: string): Promise<GroupPlan> {
  const r = await fetch(api(`/${id}`));
  if (r.status === 404) throw new Error(msg('There is no plan at this link.'));
  if (!r.ok) throw new Error(msg('Could not load this plan. Check the connection and try again.'));
  if (!r.headers.get('content-type')?.includes('json')) throw new Error(msg('There is no plan at this link.'));
  return (await r.json()) as GroupPlan;
}

export async function counts(id: string): Promise<Counts | null> {
  try {
    const r = await fetch(api(`/${id}/counts`));
    return r.ok ? ((await r.json()) as Counts) : null;
  } catch {
    return null;
  }
}

/** Takes up a shared plan: kept like the reader's own, and shown on Today. */
export async function join(id: string, plan: GroupPlan): Promise<string> {
  const key = groupKey(id);
  // Plain copies: the plan may be a page's live state, which IndexedDB cannot keep.
  await saveOwnPlan({ key, title: plan.title, days: plan.days, chapters: plan.chapters.map((c) => [c[0], c[1]] as [number, number]) });
  await setValue(`groupOf.${key}`, id);
  await setActive(key);
  return key;
}

/** Tells the group a day was read here, or not. A failure is no matter: the plan works without it. */
export async function report(key: string, day: number, read: boolean) {
  const id = groupIdOf(key) ?? (await getValue<string>(`groupOf.${key}`));
  if (!id || typeof navigator !== 'undefined' && !navigator.onLine) return;
  try {
    await fetch(api(`/${id}/day/${day + 1}/${await token()}`), { method: read ? 'PUT' : 'DELETE' });
  } catch {
    /* offline */
  }
}

/** A date as YYYY-MM-DD by the reader's own clock. */
export const isoDay = (d = new Date()) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;

/** The day the group starts: its start date, else the day it was shared. */
export function startOf(plan: GroupPlan): string | null {
  return plan.start ?? (plan.made ? isoDay(new Date(plan.made)) : null);
}

/**
 * The group's day today, counted from 0: days since the start by the reader's
 * clock, or -1 before it starts, and the plan's length once it is over. Null
 * when the plan has no start.
 */
export function groupDay(plan: GroupPlan, now = new Date()): number | null {
  const start = startOf(plan);
  if (!start) return null;
  const [y, m, d] = start.split('-').map(Number);
  const days = Math.round((new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime() - new Date(y, m - 1, d).getTime()) / 86_400_000);
  return days < 0 ? -1 : Math.min(days, plan.days);
}

/** Days before the group's day that this reader has not ticked. */
export function missed(read: Set<number>, today: number): number[] {
  const out: number[] = [];
  for (let d = 0; d < today; d++) if (!read.has(d)) out.push(d);
  return out;
}

/** Who has finished a day (counted from 0): names given, and how many more. */
export async function finished(id: string, day: number): Promise<Finished | null> {
  try {
    const r = await fetch(api(`/${id}/today/${day + 1}`));
    return r.ok ? ((await r.json()) as Finished) : null;
  } catch {
    return null;
  }
}

/** The first name this device shows a group, or ''. */
export const groupName = async (id: string) => (await getValue<string>(`groupName.${id}`)) ?? '';

/** Shows a first name to the group beside finished days, or none (''). */
export async function setGroupName(id: string, name: string) {
  const clean = name.trim().slice(0, 30);
  const r = await fetch(api(`/${id}/name/${await token()}`), { method: clean ? 'PUT' : 'DELETE', body: clean || undefined });
  if (!r.ok) throw new Error(msg('Could not save the name. Check the connection and try again.'));
  await setValue(`groupName.${id}`, clean);
}
