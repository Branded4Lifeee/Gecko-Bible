// Joining the work of two devices for sync. Each device keeps the copy both
// sides last agreed on (the base). A thing changed on one side only takes that
// side's change, deletions included. A thing changed on both sides is joined:
// two different notes on the same verse are both kept, one under the other,
// and an edit always wins over a deletion. So nothing typed on either device
// is lost. The output is in a fixed order (the server's first), so two devices
// that agree write the same text.

import { mergeVocab, writeBackup, type BackupData, type Mark, type OwnPlan, type Sermon, type Prayer, type MyStudy } from './backup';

export const EMPTY: BackupData = {
  marks: [],
  read: [],
  lists: [],
  memory: [],
  steps: [],
  plans: {},
  ownPlans: [],
  following: [],
  activePlan: null,
  vocab: '',
  sermons: [],
  prayers: [],
  studies: [],
};

const same = (a: unknown, b: unknown) => JSON.stringify(a) === JSON.stringify(b);

/** Two versions of a piece of writing, both kept unless one already holds the other. */
export function joinText(a: string, b: string): string {
  if (!a.trim()) return b;
  if (!b.trim()) return a;
  if (a.includes(b)) return a;
  if (b.includes(a)) return b;
  return `${a}\n\n${b}`;
}

/** One field changed on one side takes that side; changed on both takes [pick]. */
function field<T>(b: T | undefined, l: T, r: T, pick: (l: T, r: T) => T = (l) => l): T {
  if (same(l, r)) return l;
  if (b !== undefined && same(l, b)) return r;
  if (b !== undefined && same(r, b)) return l;
  return pick(l, r);
}

const text = (b: string | undefined, l: string, r: string) => field(b, l, r, joinText);

interface Joined {
  conflicts: number;
}

/**
 * The three-way join of keyed things. Keys come out in the remote order,
 * then the local ones the remote does not have.
 */
function keyed<T>(
  base: Map<string, T>,
  local: Map<string, T>,
  remote: Map<string, T>,
  both: (l: T, r: T, b: T | undefined) => T,
  j: Joined,
): Map<string, T> {
  const out = new Map<string, T>();
  const keys = [...new Set([...remote.keys(), ...local.keys(), ...base.keys()])];
  for (const k of keys) {
    const b = base.get(k);
    const l = local.get(k);
    const r = remote.get(k);
    let v: T | undefined;
    if (same(l, r)) v = l;
    else if (same(l, b)) v = r;
    else if (same(r, b)) v = l;
    // Deleted on one side and changed on the other: keep the change.
    else if (l === undefined) v = r;
    else if (r === undefined) v = l;
    else {
      v = both(l, r, b);
      if (!same(v, l) && !same(v, r)) j.conflicts++;
    }
    if (v !== undefined) out.set(k, v);
  }
  return out;
}

/** A three-way join of sets, in the remote order and then the local additions. */
function set<T>(base: T[], local: T[], remote: T[], key: (t: T) => string = (t) => JSON.stringify(t)): T[] {
  const b = new Set(base.map(key));
  const l = new Map(local.map((t) => [key(t), t]));
  const r = new Map(remote.map((t) => [key(t), t]));
  const out: T[] = [];
  for (const [k, t] of r) if (l.has(k) || !b.has(k)) out.push(t);
  for (const [k, t] of l) if (!r.has(k) && !b.has(k)) out.push(t);
  return out;
}

const byKey = <T, V>(list: T[], key: (t: T) => string, value: (t: T) => V) => {
  const m = new Map<string, V>();
  for (const t of list) m.set(key(t), value(t));
  return m;
};

function joinMark(l: Mark, r: Mark, b: Mark | undefined): Mark {
  return {
    highlight: field(b?.highlight, l.highlight, r.highlight),
    bookmarked: field(b?.bookmarked, l.bookmarked, r.bookmarked, (x, y) => x || y),
    note: text(b?.note, l.note, r.note),
    folder: field(b?.folder, l.folder, r.folder),
  };
}

/** Lists by name. Items in both are joined as a set. */
function lists(base: BackupData['lists'], local: BackupData['lists'], remote: BackupData['lists'], j: Joined) {
  const m = (ls: BackupData['lists']) => {
    const out = new Map<string, [number, number, number][]>();
    for (const l of ls) out.set(l.name, [...(out.get(l.name) ?? []), ...l.items]);
    return out;
  };
  const b = m(base);
  const joined = keyed(b, m(local), m(remote), (l, r) => r, j);
  // keyed() picked one side where both changed; join those items properly.
  const lm = m(local);
  const rm = m(remote);
  return [...joined].map(([name, items]) => ({
    name,
    items: lm.has(name) && rm.has(name) ? set(b.get(name) ?? [], lm.get(name)!, rm.get(name)!) : items,
  }));
}

function sermon(l: Sermon, r: Sermon, b: Sermon | undefined): Sermon {
  const newer = l.at >= r.at ? l : r;
  return {
    id: l.id,
    title: field(b?.title, l.title, r.title, () => newer.title),
    date: field(b?.date, l.date, r.date, () => newer.date),
    text: text(b?.text, l.text, r.text),
    at: Math.max(l.at, r.at),
  };
}

function prayer(l: Prayer, r: Prayer, b: Prayer | undefined): Prayer {
  const newer = l.at >= r.at ? l : r;
  return {
    id: l.id,
    text: text(b?.text, l.text, r.text),
    date: field(b?.date, l.date, r.date, () => newer.date),
    answered: field(b?.answered, l.answered, r.answered, () => newer.answered),
    note: text(b?.note, l.note, r.note),
    at: Math.max(l.at, r.at),
  };
}

