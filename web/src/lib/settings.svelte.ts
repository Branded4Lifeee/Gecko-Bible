// Reading settings. Kept in localStorage (small, read before the first paint).
// The reader's own work (notes, marks, plans) is kept in IndexedDB instead.
import { isThemeName, type ThemeName } from './themes';

export interface Place {
  book: number;
  chapter: number;
  /** A verse to bring into view, when one was asked for. */
  verse?: number;
}

interface Stored {
  theme: ThemeName;
  textSize: number;
  lineSpacing: number;
  font: 'classic' | 'clear';
  /** Wider letters and words, for easier reading. */
  airy: boolean;
  /** A band that follows the finger or pointer along the line being read. */
  ruler: boolean;
  showOriginal: boolean;
  showArt: boolean;
  showNotes: boolean;
  translation: string | null;
  focus: boolean;
  place: Place;
  /** Daily prayer in the traditional wording (Rite One). */
  prayerTraditional: boolean;
  /** Who reads aloud (lib/voice/voices.dart ids), and how fast. */
  voice: string;
  speed: number;
}

const KEY = 'b4l.settings';
export const MIN_TEXT = 14;
export const MAX_TEXT = 40;
export const LINE_SPACINGS = [1, 1.15, 1.3];

const defaults: Stored = {
  theme: 'dark',
  textSize: 19,
  lineSpacing: 1,
  font: 'classic',
  airy: false,
  ruler: false,
  showOriginal: true,
  showArt: true,
  showNotes: true,
  translation: null,
  focus: false,
  place: { book: 1, chapter: 1 },
  prayerTraditional: false,
  voice: 'phone',
  speed: 1,
};

function read(): Stored {
  try {
    const raw = JSON.parse(localStorage.getItem(KEY) ?? '{}');
    const s = { ...defaults, ...raw };
    if (!isThemeName(s.theme)) s.theme = defaults.theme;
    s.textSize = Math.min(MAX_TEXT, Math.max(MIN_TEXT, Number(s.textSize) || defaults.textSize));
    if (!LINE_SPACINGS.includes(s.lineSpacing)) s.lineSpacing = 1;
    return s;
  } catch {
    return { ...defaults };
  }
}

export const settings: Stored = $state(read());

export function persistSettings() {
  $effect.root(() => {
    $effect(() => {
      const snapshot = JSON.stringify(settings);
      try {
        localStorage.setItem(KEY, snapshot);
        localStorage.setItem('b4l.theme', settings.theme);
      } catch {}
    });
  });
}
