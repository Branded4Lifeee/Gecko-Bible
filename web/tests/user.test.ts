import 'fake-indexeddb/auto';
import { beforeEach, describe, expect, it } from 'vitest';
import { readBackup, BackupError, mergeVocab } from '../src/lib/user/backup';
import * as store from '../src/lib/user/store';

// A backup as the Android app writes it (makeBackup in lib/data/backup.dart).
const android = JSON.stringify({
  geckoBible: 1,
  marks: [
    [1, 1, 1, 0, false, 'In the beginning', ],
    [19, 23, 1, null, true, ''],
    [43, 3, 16, 2, true, 'Loved'],
  ],
  folders: [[43, 3, 16, 'Gospel']],
  read: [[1, 1, 1733800000000], [19, 23, 1733800001000]],
  lists: [{ name: 'Comfort', items: [[19, 23, 0], [43, 14, 1]] }],
  memory: [[43, 3, 16, 2, 20430]],
  steps: [['creation', 0, 1, 'God made light first']],
  plans: { mcheyne: [0, 1, 2], luke: [0] },
  ownPlans: [{ key: 'own.1', title: 'Psalms of comfort', days: 2, chapters: [[19, 23], [19, 91]] }],
  following: ['mcheyne', 'own.1'],
  activePlan: 'mcheyne',
  vocab: 'H430,3,20440;G26,1,20431',
});

beforeEach(async () => {
  await store.closeForTests();
  await new Promise<void>((r) => {
    const q = indexedDB.deleteDatabase(store.DB_NAME);
    q.onsuccess = q.onerror = q.onblocked = () => r();
  });
});

describe('backup file', () => {
  it('reads the Android app’s backup', () => {
    const b = readBackup(android);
    expect(b.marks).toHaveLength(3);
    expect(b.marks[2].mark).toEqual({ highlight: 2, bookmarked: true, note: 'Loved', folder: 'Gospel' });
    expect(b.steps[0]).toEqual(['creation', 0, true, 'God made light first']);
  });
  it('refuses what is not a backup, and damaged ones', () => {
    expect(() => readBackup('hello')).toThrow(BackupError);
    expect(() => readBackup('{"marks": []}')).toThrow('Not a Branded 4 Life backup');
    expect(() => readBackup('{"geckoBible":1,"marks":[[1,1,1,9,false,""]]}')).toThrow('Damaged backup');
    expect(() => readBackup('{"geckoBible":1,"marks":[],"ownPlans":[{"key":"x","title":"t","days":1,"chapters":[]}]}')).toThrow('Damaged');
  });
  it('merges learning cards, keeping the further-along one', () => {
    expect(mergeVocab('H1,2,10;H2,4,10', 'H1,3,12;H2,1,5;H3,1,1')).toBe('H1,3,12;H2,4,10;H3,1,1');
  });
});

describe('saving on the device', () => {
  it('saves a mark at once and reads it back', async () => {
    await store.saveMark(1, 1, 1, { highlight: 1, bookmarked: false, note: 'x', folder: '' });
    expect((await store.chapterMarks(1, 1)).get(1)?.highlight).toBe(1);
    await store.saveMark(1, 1, 1, { ...store.NO_MARK });
    expect((await store.chapterMarks(1, 1)).size).toBe(0);
  });

  it('restores an Android backup and writes it back the same', async () => {
    const got = await store.restoreBackup(android);
    expect(got).toEqual({ marks: 3, plans: 2, lists: 1 });
    const again = JSON.parse(await store.makeBackup());
    const original = JSON.parse(android);
    for (const key of ['marks', 'folders', 'read', 'lists', 'memory', 'steps', 'plans', 'ownPlans', 'following', 'activePlan', 'vocab']) {
      expect(again[key], key).toEqual(original[key]);
    }
    expect(again.geckoBible).toBe(1);
  });

  it('restoring twice adds nothing twice', async () => {
    await store.restoreBackup(android);
    await store.restoreBackup(android);
    const again = JSON.parse(await store.makeBackup());
    expect(again.lists[0].items).toHaveLength(2);
    expect(again.marks).toHaveLength(3);
    expect(again.ownPlans).toHaveLength(1);
  });

  it('a damaged backup changes nothing', async () => {
    await store.saveMark(2, 1, 1, { highlight: 0, bookmarked: false, note: '', folder: '' });
    const before = await store.makeBackup();
    await expect(store.restoreBackup('{"geckoBible":1,"marks":[[1,1,1,0,false,"a"],[1,1]]}')).rejects.toThrow('Damaged');
    expect(await store.makeBackup()).toBe(before);
  });

  it('keeps a snapshot before restoring', async () => {
    await store.saveMark(2, 1, 1, { highlight: 0, bookmarked: false, note: '', folder: '' });
    await store.restoreBackup(android);
    const snaps = await store.snapshots();
    expect(snaps).toHaveLength(1);
    expect(JSON.parse(snaps[0].text).marks).toHaveLength(1);
  });
});
