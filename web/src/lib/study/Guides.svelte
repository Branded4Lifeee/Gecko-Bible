<script lang="ts">
  import { t as tr } from '../i18n/index.svelte';
  // Book guides (lib/study/book_guides_screen.dart, book_guide_screen.dart).
  import { load, verseText, type Book } from '../data';
  import type { Place } from '../settings.svelte';
  import { intro as tyndaleIntro, introFacts, TYNDALE_CREDIT, type BookIntro } from '../tyndale';
  import TyndaleText from '../TyndaleText.svelte';

  let { books, go, opened = null, onopen }: { books: Book[]; go: (p: Place) => void; opened?: string | null; onopen: (k: string | null) => void } = $props();
  type Guide = [string, string, string, [string, number, number | null, string][], [number, number | null, number | null][]];
  let guides: Record<string, Guide> = $state({});
  load<Record<string, Guide>>('guides.json').then((g) => (guides = g));
  let query = $state('');
  const book = $derived(books.find((b) => b.code === opened) ?? null);
  const guide = $derived(book ? (guides[book.code] ?? null) : null);
  let texts: string[] = $state([]);
  let full: BookIntro | null = $state(null);
  let showFull = $state(false);
  $effect(() => {
    const b = book;
    const g = guide;
    texts = [];
    full = null;
    showFull = false;
    if (!b) return;
    tyndaleIntro(b.id).then((i) => (full = i), () => {});
    if (g) Promise.all(g[4].map(([c, v]) => verseText(b.id, c, v ?? 1).catch(() => ''))).then((t) => (texts = t));
  });
  const shown = $derived.by(() => {
    const q = query.trim().toLowerCase();
    return books.filter((b) => !q || b.name.toLowerCase().includes(q) || b.section.toLowerCase().includes(q) || b.intro.toLowerCase().includes(q));
  });
  const sections = $derived([...new Set(shown.map((b) => b.section))]);
  function ref(b: Book, [c, v, end]: [number, number | null, number | null]) {
    const e = end ? `–${end}` : '';
    if (b.chapters === 1) return `${e ? 'Verses' : 'Verse'} ${v ?? 1}${e}`;
    return `${c}:${v ?? 1}${e}`;
  }
</script>

<div class="pg">
  {#if book}
    <button class="back" onclick={() => onopen(null)}>‹ {tr('Book guides')}</button>
    <h1>{book.name}</h1>
    {#if book.date}<p class="quiet">{tr('Written: {date}', { date: book.date })}</p>{/if}
    {#if guide}
      <h2>{tr('Who wrote it, and when')}</h2>
      <p class="text">{guide[0]}</p>
      <h2>{tr('What it is')}</h2>
      <p class="text">{guide[1]}</p>
      {#if guide[3].length}
        <h2>{tr('Outline')}</h2>
        {#each guide[3] as [label, c, v, show], i}
          <button class="row" style="--i: {i}" onclick={() => go({ book: book.id, chapter: c, verse: v ?? undefined })}><strong>{label}</strong><span>{show}</span></button>
        {/each}
      {/if}
      {#if guide[4].length}
        <h2>{tr('Verses to know')}</h2>
        {#each guide[4] as v, i}
          <button class="row" style="--i: {i}" onclick={() => go({ book: book.id, chapter: v[0], verse: v[1] ?? 1 })}><strong>{ref(book, v)}</strong><span>{texts[i] ?? ''}</span></button>
        {/each}
      {/if}
      <h2>{tr('What to look for')}</h2>
      <p class="text">{guide[2]}</p>
    {:else}
      <p class="quiet">{tr('There is no guide for this book yet.')}</p>
      {#if book.intro}<p class="text">{book.intro}</p>{/if}
    {/if}
    {#if full}
      <div class="chips"><button aria-expanded={showFull} onclick={() => (showFull = !showFull)}>{showFull ? tr('Hide the study Bible introduction') : tr('Read the study Bible introduction')}</button></div>
      {#if showFull}
        <dl>{#each introFacts(full) as [k, v]}<dt>{k}</dt><dd>{v}</dd>{/each}</dl>
        <TyndaleText body={full.body} {go} level={3} />
        <p class="credit">{TYNDALE_CREDIT}</p>
      {/if}
    {/if}
    <div class="chips"><button onclick={() => go({ book: book.id, chapter: 1 })}>{tr('Read {book}', { book: book.name })}</button></div>
  {:else}
    <h1>{tr('Book guides')}</h1>
    <input class="search" type="search" placeholder={tr('Search the books')} aria-label={tr('Search the books')} bind:value={query} />
    {#if !shown.length}<p class="quiet">{tr('No book matches that.')}</p>{/if}
    {#each sections as section}
      <h2>{section}</h2>
      {#each shown.filter((b) => b.section === section) as b, i (b.id)}
        <button class="row" style="--i: {i}" onclick={() => onopen(b.code)}><strong>{b.name}</strong><span>{b.intro || b.date}</span></button>
      {/each}
    {/each}
  {/if}
</div>

<style>
  dl { display: grid; grid-template-columns: auto 1fr; gap: var(--space-1) var(--space-3); }
  dt { font-weight: 600; }
  dd { margin: 0; }
  .row span { display: -webkit-box; -webkit-line-clamp: 2; line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden; }
</style>
