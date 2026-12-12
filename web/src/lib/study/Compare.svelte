<script lang="ts">
  import { t as tr } from '../i18n/index.svelte';
  // Side by side and Told again (lib/compare/): one story in two books at
  // once, stacked on a phone and side by side when wide.
  import { load, chapter as loadChapter, type Book, type Verse } from '../data';
  import type { Place } from '../settings.svelte';
  import { resolveRef, spoken, placeName } from '../refs';

  let { books, go, mode, opened = null, onopen }: { books: Book[]; go: (p: Place) => void; mode: 'compare' | 'retold'; opened?: string | null; onopen: (k: string | null) => void } = $props();

  type Retold = { group: string; title: string; under: string; first: string; others: [string, string][] };
  type Lists = { parallels: [string, string[]][]; retold: Retold[]; retoldGroups: string[] };
  let lists: Lists | null = $state(null);
  const all = (): Lists | null => lists;
  load<Lists>('lists.json').then((l) => (lists = l));

  // Which heading a story sits under, from the books it is told in.
  function groupOf(refs: string[]) {
    const ids = refs.map((r) => resolveRef(r, books)?.book ?? 0);
    if (ids.every((b) => b >= 55 && b <= 58)) return 'In the Gospels';
    if (ids.every((b) => b <= 39)) return 'In the Old Testament';
    return 'Across collections';
  }
  const parallelGroups = $derived.by(() => {
    const groups = new Map<string, [number, string, string[]][]>();
    all()?.parallels.forEach(([title, refs], i) => {
      const g = groupOf(refs);
      groups.set(g, [...(groups.get(g) ?? []), [i, title, refs]]);
    });
    return [...groups];
  });

  // The story open: its tellings as [label, reference].
  const story = $derived.by((): { title: string; under: string; tellings: [string, string][] } | null => {
    const l = all();
    if (!l || !opened) return null;
    const n = Number(opened.slice(1));
    if (opened[0] === 'p' && l.parallels[n]) {
      const [title, refs] = l.parallels[n];
      return { title, under: '', tellings: refs.map((r) => [spoken(r, books), r]) };
    }
    if (opened[0] === 'r' && l.retold[n]) {
      const r = l.retold[n];
      return { title: r.title, under: r.under, tellings: [[spoken(r.first, books), r.first], ...r.others] };
    }
    return null;
  });
  let second = $state(1);
  $effect(() => {
    void opened;
    second = 1;
  });

  type Pane = { place: Place; verses: Verse[] };
  let panes: [Pane | null, Pane | null] = $state([null, null]);
  $effect(() => {
    const s = story;
    if (!s) return;
    const refs = [s.tellings[0][1], s.tellings[second]?.[1]];
    panes = [null, null];
    refs.forEach((ref, i) => {
      const p = ref ? resolveRef(ref, books) : null;
      if (p) loadChapter(p.book, p.chapter).then((verses) => (panes[i] = { place: p, verses }), () => {});
    });
  });

  function scrollToStart(node: HTMLElement, verse: number | undefined) {
    // Only the pane scrolls, not the page.
    if (verse)
      requestAnimationFrame(() => {
        const el = node.querySelector<HTMLElement>(`[data-v="${verse}"]`);
        if (el) node.scrollTop = el.offsetTop - 8;
      });
  }
</script>

{#snippet pane(p: Pane | null)}
  <div class="pane">
    {#if p}
      <button class="name" onclick={() => go(p.place)}>{placeName({ ...p.place, verse: undefined }, books)} ›</button>
      <div class="verses" tabindex="0" role="region" aria-label={placeName({ ...p.place, verse: undefined }, books)} use:scrollToStart={p.place.verse}>
        {#each p.verses as v}
          {#if v.heading}<p class="vh">{v.heading}</p>{/if}
          <p data-v={parseInt(v.label)} class:start={parseInt(v.label) === p.place.verse}><sup>{v.label}</sup> {v.english}</p>
        {/each}
      </div>
    {:else}
      <p class="quiet">{tr('Opening…')}</p>
    {/if}
  </div>
{/snippet}

<div class="pg" class:wide={!!story}>
  {#if story}
    <button class="back" onclick={() => onopen(null)}>‹ {mode === 'compare' ? tr('Side by side') : tr('Told again')}</button>
    <h1>{story.title}</h1>
    {#if story.under}<p class="intro">{story.under}</p>{/if}
    {#if story.tellings.length > 2}
      <div class="chips" role="group" aria-label={tr('Second account')}>
        {#each story.tellings.slice(1) as [label], i}
          <button aria-pressed={second === i + 1} onclick={() => (second = i + 1)}>{label}</button>
        {/each}
      </div>
    {/if}
    <div class="panes">
      {@render pane(panes[0])}
      {@render pane(panes[1])}
    </div>
  {:else if mode === 'compare'}
    <h1>{tr('Side by side')}</h1>
    <p class="intro">{tr('One story, more than one telling. Touch an account to put it beside the first.')}</p>
    {#each parallelGroups as [group, stories]}
      <h2>{group}</h2>
      {#each stories as [i, title, refs]}
        <button class="row" style="--i: {i}" onclick={() => onopen(`p${i}`)}><strong>{title}</strong><span>{refs.map((r) => spoken(r, books)).join(' · ')}</span></button>
      {/each}
    {/each}
  {:else}
    <h1>{tr('Told again')}</h1>
    <p class="intro">{tr('Stories told more than once: in the Bible, in books left out of it, and by Josephus.')}</p>
    {#each all()?.retoldGroups ?? [] as group}
      <h2>{group}</h2>
      {#each all()?.retold ?? [] as r, i}
        {#if r.group === group}
          <button class="row" style="--i: {i}" onclick={() => onopen(`r${i}`)}><strong>{r.title}</strong><span>{r.under}</span></button>
        {/if}
      {/each}
    {/each}
  {/if}
</div>

<style>
  .wide { max-width: 1200px; }
  .panes { display: grid; gap: var(--space-3); }
  @media (min-width: 720px) { .panes { grid-template-columns: 1fr 1fr; } }
  .pane { border: 1px solid var(--line); border-radius: var(--radius); background: var(--surface); padding: var(--space-3) var(--space-4); }
  .name { min-height: 44px; padding: 0; border: none; background: none; color: var(--accent); font: inherit; font-weight: 600; cursor: pointer; }
  .verses { position: relative; max-height: min(46vh, 640px); overflow-y: auto; font-family: var(--reading-font); font-size: 1.05rem; line-height: 1.6; scroll-padding-top: 8px; }
  @media (min-width: 720px) { .verses { max-height: 66vh; } }
  .verses p { margin: 0 0 var(--space-2); }
  .verses .start { border-left: 2px solid var(--accent); padding-left: var(--space-2); }
  .verses .vh { font-family: var(--ui-font); font-size: 0.9rem; color: var(--muted); margin: var(--space-3) 0 var(--space-1); }
  sup { color: var(--accent); font-size: 0.7em; }
</style>
