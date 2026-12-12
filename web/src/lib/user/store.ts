// The reader's own work, kept in the browser's IndexedDB. Every change is its
// own transaction, written at once: nothing waits in memory to be saved, and
// two open tabs cannot overwrite each other's work, because each writes only
// the record it changed. Other tabs hear about changes on a BroadcastChannel.
//
// The stores follow user.db in the Android app (lib/data/user_data.dart),
// plus `kv` for what the app keeps in its settings (plans, learning cards)
// and `snapshots`, the last few automatic backups.

import { msg } from '../i18n/msg';
import { openDB, type DBSchema, type IDBPDatabase, type IDBPTransaction } from 'idb';
import {
  readBackup,
  writeBackup,
  mergeVocab,
  dayNumber,
  MEMORY_GAPS,
  type BackupData,
  type Mark,
  type OwnPlan,
  type Sermon,
  type MyStudy,
  type Prayer,
} from './backup';

import type { Study } from './share';
import { sameWork } from './merge';

export type { Mark, OwnPlan, Sermon, Prayer, MyStudy };

interface MarkRow extends Mark {
  book: number;
  chapter: number;
  verse: number;
  /** When it was last changed, for "recent". */
  at: number;
}

interface Schema extends DBSchema {
  marks: { key: [number, number, number]; value: MarkRow; indexes: { chapter: [number, number]; at: number } };
  read: { key: [number, number]; value: { book: number; chapter: number; at: number } };
  lists: { key: number; value: { id?: number; name: string } };
  items: {
    key: [number, number, number, number];
    value: { list: number; pos: number; book: number; chapter: number; verse: number };
    indexes: { list: number };
  };
  memory: { key: [number, number, number]; value: { book: number; chapter: number; verse: number; box: number; due: number } };
  steps: { key: [string, number]; value: { path: string; step: number; done: boolean; answer: string } };
  kv: { key: string; value: unknown };
  snapshots: { key: number; value: { at: number; text: string; why: string } };
}

export const DB_NAME = 'b4l-user';
/** Raise with a tested migration in upgrade() whenever the stores change. */
export const DB_VERSION = 1;
const KEEP_SNAPSHOTS = 7;

let dbp: Promise<IDBPDatabase<Schema>> | null = null;
const channel = typeof BroadcastChannel !== 'undefined' ? new BroadcastChannel('b4l-user') : null;
const listeners = new Set<(what: string) => void>();

channel?.addEventListener('message', (e) => listeners.forEach((l) => l(String(e.data))));

/** Calls [fn] when anything changes, here or in another tab. Returns a stop function. */
export function onChange(fn: (what: string) => void): () => void {
  listeners.add(fn);
  return () => listeners.delete(fn);
}

function changed(what: string) {
  listeners.forEach((l) => l(what));
  channel?.postMessage(what);
}

export function db(): Promise<IDBPDatabase<Schema>> {
  dbp ??= openDB<Schema>(DB_NAME, DB_VERSION, {
    upgrade(d, old) {
      if (old < 1) {
        const marks = d.createObjectStore('marks', { keyPath: ['book', 'chapter', 'verse'] });
        marks.createIndex('chapter', ['book', 'chapter']);
        marks.createIndex('at', 'at');
        d.createObjectStore('read', { keyPath: ['book', 'chapter'] });
        d.createObjectStore('lists', { keyPath: 'id', autoIncrement: true });
        const items = d.createObjectStore('items', { keyPath: ['list', 'book', 'chapter', 'verse'] });
        items.createIndex('list', 'list');
        d.createObjectStore('memory', { keyPath: ['book', 'chapter', 'verse'] });
        d.createObjectStore('steps', { keyPath: ['path', 'step'] });
        d.createObjectStore('kv');
        d.createObjectStore('snapshots', { keyPath: 'at' });
      }
    },
    blocking() {
      // A newer version of the site opened in another tab: let it upgrade.
      void dbp?.then((d) => d.close());
      dbp = null;
    },
  });
  return dbp;
}

/** For tests: forget the open connection. */
export async function closeForTests() {
  if (dbp) (await dbp).close();
  dbp = null;
}

// Marks.

const empty = (m: Mark) => m.highlight === null && !m.bookmarked && !m.note.trim() && !m.folder;

