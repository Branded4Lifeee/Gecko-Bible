// Working offline and installing: the service worker (sw/sw.js), the "new
// version ready" message, the browser's install prompt, and the offline pack.
import { at } from './base';
import type { Book } from './data';

export const pwa = $state({
  /** A new version is installed and waits for the reader to agree. */
  updateReady: false,
  /** The browser offered to install the app (Chrome, Edge, Samsung). */
  canInstall: false,
  /** Running as an installed app. */
  installed: typeof matchMedia !== 'undefined' && matchMedia('(display-mode: standalone)').matches,
});

let waiting: ServiceWorker | null = null;
let prompt: (Event & { prompt: () => Promise<void>; userChoice: Promise<{ outcome: string }> }) | null = null;

export function startPwa() {
  if (typeof window === 'undefined') return;
  addEventListener('beforeinstallprompt', (e) => {
    e.preventDefault();
    prompt = e as typeof prompt;
    pwa.canInstall = true;
  });
  addEventListener('appinstalled', () => {
    pwa.canInstall = false;
    pwa.installed = true;
  });
  if (!('serviceWorker' in navigator) || import.meta.env.DEV) return;
  void navigator.serviceWorker.register(at('sw.js'), { scope: at('') }).then((reg) => {
    const watch = (w: ServiceWorker | null) => {
      if (!w) return;
      const check = () => {
        // A first install has nothing to replace; only an update asks.
        if (w.state === 'installed' && navigator.serviceWorker.controller) {
          waiting = w;
          pwa.updateReady = true;
        }
      };
      check();
      w.addEventListener('statechange', check);
    };
    watch(reg.waiting);
    reg.addEventListener('updatefound', () => watch(reg.installing));
    // Look for a new version when the reader comes back to the tab.
    document.addEventListener('visibilitychange', () => {
      if (!document.hidden) void reg.update().catch(() => {});
    });
  });
  let reloading = false;
  navigator.serviceWorker?.addEventListener('controllerchange', () => {
    if (reloading || !waiting) return;
    reloading = true;
    location.reload();
  });
}

/** Moves to the new version: the page reloads once it has taken over. */
export function applyUpdate() {
  waiting?.postMessage('update');
}

export async function install(): Promise<boolean> {
  if (!prompt) return false;
  await prompt.prompt();
  const { outcome } = await prompt.userChoice;
  prompt = null;
  pwa.canInstall = false;
  return outcome === 'accepted';
}

// The offline pack: every book's text and the small files the pages need, kept
// by the service worker's data cache. Chapters already read are kept anyway.

const SMALL = ['books.json', 'manifest.json', 'art.json', 'omitted.json', 'names.json', 'lengths.json', 'plans.json', 'paths.json', 'feasts.json', 'charts.json', 'map.json', 'credits.json'];
const PRAYER = ['psalter', 'lectionary', 'collects', 'morning-rite-one', 'morning-rite-two', 'noonday', 'evening-rite-one', 'evening-rite-two', 'compline'].map((f) => `prayer/${f}.json`);

export function packFiles(books: Book[]): string[] {
  return [...SMALL, ...PRAYER, ...books.map((b) => `text/${b.id}.json`)];
}

/** How many of the pack's files are kept already. */
export async function packKept(books: Book[]): Promise<number> {
  if (!('caches' in globalThis)) return 0;
  const cache = await caches.open('data-1');
  const kept = await Promise.all(packFiles(books).map((f) => cache.match(at(`data/${f}`), { ignoreVary: true })));
  return kept.filter(Boolean).length;
}

/** Fetches the pack, a few files at a time; the service worker keeps each one. */
export async function downloadPack(books: Book[], progress: (done: number, all: number) => void): Promise<number> {
  const files = packFiles(books);
  const cache = await caches.open('data-1');
  let done = 0;
  let failed = 0;
  const queue = [...files];
  const one = async () => {
    for (let f = queue.shift(); f; f = queue.shift()) {
      const url = at(`data/${f}`);
      try {
        if (!(await cache.match(url, { ignoreVary: true }))) {
          const r = await fetch(url);
          // Kept here too, in case no service worker is running yet.
          if (r.ok) await cache.put(url, r);
          else failed++;
        }
      } catch {
        failed++;
      }
      progress(++done, files.length);
    }
  };
  await Promise.all([one(), one(), one(), one()]);
  return failed;
}
