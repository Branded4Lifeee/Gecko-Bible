// Group reading plans: a plan shared by link, followed by anyone who opens it.
// No accounts. This device ticks its days under a random token kept here, and
// the plan shows only how many have read each day (worker/groups.ts).
import { getValue, setValue, type OwnPlan } from './user/store';
import { saveOwnPlan, setActive } from './plans';
import { at } from './base';

export interface GroupPlan {
  title: string;
  note: string;
  days: number;
  chapters: [number, number][];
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
export async function share(plan: OwnPlan, note = ''): Promise<string> {
  const made = await getValue<string>(`groupOf.${plan.key}`);
  if (made) return made;
  const r = await fetch(api(''), {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ title: plan.title, note, days: plan.days, chapters: plan.chapters }),
  });
  if (!r.ok) throw new Error(((await r.json().catch(() => null)) as { error?: string } | null)?.error ?? 'Could not share this plan.');
  const { id } = (await r.json()) as { id: string };
  await setValue(`groupOf.${plan.key}`, id);
  return id;
}

export async function fetchGroup(id: string): Promise<GroupPlan> {
  const r = await fetch(api(`/${id}`));
  if (r.status === 404) throw new Error('There is no plan at this link.');
  if (!r.ok) throw new Error('Could not load this plan. Check the connection and try again.');
  if (!r.headers.get('content-type')?.includes('json')) throw new Error('There is no plan at this link.');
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
  await saveOwnPlan({ key, title: plan.title, days: plan.days, chapters: plan.chapters });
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