export const NO_MARK: Mark = { highlight: null, bookmarked: false, note: '', folder: '' };

export async function chapterMarks(book: number, chapter: number): Promise<Map<number, Mark>> {
  const rows = await (await db()).getAllFromIndex('marks', 'chapter', [book, chapter]);
  return new Map(rows.map((r) => [r.verse, { highlight: r.highlight, bookmarked: r.bookmarked, note: r.note, folder: r.folder }]));
}

export async function getMark(book: number, chapter: number, verse: number): Promise<Mark> {
  const r = await (await db()).get('marks', [book, chapter, verse]);
  return r ? { highlight: r.highlight, bookmarked: r.bookmarked, note: r.note, folder: r.folder } : { ...NO_MARK };
}

export async function saveMark(book: number, chapter: number, verse: number, mark: Mark) {
  const d = await db();
  if (empty(mark)) await d.delete('marks', [book, chapter, verse]);
  else await d.put('marks', { ...mark, book, chapter, verse, at: Date.now() });
  changed('marks');
}

export async function allMarks(): Promise<MarkRow[]> {
  return (await db()).getAll('marks');
}

// Chapters read.

export async function markRead(book: number, chapter: number, at = Date.now()) {
  await (await db()).put('read', { book, chapter, at });
  changed('read');
}

export async function markUnread(book: number, chapter: number) {
  await (await db()).delete('read', [book, chapter]);
  changed('read');
}

export async function isRead(book: number, chapter: number) {
  return !!(await (await db()).get('read', [book, chapter]));
}

export async function chaptersRead(): Promise<Map<string, number>> {
  const rows = await (await db()).getAll('read');
  return new Map(rows.map((r) => [`${r.book}.${r.chapter}`, r.at]));
}

// Reading lists.

export async function lists(): Promise<{ id: number; name: string; size: number }[]> {
  const d = await db();
  const all = await d.getAll('lists');
  return Promise.all(all.map(async (l) => ({ id: l.id!, name: l.name, size: await d.countFromIndex('items', 'list', l.id!) })));
}

export async function createList(name: string): Promise<number> {
  const id = (await (await db()).add('lists', { name })) as number;
  changed('lists');
  return id;
}

export async function addItem(list: number, book: number, chapter: number, verse: number) {
  const d = await db();
  const tx = d.transaction('items', 'readwrite');
  if (!(await tx.store.get([list, book, chapter, verse]))) {
    const items = await tx.store.index('list').getAll(list);
    const pos = items.reduce((m, i) => Math.max(m, i.pos), -1) + 1;
    await tx.store.put({ list, pos, book, chapter, verse });
  }
  await tx.done;
  changed('lists');
}

export async function items(list: number) {
  const rows = await (await db()).getAllFromIndex('items', 'list', list);
  return rows.sort((a, b) => a.pos - b.pos);
}

// Small values: plans, learning cards, when a backup was last saved.

export async function getValue<T>(key: string): Promise<T | undefined> {
  return (await db()).get('kv', key) as Promise<T | undefined>;
}

export async function setValue(key: string, value: unknown) {
  await (await db()).put('kv', value, key);
  changed('kv');
}

/** Saves a value that is not part of the reader's work (sync's own notes), without telling anyone. */
export async function setQuiet(key: string, value: unknown) {
  await (await db()).put('kv', value, key);
}

// Backups.

type AnyTx = IDBPTransaction<Schema, ('marks' | 'read' | 'lists' | 'items' | 'memory' | 'steps' | 'kv')[], IDBTransactionMode>;
const BACKUP_STORES = ['marks', 'read', 'lists', 'items', 'memory', 'steps', 'kv'] as const;

