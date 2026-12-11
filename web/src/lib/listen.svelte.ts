// Reading aloud (lib/voice/player.dart): the browser's own voice, people's
// recordings, or the computer voices, with the verse being read lit up as it
// goes. One reading at a time, for the whole site.
import { chapter as loadChapter, type Book, type Verse } from './data';
import { at } from './base';
import { msg, t } from './i18n/index.svelte';
import { settings, type Place } from './settings.svelte';
import { canSpeak, voiceFor } from './speech';

export type VoiceKind = 'phone' | 'person' | 'computer';
export interface Voice {
  id: string;
  name: string;
  kind: VoiceKind;
  about: string;
}

export const VOICES: Voice[] = [
  { id: 'phone', name: msg('This device'), kind: 'phone', about: msg('Your device reads every book, with nothing to download.') },
  { id: 'hays', name: 'Barry Hays', kind: 'person', about: msg("A person's recording of the 66 books.") },
  { id: 'souer', name: 'Bob Souer', kind: 'person', about: msg("A person's recording of the 66 books.") },
  { id: 'gilbert', name: 'Jordan Gilbert', kind: 'person', about: msg("A person's recording of the 66 books.") },
  { id: 'af_heart', name: 'Hannah', kind: 'computer', about: msg('A computer voice, American. Reads every book.') },
  { id: 'af_bella', name: 'Bella', kind: 'computer', about: msg('A computer voice, American. Reads every book.') },
  { id: 'bf_emma', name: 'Emma', kind: 'computer', about: msg('A computer voice, British. Reads every book.') },
];
const MICHAEL: Voice = { id: 'am_michael', name: 'Michael', kind: 'computer', about: msg('A computer voice, American.') };

export const voiceById = (id: string) => VOICES.find((v) => v.id === id) ?? VOICES[0];

// The 66 books people recorded (recordedBooks in the app).
const RECORDED = new Set('GEN EXO LEV NUM DEU JOS JDG RUT 1SA 2SA 1KI 2KI 1CH 2CH EZR NEH EST JOB PSA PRO ECC SNG ISA JER LAM EZK DAN HOS JOL AMO OBA JON MIC NAM HAB ZEP HAG ZEC MAL MAT MRK LUK JHN ACT ROM 1CO 2CO GAL EPH PHP COL 1TH 2TH 1TI 2TI TIT PHM HEB JAS 1PE 2PE 1JN 2JN 3JN JUD REV'.split(' '));

/** Who actually reads a book: a person's recording covers the 66 books; Michael stands in elsewhere. */
export function readerFor(voice: Voice, book: Book): Voice {
  return voice.kind === 'person' && !RECORDED.has(book.code) ? MICHAEL : voice;
}

interface Timing {
  ord: number;
  times: Int32Array;
  end: number;
}

export const listen = $state({
  /** Whether the player bar is up. */
  open: false,
  playing: false,
  loading: false,
  problem: '',
  place: null as Place | null,
  /** The verse being read, by its place in the chapter, and how much of it (0 to 1). */
  ord: -1,
  fill: 0,
  reader: '' as string,
});

let books: Book[] = [];
let navigate: (p: Place) => void = () => {};
let verses: Verse[] = [];
let audio: HTMLAudioElement | null = null;
let timings: Timing[] = [];
let frame = 0;
let turn = 0;

/** Set once by the app: the books, and how to turn to a chapter. */
export function connectListen(all: Book[], go: (p: Place) => void) {
  books = all;
  navigate = go;
}

