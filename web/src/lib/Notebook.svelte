<script lang="ts">
  import { t as tr } from './i18n/index.svelte';
  // Your highlights, notes and bookmarks as a book to read, print or save as a PDF.
  import { verseText, type Book } from './data';
  import type { Place } from './settings.svelte';
  import { allMarks } from './user/store';
  import { placeName } from './refs';

  let { books, go }: { books: Book[]; go: (p: Place) => void } = $props();
  type Row = Awaited<ReturnType<typeof allMarks>>[number];
  let rows: Row[] = $state([]);
  let texts: Map<string, string> = $state(new Map());
  let kind: 'all' | 'notes' | 'highlights' | 'bookmarks' = $state('all');
  let ready = $state(false);
  const key = (m: Row) => `${m.book}.${m.chapter}.${m.verse}`;
  const NAMES = ['Yellow', 'Green', 'Blue', 'Pink'];

  allMarks().then(async (all) => {
    const t = new Map<string, string>();
    await Promise.all(all.map(async (m) => t.set(key(m), await verseText(m.book, m.chapter, m.verse).catch(() => ''))));
    texts = t;
    rows = all.sort((a, b) => a.book - b.book || a.chapter - b.chapter || a.verse - b.verse);
    ready = true;
  });
  const shown = $derived(rows.filter((m) => (kind === 'notes' ? m.note : kind === 'highlights' ? m.highlight !== null : kind === 'bookmarks' ? m.bookmarked : true)));
  const groups = $derived.by(() => {
    const out: { book: Book; rows: Row[] }[] = [];
    for (const m of shown) {
      const book = books.find((b) => b.id === m.book);
      if (!book) continue;
      if (out.at(-1)?.book.id !== book.id) out.push({ book, rows: [] });
      out.at(-1)!.rows.push(m);
    }
    return out;
  });
</script>

<div class="pg">
  <h1>{tr('Your notes as a book')}</h1>
  <div class="chips" role="group" aria-label={tr('Show')}>
    {#each [['all', tr('Everything')], ['notes', tr('Notes')], ['highlights', tr('Highlights')], ['bookmarks', tr('Bookmarks')]] as [k, label]}
      <button aria-pressed={kind === k} onclick={() => (kind = k as typeof kind)}>{label}</button>
    {/each}
  </div>
  {#if ready && shown.length}
    <button class="go" onclick={() => print()}>{tr('Print or save as a PDF')}</button>
  {/if}
  {#if !ready}
    <p class="quiet">{tr('Gathering…')}</p>
  {:else if !shown.length}
    <p class="quiet">{tr('Nothing here yet. Highlights, notes and bookmarks you make while reading are gathered here.')}</p>
  {/if}
  {#each groups as g (g.book.id)}
    <h2>{g.book.name}</h2>
    {#each g.rows as m (key(m))}
      <blockquote>
        <strong>{placeName(m, books)}{m.bookmarked ? ' ★' : ''}{m.highlight !== null ? ` · ${NAMES[m.highlight] ?? ''}` : ''}</strong>
        <p class="text">{texts.get(key(m))}</p>
        {#if m.note}<p class="mine">{m.note}</p>{/if}
        <button class="link" onclick={() => go({ book: m.book, chapter: m.chapter, verse: m.verse })}>{tr('Open in the reader')}</button>
      </blockquote>
    {/each}
  {/each}
  <p class="credit">{tr('From the notes, highlights and bookmarks kept on this device.')}</p>
</div>

<style>
  blockquote { margin: 0 0 var(--space-3); padding: var(--space-2) var(--space-3); border-left: 2px solid var(--accent); }
  blockquote p { margin: var(--space-1) 0; }
  .mine { font-style: italic; color: var(--accent); white-space: pre-wrap; }
  .go { min-height: 48px; padding: 0 var(--space-5); border-radius: 999px; border: none; background: var(--accent); color: var(--base); font: inherit; font-weight: 600; cursor: pointer; margin: var(--space-2) 0; }
  @media print { .mine { color: #000; } blockquote { border-color: #000; } }
</style>
