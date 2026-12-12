<script lang="ts">
  // Learn Hebrew and Greek (lib/study/learn_screen.dart, lib/data/flashcards.dart):
  // the alphabets, then the words the Bible uses most, practised in boxes.
  import { untrack } from 'svelte';
  import { load, occurrences, type Book } from '../data';
  import type { Place } from '../settings.svelte';
  import { getValue, setValue } from '../user/store';
  import { saving } from '../user/status.svelte';
  import { placeName } from '../refs';
  import LetterCourse from './LetterCourse.svelte';

  let { books, go, opened = null, onopen }: { books: Book[]; go: (p: Place) => void; opened?: string | null; onopen: (k: string | null) => void } = $props();

  type Letter = [string, string, string, string, string, string, string, string];
  type Word = [string, string, string, string, number];
  type Lang = { letters: Letter[]; words: Word[] };
  let vocab: { greek: Lang; hebrew: Lang } | null = $state(null);
  const v = () => vocab as { greek: Lang; hebrew: Lang } | null;
  load<{ greek: Lang; hebrew: Lang }>('vocab.json').then((x) => (vocab = x));

  // The schedule, kept as the app keeps it: "strong,box,due;..." with days from 2000.
  const GAPS = [0, 1, 3, 7, 16, 35];
  const TOP = 5;
  const LEARNED_FROM = 4;
  const ROUND = 12;
  const NEW_PER_ROUND = 6;
  const today = Math.floor(Date.UTC(new Date().getFullYear(), new Date().getMonth(), new Date().getDate()) / 86400000) - 10957;
  let cards: Map<string, [number, number]> = $state(new Map());
  function parse(saved: string) {
    const m = new Map<string, [number, number]>();
    for (const piece of saved.split(';')) {
      const [k, b, d] = piece.split(',');
      const box = Number(b), due = Number(d);
      if (k && Number.isInteger(box) && Number.isInteger(due) && box >= 1 && box <= TOP) m.set(k, [box, due]);
    }
    return m;
  }
  const save = () => saving(setValue('vocabCards', [...cards].map(([k, [b, d]]) => `${k},${b},${d}`).join(';')));
  let loadedCards = $state(false);
  getValue<string>('vocabCards').then((s) => {
    cards = parse(s ?? '');
    loadedCards = true;
  });

  const due = (keys: string[]) => keys.filter((k) => (cards.get(k)?.[1] ?? Infinity) <= today).sort((a, b) => cards.get(a)![1] - cards.get(b)![1]);
  const fresh = (keys: string[], limit: number) => keys.filter((k) => !cards.has(k)).slice(0, limit);
  function progress(lang: Lang) {
    const keys = lang.words.map((w) => w[0]);
    if (!keys.some((k) => cards.has(k))) return `Start with the ${lang.words.length} words you will meet most`;
    const d = due(keys).length;
    const learned = keys.filter((k) => (cards.get(k)?.[0] ?? 0) >= LEARNED_FROM).length;
    return `${d === 0 ? 'Nothing to review today' : `${d} to review`} · ${learned} of ${lang.words.length} learned`;
  }

  const [kind, langName] = $derived((opened ?? '').split('-') as [string, 'greek' | 'hebrew']);
  const lang = $derived(v()?.[langName] ?? null);
  const hebrew = $derived(langName === 'hebrew');

  // A round of practice.
  let queue: Word[] = $state([]);
  let asked = new Set<string>();
  let position = $state(0);
  let shown = $state(false);
  let knew = $state(0);
  let missed = $state(0);
  let uses: { book: number; chapter: number; verse: number }[] | null = $state(null);
  function round(l: Lang): Word[] {
    const keys = l.words.map((w) => w[0]);
    const d = due(keys).slice(0, ROUND);
    const room = ROUND - d.length;
    const f = fresh(keys, Math.min(room, NEW_PER_ROUND));
    const by = new Map(l.words.map((w) => [w[0], w]));
    return [...d, ...f].map((k) => by.get(k)!);
  }
  function start() {
    if (!lang) return;
    queue = round(lang);
    asked = new Set();
    position = 0;
    shown = false;
    knew = 0;
    missed = 0;
    uses = null;
  }
  $effect(() => {
    if (kind === 'words' && lang && loadedCards) untrack(start);
  });
  function answer(right: boolean) {
    const w = queue[position];
    const box = right ? Math.min((cards.get(w[0])?.[0] ?? 0) + 1, TOP) : 1;
    cards = new Map(cards).set(w[0], [box, today + GAPS[box]]);
    void save();
    if (right) knew++;
    else {
      missed++;
      if (!asked.has(w[0])) {
        asked.add(w[0]);
        queue = [...queue, w];
      }
    }
    position++;
    shown = false;
    uses = null;
  }
  function next() {
    if (!lang) return '';
    const days = lang.words.map((w) => cards.get(w[0])).filter(Boolean).map((c) => c![1] - today);
    if (!days.length) return '';
    const soonest = Math.min(...days);
    return soonest <= 0 ? '' : soonest === 1 ? 'The next words are due tomorrow.' : `The next words are due in ${soonest} days.`;
  }
  async function showUses(w: Word) {
    uses = (await occurrences(w[0]).catch(() => [])).slice(0, 60);
  }
