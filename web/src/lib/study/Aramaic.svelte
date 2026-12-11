<script lang="ts">
  // Aramaic (lib/study/aramaic_screen.dart) and the Syriac New Testament
  // (lib/study/peshitta_screen.dart).
  import { load, type Book } from '../data';
  import type { Place } from '../settings.svelte';
  import { resolveRef } from '../refs';
  import { say, canSpeak, voiceFor } from '../speech';

  let { books, go, opened = null, onopen }: { books: Book[]; go: (p: Place) => void; opened?: string | null; onopen: (k: string | null) => void } = $props();
  type Word = { aramaic: string; gospel: string; guide: string; meaning: string; reference: string; note?: string };
  type Data = { words: Word[]; passages: { book: string; reference: string; about: string }[]; links: { title: string; about: string; url: string }[] };
  let data: Data | null = $state(null);
  const d = () => data as Data | null;
  load<{ aramaic: Data }>('lists.json').then((l) => (data = l.aramaic));
  const hebrewVoice = $derived(canSpeak && !!voiceFor('he'));

  const PESHITTA_CREDIT =
    'Syriac text: the Peshitta New Testament as printed by the British and Foreign Bible Society in 1905, public domain, from the CrossWire Bible Society (courtesy John Richards). English: James Murdock, The New Testament, a literal translation from the Syriac Peshito version (1852), public domain. Syriac letters: Noto Sans Syriac, SIL Open Font License.';
  const syriac = $derived(opened?.startsWith('peshitta') ?? false);
  const [, bookCode, chapterText] = $derived((opened ?? '').split('-'));
  const pBook = $derived(books.find((b) => b.code === bookCode) ?? null);
  const pChapter = $derived(Number(chapterText) || 1);
  type PBook = Record<string, [number, string, string][]>;
  let pText: PBook | null = $state(null);
  $effect(() => {
    const b = pBook;
    pText = null;
    if (b) load<PBook>(`peshitta/${b.id}.json`).then((t) => (pText = t), () => (pText = {}));
  });
  const ntBooks = $derived(books.filter((b) => b.section === 'New Testament'));
</script>

