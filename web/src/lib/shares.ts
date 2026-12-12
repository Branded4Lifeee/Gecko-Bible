// Share links on branded4life.net (/s/<id>, worker/shares.ts). Making one needs
// no account: the edit key that comes back is kept on this device, so the
// person who shared can change or delete it later.
import { at } from './base';
import { getValue, setValue } from './user/store';
import { msg } from './i18n/msg';

export type ShareKind = 'study' | 'plan' | 'verse' | 'pack' | 'sermon' | 'friend';
export interface Share<B = unknown> {
  id: string;
  kind: ShareKind;
  title: string;
  body: B;
  made: number;
  changed: number;
}
export interface Made {
  id: string;
  url: string;
  editKey: string;
}

const api = (path = '') => at(`api/shares${path}`);
const KEYS = 'shareKeys';

async function problem(r: Response, fallback: string): Promise<never> {
  const said = ((await r.json().catch(() => null)) as { error?: string } | null)?.error;
  throw new Error(said ?? fallback);
}

/** Puts something up under a new /s/ link. */
export async function makeShare(kind: ShareKind, title: string, body: unknown): Promise<Made> {
  let r: Response;
  try {
    r = await fetch(api(), { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ kind, title, body }) });
  } catch {
    throw new Error(msg('Could not make the link. Check the connection and try again.'));
  }
  if (!r.ok) await problem(r, msg('Could not make the link. Check the connection and try again.'));
  const made = (await r.json()) as Made;
  const keys = (await getValue<Record<string, string>>(KEYS)) ?? {};
  await setValue(KEYS, { ...keys, [made.id]: made.editKey });
  return made;
}

export async function fetchShare<B = unknown>(id: string): Promise<Share<B>> {
  let r: Response;
  try {
    r = await fetch(api(`/${id}`));
  } catch {
    throw new Error(msg('Could not open the link. Check the connection and try again.'));
  }
  if (r.status === 404) throw new Error(msg('There is nothing shared at this link.'));
  if (!r.ok || !r.headers.get('content-type')?.includes('json')) throw new Error(msg('Could not open the link. Check the connection and try again.'));
  return (await r.json()) as Share<B>;
}

/** Whether this device made the share, and so can change or delete it. */
export const canEdit = async (id: string) => !!((await getValue<Record<string, string>>(KEYS)) ?? {})[id];

async function edit(id: string, method: 'PUT' | 'DELETE', body?: unknown) {
  const key = ((await getValue<Record<string, string>>(KEYS)) ?? {})[id];
  if (!key) throw new Error(msg('Only the person who shared this can change it.'));
  const r = await fetch(api(`/${id}`), {
    method,
    headers: { authorization: `Bearer ${key}`, ...(body ? { 'content-type': 'application/json' } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  if (!r.ok && r.status !== 404) await problem(r, msg('Could not change the link. Check the connection and try again.'));
}

export const updateShare = (id: string, kind: ShareKind, title: string, body: unknown) => edit(id, 'PUT', { kind, title, body });

export async function deleteShare(id: string) {
  await edit(id, 'DELETE');
  const keys = (await getValue<Record<string, string>>(KEYS)) ?? {};
  delete keys[id];
  await setValue(KEYS, keys);
}

/** The /s/ id in a pasted link, or null. */
export const shareIdFrom = (text: string) => /\/s\/([a-z0-9]{10})\b/.exec(text)?.[1] ?? (/^\s*([a-z0-9]{10})\s*$/.exec(text)?.[1] ?? null);