/** Everything in [tx]'s stores, as backup data. */
async function collect(tx: AnyTx): Promise<BackupData> {
  const kvStore = tx.objectStore('kv');
  const [marks, read, listRows, itemRows, memory, steps, kvKeys] = await Promise.all([
    tx.objectStore('marks').getAll(),
    tx.objectStore('read').getAll(),
    tx.objectStore('lists').getAll(),
    tx.objectStore('items').getAll(),
    tx.objectStore('memory').getAll(),
    tx.objectStore('steps').getAll(),
    kvStore.getAllKeys(),
  ]);
  const plans: Record<string, number[]> = {};
  for (const k of kvKeys) if (k.startsWith('plan.')) plans[k.slice(5)] = ((await kvStore.get(k)) as number[]) ?? [];
  return {
    marks: marks.map((m) => ({ book: m.book, chapter: m.chapter, verse: m.verse, mark: { highlight: m.highlight, bookmarked: m.bookmarked, note: m.note, folder: m.folder } })),
    read: read.map((r) => [r.book, r.chapter, r.at]),
    lists: listRows
      .sort((a, b) => a.id! - b.id!)
      .map((l) => ({
        name: l.name,
        items: itemRows
          .filter((i) => i.list === l.id)
          .sort((a, b) => a.pos - b.pos)
          .map((i) => [i.book, i.chapter, i.verse] as [number, number, number]),
      })),
    memory: memory
      .sort((a, b) => a.due - b.due || a.book - b.book || a.chapter - b.chapter || a.verse - b.verse)
      .map((m) => [m.book, m.chapter, m.verse, m.box, m.due]),
    steps: steps.sort((a, b) => a.path.localeCompare(b.path) || a.step - b.step).map((s) => [s.path, s.step, s.done, s.answer]),
    plans,
    ownPlans: ((await kvStore.get('ownPlans')) as OwnPlan[] | undefined) ?? [],
    following: ((await kvStore.get('following')) as string[] | undefined) ?? [],
    activePlan: ((await kvStore.get('activePlan')) as string | undefined) ?? null,
    vocab: ((await kvStore.get('vocabCards')) as string | undefined) ?? '',
    sermons: ((await kvStore.get('sermons')) as Sermon[] | undefined) ?? [],
    prayers: ((await kvStore.get('prayers')) as Prayer[] | undefined) ?? [],
    studies: ((await kvStore.get('studies')) as MyStudy[] | undefined) ?? [],
  };
}

/** Everything here, as the app's backup file. */
export async function makeBackup(): Promise<string> {
  const tx = (await db()).transaction([...BACKUP_STORES], 'readonly');
  const data = await collect(tx);
  await tx.done;
  return writeBackup(data);
}

/**
 * For sync: replaces what is here with [merged], but only if nothing changed
 * since [expected] was read (checked in the same transaction, so a change made
 * while the network was busy is never overwritten). Saves [base] as the copy
 * this device and the server now agree on. Returns false, changing nothing,
 * when something changed meanwhile.
 */
