// The calm "Saved on this device" state, and asking the browser to keep the data.

export const status = $state({
  /** 'idle' before anything was saved this visit. */
  state: 'idle' as 'idle' | 'saving' | 'saved' | 'failed',
  /** Whether the browser promised to keep the data (navigator.storage.persist). */
  persisted: null as boolean | null,
  /** Counts finished saves, so the "Saved" note can show again after each. */
  saves: 0,
});

let pending = 0;

/** Runs a save and shows its state. A failure is shown, never hidden. */
export async function saving<T>(work: Promise<T>): Promise<T> {
  pending++;
  status.state = 'saving';
  try {
    const r = await work;
    if (--pending === 0) {
      status.state = 'saved';
      status.saves++;
    }
    return r;
  } catch (e) {
    pending--;
    status.state = 'failed';
    throw e;
  }
}

/** Asks the browser to keep the site's data even when space runs low. */
export async function askToKeep(): Promise<boolean | null> {
  if (!navigator.storage?.persist) return (status.persisted = null);
  try {
    status.persisted = (await navigator.storage.persisted()) || (await navigator.storage.persist());
  } catch {
    status.persisted = false;
  }
  return status.persisted;
}