<div class="pg">
  {#if syriac && pBook}
    <button class="back" onclick={() => onopen('peshitta')}>‹ Syriac New Testament</button>
    <h1>{pBook.name} {pChapter}</h1>
    {#if pText}
      {@const chapters = Object.keys(pText).length}
      <div class="chips" aria-label="Chapter">
        {#each Array.from({ length: chapters }, (_, i) => i + 1) as n}
          <button aria-pressed={n === pChapter} onclick={() => onopen(`peshitta-${pBook.code}-${n}`)}>{n}</button>
        {/each}
      </div>
      {#each pText[String(pChapter)] ?? [] as [v, sy, en]}
        <div class="sv">
          <p class="syriac" lang="syc" dir="rtl"><sup>{v}</sup> {sy}</p>
          <p class="text">{en}</p>
        </div>
      {/each}
      <div class="chips">
        {#if pChapter > 1}<button onclick={() => onopen(`peshitta-${pBook.code}-${pChapter - 1}`)}>‹ Previous</button>{/if}
        <button class="on" onclick={() => go({ book: pBook.id, chapter: pChapter })}>Read this chapter</button>
        {#if pChapter < chapters}<button onclick={() => onopen(`peshitta-${pBook.code}-${pChapter + 1}`)}>Next ›</button>{/if}
      </div>
    {:else}
      <p class="quiet">Opening…</p>
    {/if}
    <p class="credit">{PESHITTA_CREDIT}</p>
  {:else if syriac}
    <button class="back" onclick={() => onopen(null)}>‹ Aramaic</button>
    <h1>Syriac New Testament</h1>
    <p class="intro">The Peshitta is the Bible of the Syriac churches, in the Aramaic of Syria. It was made from the Greek, probably in the early fifth century, and the Syriac churches still read it. This is the New Testament as it was printed in 1905, with James Murdock's English of the Syriac beside it, so where it differs from the Greek-based Bibles, the English follows the Syriac.</p>
    <p class="quiet">Syriac is written from right to left, and this text has no vowel marks. The oldest Peshitta did not have 2 Peter, 2 and 3 John, Jude or Revelation; printed editions add them from later Syriac versions.</p>
    {#each ntBooks as b, i (b.id)}
      <button class="row" style="--i: {i}" onclick={() => onopen(`peshitta-${b.code}-1`)}><strong>{b.name}</strong><span>{b.chapters} chapters</span></button>
    {/each}
    <p class="credit">{PESHITTA_CREDIT}</p>
  {:else}
    <h1>Aramaic</h1>
    <p class="intro">Jesus most likely spoke Aramaic, in the Galilean way of speaking. He knew Hebrew from the Scriptures, and some Greek. Nothing was recorded of his voice, so no one can say exactly how he sounded. What is left is the handful of Aramaic words the New Testament keeps, the Aramaic parts of the Old Testament, and a relative of his language that is still spoken in a few villages of Syria.</p>
    <h2>His words</h2>
    <p class="quiet">The Gospels wrote these in Greek letters, which is the nearest thing we have to hearing them. The sound guides are approximate. {hebrewVoice ? "The speaker says each in your device's Hebrew voice, which is close for many of them but not exact, and the other button says the sound guide in English." : 'The button says the sound guide in English.'}</p>
    {#each d()?.words ?? [] as w, i}
      {@const p = resolveRef(w.reference, books)}
      <article style="--i: {i}">
        <div class="top">
          <p class="aram" lang="arc" dir="rtl">{w.aramaic}</p>
          {#if canSpeak}<button class="say" aria-label="Hear the sound guide" onclick={() => say(w.guide, 'en', 0.85)}>🗣</button>{/if}
          {#if hebrewVoice}<button class="say" aria-label="Hear it in your device's Hebrew voice" onclick={() => say(w.aramaic, 'he', 0.85)}>🔊</button>{/if}
        </div>
        <p class="guide">{w.guide}</p>
        <p class="meaning">{w.meaning}</p>
        <p class="quiet small">In Greek: {w.gospel}</p>
        {#if w.note}<p class="quiet small">{w.note}</p>{/if}
        {#if p}<button class="link" onclick={() => go(p)}>Read {w.reference}</button>{/if}
      </article>
    {/each}
    <h2>Aramaic in the Old Testament</h2>
    {#each d()?.passages ?? [] as a}
      {@const p = resolveRef(a.reference, books)}
      <button class="row" onclick={() => p && go(p)}><strong>{a.reference}</strong><span>{a.about}</span></button>
    {/each}
    <h2>The Syriac New Testament</h2>
    <button class="row" onclick={() => onopen('peshitta')}><strong>Read the Peshitta</strong><span>The New Testament in the Aramaic of Syria, with James Murdock's English beside it</span></button>
    <h2>Hear and read more</h2>
    {#each d()?.links ?? [] as l}
      <a class="row" href={l.url} target="_blank" rel="noopener noreferrer"><strong>{l.title} ↗</strong><span>{l.about}</span></a>
    {/each}
    <p class="credit">Western Neo-Aramaic, spoken in Maaloula, is thought to be the closest living language to his, because it comes from the same western branch. The Aramaic of the early church in Syria, called Syriac, is of the eastern branch and sounded different. Scholars read the few words the Gospels keep as showing that Galilean speech rounded some vowels and softened some throat sounds.</p>
  {/if}
</div>

<style>
  article { margin-top: var(--space-3); padding: var(--space-3) var(--space-4); border: 1px solid var(--line); border-radius: var(--radius); background: var(--surface); animation: pg-rise var(--dur-calm) var(--ease-out) both; animation-delay: calc(var(--i) * 30ms); }
  article p { margin: 0 0 var(--space-1); }
  .top { display: flex; align-items: center; gap: var(--space-2); }
  .aram { flex: 1; font-family: 'Noto Serif Hebrew', serif; font-size: 1.7rem; line-height: 1.5; margin: 0; }
  .say { width: 44px; height: 44px; border-radius: 50%; border: 1px solid var(--line); background: none; font-size: 1.1rem; cursor: pointer; }
  .guide { font-weight: 600; font-size: 1.1rem; }
  .meaning { font-family: var(--reading-font); font-size: 1.1rem; }
  .small { font-size: 0.88rem; }
  a.row { text-decoration: none; }
  .sv { padding: var(--space-2) 0; border-bottom: 1px solid color-mix(in srgb, var(--line) 60%, transparent); }
  .syriac { font-family: 'Noto Sans Syriac', serif; font-size: 1.4rem; line-height: 1.8; margin: 0 0 var(--space-1); }
  .syriac sup { color: var(--accent); font-family: var(--ui-font); font-size: 0.7rem; }
  .sv .text { margin: 0; }
</style>