export async function applySynced(expected: string, merged: BackupData, base: string): Promise<boolean> {
  const d = await db();
  const tx = d.transaction([...BACKUP_STORES], 'readwrite');
  const here = await collect(tx);
  if (writeBackup(here) !== expected) {
    await tx.done;
    return false;
  }
  const changes = !sameWork(here, merged);
  if (changes) {
    const now = Date.now();
    const verse = (b: number, c: number, v: number) => `${b}.${c}.${v}`;
    // Marks: unchanged ones keep their time.
    const marks = tx.objectStore('marks');
    const want = new Map(merged.marks.filter((m) => !empty(m.mark)).map((m) => [verse(m.book, m.chapter, m.verse), m]));
    for (const row of await marks.getAll()) {
      const w = want.get(verse(row.book, row.chapter, row.verse));
      if (!w) await marks.delete([row.book, row.chapter, row.verse]);
      else {
        const same = w.mark.highlight === row.highlight && w.mark.bookmarked === row.bookmarked && w.mark.note === row.note && w.mark.folder === row.folder;
        if (!same) await marks.put({ ...w.mark, book: w.book, chapter: w.chapter, verse: w.verse, at: now });
        want.delete(verse(row.book, row.chapter, row.verse));
      }
    }
    for (const w of want.values()) await marks.put({ ...w.mark, book: w.book, chapter: w.chapter, verse: w.verse, at: now });

    const read = tx.objectStore('read');
    await read.clear();
    for (const [book, chapter, at] of merged.read) await read.put({ book, chapter, at });

    // Lists keep their number when their name stays, so their order here stays.
    const listStore = tx.objectStore('lists');
    const itemStore = tx.objectStore('items');
    const existing = (await listStore.getAll()).sort((a, b) => a.id! - b.id!);
    const ids = new Map<string, number>();
    for (const l of existing) {
      if (!ids.has(l.name) && merged.lists.some((m) => m.name === l.name)) ids.set(l.name, l.id!);
      else await listStore.delete(l.id!);
    }
    await itemStore.clear();
    for (const l of merged.lists) {
      const id = ids.get(l.name) ?? ((await listStore.add({ name: l.name })) as number);
      ids.set(l.name, id);
      let pos = 0;
      for (const [book, chapter, v] of l.items) {
        if (!(await itemStore.get([id, book, chapter, v]))) await itemStore.put({ list: id, pos: pos++, book, chapter, verse: v });
      }
    }

    const memory = tx.objectStore('memory');
    await memory.clear();
    for (const [book, chapter, v, box, due] of merged.memory) await memory.put({ book, chapter, verse: v, box, due });
    const steps = tx.objectStore('steps');
    await steps.clear();
    for (const [path, step, done, answer] of merged.steps) await steps.put({ path, step, done, answer });

    const kv = tx.objectStore('kv');
    for (const k of await kv.getAllKeys()) if (k.startsWith('plan.') && !(k.slice(5) in merged.plans)) await kv.put([], k);
    for (const [k, days] of Object.entries(merged.plans)) await kv.put(days, `plan.${k}`);
    await kv.put(merged.ownPlans, 'ownPlans');
    await kv.put(merged.following, 'following');
    if (merged.activePlan) await kv.put(merged.activePlan, 'activePlan');
    else await kv.delete('activePlan');
    if (merged.vocab) await kv.put(merged.vocab, 'vocabCards');
    else await kv.delete('vocabCards');
    await kv.put(merged.sermons ?? [], 'sermons');
    await kv.put(merged.prayers ?? [], 'prayers');
    await kv.put(merged.studies ?? [], 'studies');
  }
  await tx.objectStore('kv').put(base, 'sync.base');
  await tx.done;
  if (changes) changed('all');
  return true;
}

export interface Restored {
  marks: number;
  plans: number;
  lists: number;
}

/**
 * Adds what a backup holds to what is here, as the app does: marks replace
 * those on the same verses, ticked days and list items are added, a list of
 * the same name gains what it was missing. Checks the whole file first and
 * writes in one transaction, so a bad file changes nothing. A snapshot of
 * what was here is kept first.
 */