export interface MergeResult {
  data: BackupData;
  /** Things changed differently on both devices, where both versions were kept. */
  conflicts: number;
}

/** Joins [local] and [remote], given [base], the copy both last agreed on (EMPTY at first). */
export function mergeSync(base: BackupData, local: BackupData, remote: BackupData): MergeResult {
  const j: Joined = { conflicts: 0 };
  const verse = (x: { book: number; chapter: number; verse: number }) => `${x.book}.${x.chapter}.${x.verse}`;

  const marks = keyed(
    byKey(base.marks, verse, (m) => m.mark),
    byKey(local.marks, verse, (m) => m.mark),
    byKey(remote.marks, verse, (m) => m.mark),
    joinMark,
    j,
  );

  const chapter = (r: [number, number, number]) => `${r[0]}.${r[1]}`;
  const read = keyed(
    byKey(base.read, chapter, (r) => r),
    byKey(local.read, chapter, (r) => r),
    byKey(remote.read, chapter, (r) => r),
    (l, r) => (l[2] <= r[2] ? l : r),
    j,
  );

  const mem = (m: [number, number, number, number, number]) => `${m[0]}.${m[1]}.${m[2]}`;
  const memory = keyed(
    byKey(base.memory, mem, (m) => m),
    byKey(local.memory, mem, (m) => m),
    byKey(remote.memory, mem, (m) => m),
    // The further along wins: the higher box, then the later day.
    (l, r) => (l[3] > r[3] || (l[3] === r[3] && l[4] >= r[4]) ? l : r),
    j,
  );

  const step = (s: [string, number, boolean, string]) => `${s[0]}\u0000${s[1]}`;
  const steps = keyed(
    byKey(base.steps, step, (s) => s),
    byKey(local.steps, step, (s) => s),
    byKey(remote.steps, step, (s) => s),
    (l, r, b): [string, number, boolean, string] => [l[0], l[1], field(b?.[2], l[2], r[2], (x, y) => x || y), text(b?.[3], l[3], r[3])],
    j,
  );

  const planKeys = [...new Set([...Object.keys(base.plans), ...Object.keys(local.plans), ...Object.keys(remote.plans)])].sort();
  const plans: Record<string, number[]> = {};
  for (const k of planKeys) {
    const days = set(base.plans[k] ?? [], local.plans[k] ?? [], remote.plans[k] ?? []).sort((x, y) => x - y);
    if (days.length) plans[k] = days;
  }

  const own = keyed(
    byKey(base.ownPlans, (p) => p.key, (p) => p),
    byKey(local.ownPlans, (p) => p.key, (p) => p),
    byKey(remote.ownPlans, (p) => p.key, (p) => p),
    (l) => l,
    j,
  );

  const sermons = keyed(
    byKey(base.sermons ?? [], (s) => s.id, (s) => s),
    byKey(local.sermons ?? [], (s) => s.id, (s) => s),
    byKey(remote.sermons ?? [], (s) => s.id, (s) => s),
    sermon,
    j,
  );
  const prayers = keyed(
    byKey(base.prayers ?? [], (s) => s.id, (s) => s),
    byKey(local.prayers ?? [], (s) => s.id, (s) => s),
    byKey(remote.prayers ?? [], (s) => s.id, (s) => s),
    prayer,
    j,
  );

  // A study is changed as a whole: the newer copy wins, but the furthest step read is kept.
  const studies = keyed(
    byKey(base.studies ?? [], (s) => s.id, (s) => s),
    // A side with no studies list at all (an app version without studies) changed nothing.
    byKey(local.studies ?? base.studies ?? [], (s) => s.id, (s) => s),
    byKey(remote.studies ?? base.studies ?? [], (s) => s.id, (s) => s),
    (l: MyStudy, r: MyStudy) => ({ ...(l.at >= r.at ? l : r), step: Math.max(l.step, r.step) }),
    j,
  );

  const data: BackupData = {
    marks: [...marks].filter(([, m]) => m.highlight !== null || m.bookmarked || m.note.trim() || m.folder).map(([k, mark]) => {
      const [book, chapter, v] = k.split('.').map(Number);
      return { book, chapter, verse: v, mark };
    }),
    read: [...read.values()].sort((a, b) => a[0] - b[0] || a[1] - b[1]),
    lists: lists(base.lists, local.lists, remote.lists, j),
    memory: [...memory.values()].sort((a, b) => a[4] - b[4] || a[0] - b[0] || a[1] - b[1] || a[2] - b[2]),
    steps: [...steps.values()].sort((a, b) => a[0].localeCompare(b[0]) || a[1] - b[1]),
    plans,
    ownPlans: [...own.values()] as OwnPlan[],
    following: set(base.following, local.following, remote.following),
    activePlan: field<string | null>(base.activePlan, local.activePlan, remote.activePlan),
    vocab: mergeVocab(remote.vocab, local.vocab),
    sermons: [...sermons.values()],
    prayers: [...prayers.values()],
    studies: [...studies.values()],
  };
  return { data, conflicts: j.conflicts };
}

/** The same work, whatever order the lists are in? */
export function sameWork(a: BackupData, b: BackupData): boolean {
  const canon = (d: BackupData) => writeBackup({ ...d, lists: [...d.lists].sort((x, y) => (x.name < y.name ? -1 : x.name > y.name ? 1 : 0)) });
  return canon(a) === canon(b);
}