async function decodeTimes(bytes: ArrayBuffer): Promise<Timing[]> {
  const text = await new Response(new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'))).text();
  const data = JSON.parse(text) as { v: number; verses: { o: number; s: number; d: number[]; e: number }[] };
  if (data.v !== 1) return [];
  return data.verses
    .filter((v) => v.d.length)
    .map((v) => {
      let t = v.s * 10;
      const times = new Int32Array(v.d.length);
      v.d.forEach((d, i) => (times[i] = t += d * 10));
      return { ord: v.o, times, end: v.e * 10 };
    });
}

/** How much of a verse has been said at [ms] (VerseTiming.filled). */
function filled(v: Timing, ms: number): number {
  const n = v.times.length;
  if (ms < v.times[0]) return 0;
  if (ms >= v.end) return 1;
  let low = 0;
  let high = n - 1;
  while (low < high) {
    const mid = (low + high + 1) >> 1;
    if (v.times[mid] <= ms) low = mid;
    else high = mid - 1;
  }
  const next = low + 1 < n ? v.times[low + 1] : v.end;
  const part = next > v.times[low] ? (ms - v.times[low]) / (next - v.times[low]) : 1;
  return Math.min(1, (low + part) / n);
}

function tick() {
  if (!audio || !listen.playing) return;
  const ms = audio.currentTime * 1000;
  let found: Timing | null = timings[0] ?? null;
  for (const v of timings) {
    if (v.times[0] > ms) break;
    found = v;
  }
  if (found) {
    listen.ord = found.ord;
    listen.fill = filled(found, ms);
  }
  frame = requestAnimationFrame(tick);
}

function stopSound() {
  turn++;
  cancelAnimationFrame(frame);
  if (audio) {
    audio.pause();
    audio.removeAttribute('src');
    audio.load();
  }
  if (canSpeak) speechSynthesis.cancel();
}

/** Starts reading [place] from its verse (or the top). */
export async function play(place: Place, fromOrd?: number) {
  stopSound();
  const mine = turn;
  const book = books.find((b) => b.id === place.book);
  if (!book) return;
  Object.assign(listen, { open: true, playing: true, loading: true, problem: '', place: { book: place.book, chapter: place.chapter }, ord: -1, fill: 0 });
  verses = await loadChapter(place.book, place.chapter).catch(() => []);
  if (mine !== turn) return;
  const start = fromOrd ?? (place.verse ? Math.max(0, verses.findIndex((v) => parseInt(v.label) === place.verse)) : 0);
  const voice = readerFor(voiceById(settings.voice), book);
  listen.reader = t(voice.name);
  if (voice.kind === 'phone') return phone(start, mine);

  audio ??= new Audio();
  audio.preload = 'auto';
  const base = at(`api/voice/${voice.id}/${book.code}/${place.chapter}`);
  timings = [];
  fetch(`${base}.times`)
    .then((r) => (r.ok ? r.arrayBuffer() : Promise.reject()))
    .then(decodeTimes)
    .then((t) => mine === turn && (timings = t))
    .catch(() => {});
  audio.src = `${base}.${voice.kind === 'person' ? 'mp3' : 'ogg'}`;
  audio.playbackRate = settings.speed;
  audio.onended = () => mine === turn && next();
  audio.onerror = () => {
    if (mine !== turn) return;
    Object.assign(listen, { playing: false, loading: false, problem: t('{voice}\'s reading of this could not be played. Try again with a connection, or choose another voice.', { voice: t(voice.name) }) });
  };
  audio.onplaying = () => mine === turn && (listen.loading = false);
  try {
    await audio.play();
    if (start > 0) {
      // Jump to the verse asked for once the timings are in.
      const seek = () => {
        const t = timings.find((v) => v.ord >= start);
        if (t && audio) audio.currentTime = t.times[0] / 1000;
      };
      if (timings.length) seek();
      else setTimeout(seek, 800);
    }
    frame = requestAnimationFrame(tick);
  } catch {
    if (mine === turn) Object.assign(listen, { playing: false, loading: false });
  }
}

function phone(start: number, mine: number) {
  if (!canSpeak) {
    Object.assign(listen, { playing: false, loading: false, problem: t('This browser cannot read aloud. Choose a recorded voice instead.') });
    return;
  }
  listen.loading = false;
  const v = voiceFor('en');
  const sayFrom = (i: number) => {
    if (mine !== turn) return;
    while (i < verses.length && (!verses[i].english.trim() || verses[i].label === '0' && !verses[i].english)) i++;
    if (i >= verses.length) return next();
    const text = verses[i].english;
    listen.ord = i;
    listen.fill = 0;
    const u = new SpeechSynthesisUtterance(text);
    if (v) u.voice = v;
    u.lang = v?.lang ?? 'en';
    u.rate = settings.speed;
    u.onboundary = (e) => mine === turn && (listen.fill = Math.min(1, (e.charIndex + (e.charLength || 0)) / text.length));
    u.onend = () => mine === turn && listen.playing && sayFrom(i + 1);
    speechSynthesis.speak(u);
  };
  sayFrom(start);
}

/** On to the next chapter, as the app does, until the book's end. */
function next() {
  const p = listen.place;
  const book = p && books.find((b) => b.id === p.book);
  if (!p || !book || p.chapter >= book.chapters) {
    Object.assign(listen, { playing: false, ord: -1, fill: 0 });
    return;
  }
  const to = { book: p.book, chapter: p.chapter + 1 };
  navigate(to);
  void play(to);
}

export function pause() {
  listen.playing = false;
  cancelAnimationFrame(frame);
  if (audio && audio.src) audio.pause();
  if (canSpeak) speechSynthesis.cancel();
}

export function resume() {
  if (!listen.place) return;
  if (audio && audio.src && !audio.ended && settings.voice !== 'phone') {
    listen.playing = true;
    void audio.play();
    frame = requestAnimationFrame(tick);
  } else void play(listen.place, Math.max(0, listen.ord));
}

export function close() {
  stopSound();
  Object.assign(listen, { open: false, playing: false, loading: false, ord: -1, fill: 0, problem: '' });
}

export function setSpeed(speed: number) {
  settings.speed = speed;
  if (audio) audio.playbackRate = speed;
  if (settings.voice === 'phone' && listen.playing && listen.place) void play(listen.place, Math.max(0, listen.ord));
}

export function setVoice(id: string) {
  settings.voice = id;
  if (listen.open && listen.place) void play(listen.place, Math.max(0, listen.ord));
}