export async function restoreBackup(text: string): Promise<Restored> {
  const b = readBackup(text);
  await snapshot(msg('Before restoring a backup'), true);
  const d = await db();
  const tx = d.transaction(['marks', 'read', 'lists', 'items', 'memory', 'steps', 'kv'], 'readwrite');
  const now = Date.now();
  const marks = tx.objectStore('marks');
  for (const { book, chapter, verse, mark } of b.marks) {
    if (empty(mark)) await marks.delete([book, chapter, verse]);
    else await marks.put({ ...mark, book, chapter, verse, at: now });
  }
  const read = tx.objectStore('read');
  for (const [book, chapter, at] of b.read) {
    if (!(await read.get([book, chapter]))) await read.put({ book, chapter, at });
  }
  const listStore = tx.objectStore('lists');
  const itemStore = tx.objectStore('items');
  const existing = await listStore.getAll();
  for (const l of b.lists) {
    const id = existing.find((e) => e.name === l.name)?.id ?? ((await listStore.add({ name: l.name })) as number);
    if (!existing.some((e) => e.id === id)) existing.push({ id, name: l.name });
    let pos = (await itemStore.index('list').getAll(id)).reduce((m, i) => Math.max(m, i.pos), -1);
    for (const [book, chapter, verse] of l.items) {
      if (!(await itemStore.get([id, book, chapter, verse]))) await itemStore.put({ list: id, pos: ++pos, book, chapter, verse });
    }
  }
  const memory = tx.objectStore('memory');
  for (const [book, chapter, verse, box, due] of b.memory) await memory.put({ book, chapter, verse, box, due });
  const steps = tx.objectStore('steps');
  for (const [path, step, done, answer] of b.steps) await steps.put({ path, step, done, answer });

  const kv = tx.objectStore('kv');
  const own = ((await kv.get('ownPlans')) as OwnPlan[] | undefined) ?? [];
  for (const p of b.ownPlans) {
    const i = own.findIndex((x) => x.key === p.key);
    if (i >= 0) own[i] = p;
    else own.push(p);
  }
  await kv.put(own, 'ownPlans');
  let plans = 0;
  for (const [key, days] of Object.entries(b.plans)) {
    const have = ((await kv.get(`plan.${key}`)) as number[] | undefined) ?? [];
    await kv.put([...new Set([...have, ...days])].sort((x, y) => x - y), `plan.${key}`);
    plans++;
  }
  const following = ((await kv.get('following')) as string[] | undefined) ?? [];
  await kv.put([...new Set([...following, ...b.following])], 'following');
  if (b.activePlan && !(await kv.get('activePlan'))) await kv.put(b.activePlan, 'activePlan');
  if (b.sermons?.length) {
    const have = ((await kv.get('sermons')) as Sermon[] | undefined) ?? [];
    for (const n of b.sermons) {
      const i = have.findIndex((x) => x.id === n.id);
      if (i < 0) have.push(n);
      else if (n.at > have[i].at) have[i] = n;
    }
    await kv.put(have, 'sermons');
  }
  if (b.prayers?.length) {
    const have = ((await kv.get('prayers')) as Prayer[] | undefined) ?? [];
    for (const n of b.prayers) {
      const i = have.findIndex((x) => x.id === n.id);
      if (i < 0) have.push(n);
      else if (n.at > have[i].at) have[i] = n;
    }
    await kv.put(have, 'prayers');
  }
  if (b.studies?.length) {
    const have = ((await kv.get('studies')) as MyStudy[] | undefined) ?? [];
    for (const n of b.studies) {
      const i = have.findIndex((x) => x.id === n.id);
      if (i < 0) have.push(n);
      else if (n.at > have[i].at) have[i] = n;
    }
    await kv.put(have, 'studies');
  }
  if (b.vocab) await kv.put(mergeVocab(((await kv.get('vocabCards')) as string | undefined) ?? '', b.vocab), 'vocabCards');
  await tx.done;
  changed('all');
  return { marks: b.marks.length, plans, lists: b.lists.length };
}

/** How many things here would be lost with the browser's data (as `kept` in the app). */
export async function kept(): Promise<number> {
  const d = await db();
  const steps = await d.getAll('steps');
  return (await d.count('marks')) + (await d.count('items')) + (await d.count('memory')) + steps.filter((s) => s.answer).length;
}

// Snapshots: automatic backups kept inside the browser, so a bad write or a
// bad update can be undone. One a day at most, unless [force]; the last
// KEEP_SNAPSHOTS are kept.

export async function snapshot(why = msg('Daily copy'), force = false) {
  const d = await db();
  const last = (await d.getAll('snapshots')).sort((a, b) => b.at - a.at)[0];
  if (!force && last && dayNumber(new Date(last.at)) === dayNumber()) return;
  if ((await kept()) === 0 && !force) return;
  const text = await makeBackup();
  if (last && last.text === text && !force) return;
  await d.put('snapshots', { at: Date.now(), text, why });
  const all = await d.getAllKeys('snapshots');
  for (const k of all.sort((a, b) => b - a).slice(KEEP_SNAPSHOTS)) await d.delete('snapshots', k);
}

export async function snapshots() {
  return (await (await db()).getAll('snapshots')).sort((a, b) => b.at - a.at);
}

// Verses learned by heart.

export async function learn(book: number, chapter: number, verse: number) {
  const d = await db();
  if (!(await d.get('memory', [book, chapter, verse]))) await d.put('memory', { book, chapter, verse, box: 0, due: dayNumber() });
  changed('memory');
}

export async function isLearning(book: number, chapter: number, verse: number) {
  return !!(await (await db()).get('memory', [book, chapter, verse]));
}

export async function forget(book: number, chapter: number, verse: number) {
  await (await db()).delete('memory', [book, chapter, verse]);
  changed('memory');
}

export { MEMORY_GAPS };

// Shared studies (see share.ts).


export interface StudyAdded {
  added: number;
  kept: number;
  where: string;
}

/**
 * Adds a study to what the reader has, as addStudy and addPlan do in the app.
 * A list joins the list of the same name or becomes a new one. Notes go in a
 * folder of the study's name; a verse where the reader already wrote something
 * else is left alone. A plan is followed: a ready-made one by its key, any
 * other as one of the reader's own, unless they already have one just like it.
 */
