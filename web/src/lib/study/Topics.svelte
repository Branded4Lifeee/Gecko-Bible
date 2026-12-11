<script lang="ts">
  // Topics (lib/study/topics_screen.dart): Nave's Topical Bible.
  import { load, type Book } from '../data';
  import type { Place } from '../settings.svelte';

  let { books, go, opened = null, onopen }: { books: Book[]; go: (p: Place) => void; opened?: string | null; onopen: (k: string | null) => void } = $props();
  let all: [number, string][] = $state([]);
  load<[number, string][]>('topics/index.json').then((t) => (all = t));
  let query = $state('');
  let limit = $state(80);

  const found = $derived.by(() => {
    const q = query.trim().toLowerCase();
    if (!q) return all;
    const first: [number, string][] = [], word: [number, string][] = [], inside: [number, string][] = [];
    for (const t of all) {
      const term = t[1].toLowerCase();
      if (term.startsWith(q)) first.push(t);
      else if (term.includes(` ${q}`) || term.includes(`-${q}`)) word.push(t);
      else if (term.includes(q)) inside.push(t);
    }
    return [...first, ...word, ...inside];
  });

  const topic = $derived(opened ? (all.find(([id]) => String(id) === opened) ?? null) : null);
  type Part = [number, string, string, string];
  let parts: Part[] | null = $state(null);
  $effect(() => {
    const t = topic;
    parts = null;
    if (t) load<Record<string, Part[]>>(`topics/${Math.floor(t[0] / 100)}.json`).then((s) => (parts = s[String(t[0])] ?? []));
  });

  type Passage = { book: number; chapter: number; verse: number; endChapter: number; endVerse: number };
  function passages(refs: string): Passage[] {
    return refs
      .split(' ')
      .filter(Boolean)
      .map((text) => {
        const ends = text.split('-');
        const [book, chapter, verse] = ends[0].split('.').map(Number);
        const [endChapter, endVerse] = ends.length > 1 ? ends[1].split('.').map(Number) : [chapter, verse];
        return { book, chapter, verse, endChapter, endVerse };
      });
  }
  function label(p: Passage) {
    const name = books.find((b) => b.id === p.book)?.name ?? '';
    if (p.verse === 0) return p.endChapter === p.chapter ? `${name} ${p.chapter}` : `${name} ${p.chapter}-${p.endChapter}`;
    if (p.endChapter !== p.chapter) return p.endVerse === 0 ? `${name} ${p.chapter}:${p.verse}-${p.endChapter}` : `${name} ${p.chapter}:${p.verse}-${p.endChapter}:${p.endVerse}`;
    return p.endVerse === p.verse || p.endVerse === 0 ? `${name} ${p.chapter}:${p.verse}` : `${name} ${p.chapter}:${p.verse}-${p.endVerse}`;
  }
  const named = (term: string) => all.find(([, t]) => t.toLowerCase() === term.trim().toLowerCase());
</script>

<div class="pg">
  {#if topic}
    <button class="back" onclick={() => onopen(null)}>‹ Topics</button>
    <h1>{topic[1]}</h1>
    {#if parts && !parts.length}<p class="quiet">Nothing is listed under this subject.</p>{/if}
    {#each parts ?? [] as [depth, text, see, refs], i}
      {@const heading = text === 'See' && see ? 'See' : text}
      <div class="part" class:sub={depth > 0} style="--i: {Math.min(i, 12)}">
        {#if heading}<p class="head">{heading}</p>{/if}
        {#if see}
          <div class="chips">
            {#each see.split('; ') as name}
              {@const t = named(name)}
              {#if t}<button onclick={() => onopen(String(t[0]))}>↳ {name}</button>{:else}<span>{name}</span>{/if}
            {/each}
          </div>
        {/if}
        {#if refs}
          <div class="refs">
            {#each passages(refs) as p}
              <button onclick={() => go({ book: p.book, chapter: Math.max(1, p.chapter), verse: p.verse || undefined })}>{label(p)}</button>
            {/each}
          </div>
        {/if}
      </div>
    {/each}
    <p class="credit">Tap a passage to read it. Nave’s Topical Bible, 1896, is in the public domain.</p>
  {:else}
    <h1>Topics</h1>
    <input class="search" type="search" placeholder="Search a subject" aria-label="Search a subject" bind:value={query} oninput={() => (limit = 80)} />
    {#if query.trim() && !found.length}<p class="quiet">No subject matches “{query.trim()}”.</p>{/if}
    {#each found.slice(0, limit) as [id, term] (id)}
      <button class="row" onclick={() => onopen(String(id))}><strong>{term}</strong></button>
    {/each}
    {#if found.length > limit}<div class="chips"><button onclick={() => (limit += 200)}>Show more</button></div>{/if}
  {/if}
</div>

<style>
  .part { padding-top: var(--space-4); animation: pg-rise var(--dur-calm) var(--ease-out) both; animation-delay: calc(var(--i) * 25ms); }
  .part.sub { padding: var(--space-2) 0 0 var(--space-4); }
  .head { margin: 0; font-weight: 600; }
  .sub .head { font-weight: 400; }
  .refs { display: flex; flex-wrap: wrap; gap: var(--space-1); margin-top: var(--space-1); }
  .refs button { min-height: 36px; padding: 0 var(--space-3); border-radius: 999px; border: 1px solid var(--line); background: var(--surface); color: var(--accent); font: inherit; font-size: 0.88rem; cursor: pointer; }
</style>
