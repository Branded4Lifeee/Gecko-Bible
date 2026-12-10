// An optional backup file that the browser keeps up to date (File System
// Access API; Chrome and Edge on computers and Android). The file handle is kept
// in IndexedDB; the browser may ask for permission again on a later visit.
import { getValue, setValue, makeBackup, onChange } from './store';
import { dayNumber } from './backup';

type Handle = FileSystemFileHandle & {
  queryPermission?: (o: { mode: 'readwrite' }) => Promise<PermissionState>;
  requestPermission?: (o: { mode: 'readwrite' }) => Promise<PermissionState>;
};

export const autoFileState = $state({ name: '' as string, needsPermission: false });

let handle: Handle | null = null;
let timer: ReturnType<typeof setTimeout> | null = null;
let writing = false;

export function autoFileSupported(): boolean {
  return typeof window !== 'undefined' && 'showSaveFilePicker' in window;
}

export function autoFileName() {
  return autoFileState.name;
}

async function write() {
  if (!handle) return;
  writing = true;
  try {
    if ((await handle.queryPermission?.({ mode: 'readwrite' })) !== 'granted') {
      autoFileState.needsPermission = true;
      return;
    }
    const w = await handle.createWritable();
    await w.write(await makeBackup());
    await w.close();
    await setValue('backedUp', dayNumber());
  } catch {
    autoFileState.needsPermission = true;
  } finally {
    writing = false;
  }
}

function soon() {
  if (timer) clearTimeout(timer);
  timer = setTimeout(write, 4000);
}

/** Picks the file (or asks again for permission to write to it). */
export async function chooseAutoFile(again: boolean) {
  if (again && handle) {
    if ((await handle.requestPermission?.({ mode: 'readwrite' })) === 'granted') {
      autoFileState.needsPermission = false;
      await write();
    }
    return;
  }
  const picker = (window as unknown as { showSaveFilePicker: (o: object) => Promise<Handle> }).showSaveFilePicker;
  try {
    handle = await picker({
      suggestedName: 'branded-4-life-backup.json',
      types: [{ description: 'Backup', accept: { 'application/json': ['.json'] } }],
    });
  } catch {
    return; // Cancelled.
  }
  await setValue('autoFile', handle);
  autoFileState.name = handle.name;
  autoFileState.needsPermission = false;
  await write();
}

export async function stopAutoFile() {
  handle = null;
  autoFileState.name = '';
  await setValue('autoFile', null);
}

let started = false;
/** Picks up a file chosen on an earlier visit and writes to it after each change. */
export async function startAutoFile() {
  if (started || !autoFileSupported()) return;
  started = true;
  handle = ((await getValue<Handle>('autoFile')) ?? null) as Handle | null;
  if (handle) {
    autoFileState.name = handle.name;
    autoFileState.needsPermission = (await handle.queryPermission?.({ mode: 'readwrite' })) !== 'granted';
  }
  onChange(() => {
    if (!writing && handle) soon();
  });
}