</script>

<div class="pg">
  {#if kind === 'course' && lang}
    <LetterCourse letters={lang.letters} {hebrew} back={() => onopen(null)} />
  {:else if kind === 'letters' && lang}
    <button class="back" onclick={() => onopen(null)}>‹ Learn Hebrew and Greek</button>
    <h1>{hebrew ? 'The Hebrew alphabet' : 'The Greek alphabet'}</h1>
    <p class="intro">
      {hebrew
        ? 'Hebrew is read from right to left. The letters are all consonants; the vowels are small marks under and over them. Five letters have a different form at the end of a word. The sounds here are a guide; Hebrew has been said in different ways over time.'
        : 'The sounds here are a guide. Greek was said differently in different places and times, and these are the ones most used for reading the New Testament.'}
    </p>
    <div class="letters">
      {#each lang.letters as [mark, alt, name, sound, , word, translit, gloss], i}
        <article style="--i: {i}">
          <p class="mark" lang={hebrew ? 'he' : 'el'}>{mark}{#if alt && !hebrew} {alt}{/if}</p>
          <p><strong>{name}</strong></p>
          <p class="quiet">{sound}</p>
          {#if alt && hebrew}<p class="quiet">The form <span lang="he" class="he">{alt}</span> is used at the end of a word.</p>{/if}
          <p class="ex"><span lang={hebrew ? 'he' : 'el'} class:he={hebrew}>{word}</span> <i>{translit}</i> · {gloss}</p>
        </article>
      {/each}
    </div>
  {:else if kind === 'words' && lang}
    <button class="back" onclick={() => onopen(null)}>‹ Learn Hebrew and Greek</button>
    <h1>{hebrew ? 'Hebrew words' : 'Greek words'}</h1>
    {#if position >= queue.length}
      {@const total = knew + missed}
      <h2>{total === 0 ? 'Nothing is due today' : 'Round finished'}</h2>
      <p class="intro">
        {total === 0 ? `Every word you have met is resting until its day comes. ${next()}` : `You knew ${knew} of ${total} answers${missed === 0 ? '.' : `, and ${missed} will come back soon.`} ${next()}`}
      </p>
      <div class="chips">
        {#if round(lang).length}<button class="on" onclick={start}>{total === 0 ? 'Learn new words' : 'Practice more'}</button>{/if}
        <button onclick={() => onopen(null)}>Done</button>
      </div>
    {:else}
      {@const w = queue[position]}
      <p class="quiet">Word {position + 1} of {queue.length}{#if !cards.has(w[0])} · <b class="new">New</b>{/if}</p>
      {#key position}
        <div class="card">
          <p class="big" class:he={hebrew} lang={hebrew ? 'he' : 'el'}>{w[1]}</p>
          <p class="quiet">{w[2]}</p>
          {#if shown}
            <p class="gloss">{w[3]}</p>
            <p class="quiet">Used {w[4]} times in the Bible text</p>
            {#if uses}
              <div class="chips">{#each uses as u}<button onclick={() => go(u)}>{placeName(u, books)}</button>{/each}</div>
            {:else}
              <button class="link" onclick={() => showUses(w)}>See where it is used</button>
            {/if}
          {/if}
        </div>
      {/key}
      {#if !shown}
        <div class="chips"><button class="on wide" onclick={() => (shown = true)}>Show the meaning</button></div>
      {:else}
        <div class="chips two">
          <button onclick={() => answer(false)}>Missed it</button>
          <button class="on" onclick={() => answer(true)}>Knew it</button>
        </div>
      {/if}
    {/if}
  {:else}
    <h1>Learn Hebrew and Greek</h1>
    <p class="intro">Learn the letters first, then practice the words the Bible uses most. Each word comes back after a longer wait when you know it, and sooner when you miss it.</p>
    {#if v()}
      <h2>Greek</h2>
      <p class="quiet">The language of the New Testament</p>
      <button class="row" onclick={() => onopen('course-greek')}><strong>Learn the Greek letters</strong><span>One at a time: hear it, trace it with your finger, then name it</span></button>
      <button class="row" onclick={() => onopen('letters-greek')}><strong>The Greek alphabet</strong><span>24 letters, each with a word to meet it in</span></button>
      <button class="row" onclick={() => onopen('words-greek')}><strong>Greek words to practice</strong><span>{progress(v()!.greek)}</span></button>
      <h2>Hebrew</h2>
      <p class="quiet">The language of most of the Old Testament, read from right to left</p>
      <button class="row" onclick={() => onopen('course-hebrew')}><strong>Learn the Hebrew letters</strong><span>One at a time: hear it, trace it with your finger, then name it</span></button>
      <button class="row" onclick={() => onopen('letters-hebrew')}><strong>The Hebrew alphabet</strong><span>22 letters, each with a word to meet it in</span></button>
      <button class="row" onclick={() => onopen('words-hebrew')}><strong>Hebrew words to practice</strong><span>{progress(v()!.hebrew)}</span></button>
    {/if}
  {/if}
</div>

<style>
  .letters { display: grid; grid-template-columns: repeat(auto-fill, minmax(150px, 1fr)); gap: var(--space-3); }
  article { padding: var(--space-3); border: 1px solid var(--line); border-radius: var(--radius); background: var(--surface); animation: pg-rise var(--dur-calm) var(--ease-out) both; animation-delay: calc(var(--i) * 25ms); }
  article p { margin: 0 0 var(--space-1); }
  .mark { font-size: 2.6rem; line-height: 1.2; color: var(--accent); font-family: 'Noto Serif Hebrew', var(--reading-font); }
  .he { font-family: 'Noto Serif Hebrew', serif; }
  .ex { font-size: 0.9rem; }
  .card { margin: var(--space-4) 0; padding: var(--space-6) var(--space-4); text-align: center; border: 1px solid var(--line); border-radius: 24px; background: var(--surface); animation: pg-rise var(--dur-calm) var(--ease-out) both; }
  .big { font-size: clamp(2.6rem, 12vw, 4rem); margin: 0; font-family: 'Noto Serif Hebrew', var(--reading-font); }
  .gloss { font-family: var(--reading-font); font-size: 1.5rem; color: var(--accent); margin: var(--space-3) 0 var(--space-1); }
  .new { color: var(--accent); }
  .chips .wide { flex: 1; min-height: 52px; }
  .two button { flex: 1; min-height: 52px; }
</style>