export async function addStudy(study: Study): Promise<StudyAdded> {
  if (study.kind === 'list') {
    const existing = (await lists()).find((l) => l.name === study.title);
    const id = existing?.id ?? (await createList(study.title));
    const before = (await items(id)).length;
    for (const e of study.entries) await addItem(id, e.book, e.chapter, e.verse);
    const added = (await items(id)).length - before;
    return { added, kept: study.entries.length - added, where: study.title };
  }
  if (study.kind === 'notes') {
    let added = 0;
    let keptCount = 0;
    for (const e of study.entries) {
      const mark = await getMark(e.book, e.chapter, e.verse);
      if (mark.note && mark.note !== e.note) {
        keptCount++;
        continue;
      }
      await saveMark(e.book, e.chapter, e.verse, {
        highlight: mark.highlight ?? e.highlight,
        bookmarked: mark.bookmarked,
        note: e.note || mark.note,
        folder: mark.folder || study.title,
      });
      added++;
    }
    return { added, kept: keptCount, where: study.title };
  }
  // A plan.
  const following = (await getValue<string[]>('following')) ?? [];
  const follow = async (key: string) => {
    if (!following.includes(key)) await setValue('following', [...following, key]);
    await setValue('activePlan', key);
  };
  if (study.planKey && !study.planKey.startsWith('own.')) {
    const had = following.includes(study.planKey);
    await follow(study.planKey);
    return { added: had ? 0 : 1, kept: had ? 1 : 0, where: study.title };
  }
  const chapters = study.entries.map((e) => [e.book, e.chapter] as [number, number]);
  const own = (await getValue<OwnPlan[]>('ownPlans')) ?? [];
  const copy = own.find(
    (p) => p.title === study.title && p.days === study.days && p.chapters.length === chapters.length && p.chapters.every((c, i) => c[0] === chapters[i][0] && c[1] === chapters[i][1]),
  );
  if (copy) {
    await follow(copy.key);
    return { added: 0, kept: 1, where: copy.title };
  }
  const key = `own.${Date.now() * 1000}`;
  await setValue('ownPlans', [...own, { key, title: study.title, days: study.days, chapters }]);
  await follow(key);
  return { added: 1, kept: 0, where: study.title };
}

// Study paths: each step's done mark and written answer, under the path's id.

export interface StepRow {
  done: boolean;
  answer: string;
}

export async function pathSteps(path: string): Promise<Map<number, StepRow>> {
  const rows = await (await db()).getAll('steps', IDBKeyRange.bound([path, -Infinity], [path, Infinity]));
  return new Map(rows.map((r) => [r.step, { done: r.done, answer: r.answer }]));
}

/** Changes what is given and keeps the rest. */
export async function saveStep(path: string, step: number, change: Partial<StepRow>) {
  const d = await db();
  const tx = d.transaction('steps', 'readwrite');
  const old = await tx.store.get([path, step]);
  await tx.store.put({ path, step, done: change.done ?? old?.done ?? false, answer: change.answer ?? old?.answer ?? '' });
  await tx.done;
  changed('steps');
}

/** Paths with anything saved. */
export async function startedPaths(): Promise<string[]> {
  const rows = await (await db()).getAll('steps');
  return [...new Set(rows.map((r) => r.path))];
}

export interface MemoryRow {
  book: number;
  chapter: number;
  verse: number;
  box: number;
  due: number;
}

/** Every verse being learned, soonest due first. */
export async function memories(): Promise<MemoryRow[]> {
  const rows = await (await db()).getAll('memory');
  return rows.sort((a, b) => a.due - b.due || a.book - b.book || a.chapter - b.chapter || a.verse - b.verse);
}

/** Moves a verse on after practice: further away when it was known, else back to the start. */
export async function practised(m: MemoryRow, knew: boolean, now = new Date()) {
  const box = knew ? Math.min(m.box + 1, MEMORY_GAPS.length - 1) : 0;
  await (await db()).put('memory', { book: m.book, chapter: m.chapter, verse: m.verse, box, due: dayNumber(now) + MEMORY_GAPS[box] });
  changed('memory');
}
