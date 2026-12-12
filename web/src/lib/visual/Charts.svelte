<script lang="ts">
  import { t as tr } from '../i18n/index.svelte';
  // Charts and family trees, as lib/study/charts_screen.dart: family trees
  // that branch as the Bible lists them, and tables of kings, judges, tribes,
  // feasts, journeys, letters, measures and the Gospels side by side.
  import { at } from '../base';
  import type { Book } from '../data';
  import type { Place } from '../settings.svelte';

  let { books, go, opened = null, onopen }: { books: Book[]; go: (p: Place) => void; opened?: string | null; onopen: (id: string | null) => void } = $props();

  type Ref = [string, string, number, number];
  type Cell = string | Ref;
  interface Tree {
    id: string;
    title: string;
    under: string;
    intro: string;
    rows: { d?: number; n?: string; t?: string; r?: [string, number, number]; h?: string }[];
  }
  interface Table {
    id: string;
    title: string;
    under: string;
    intro: string;
    columns: string[];
    chips: boolean;
    groups: { title: string; rows: Cell[][] }[];
  }

  type All = { trees: Tree[]; tables: Table[] };
  let charts: All | null = $state(null);
  const all = (): All | null => charts;
  let failed = $state(false);
  fetch(at('data/charts.json'))
    .then((r) => (r.ok ? r.json() : Promise.reject(r.status)))
    .then((c) => (charts = c), () => (failed = true));

  const tree = $derived(all()?.trees.find((t) => t.id === opened) ?? null);
  const table = $derived(all()?.tables.find((t) => t.id === opened) ?? null);

  function placeOf(code: string, chapter: number, verse: number): Place | null {
    const b = books.find((x) => x.code === code);
    return b ? { book: b.id, chapter, verse } : null;
  }
  function refText(code: string, chapter: number, verse: number) {
    const b = books.find((x) => x.code === code);
    return b ? (b.chapters === 1 ? `${b.name} ${verse}` : `${b.name} ${chapter}:${verse}`) : code;
  }
  const text = (c: Cell) => (typeof c === 'string' ? c : c[0]);
  const isRef = (c: Cell): c is Ref => Array.isArray(c);
</script>

<div class="charts">
  {#if failed}
    <p class="quiet">{tr('The charts could not be loaded. Check the connection and try again.')}</p>
  {:else if tree}
    <button class="back" onclick={() => onopen(null)}>‹ {tr('Charts and family trees')}</button>
    <h1>{tree.title}</h1>
    <p class="intro">{tree.intro}</p>
    <div class="tree">
      {#each tree.rows as row, i (i)}
        {#if row.h}
          <h2>{row.h}</h2>
        {:else}
          {@const p = row.r ? placeOf(row.r[0], row.r[1], row.r[2]) : null}
          <div class="person" style="--d: {row.d ?? 0}; --i: {i}">
            <button disabled={!p} onclick={() => p && go(p)}>
              <strong>{row.n}</strong>
              {#if row.t}<span>{row.t}</span>{/if}
              {#if row.r}<small>{refText(row.r[0], row.r[1], row.r[2])}</small>{/if}
            </button>
          </div>
        {/if}
      {/each}
    </div>
  {:else if table}
    <button class="back" onclick={() => onopen(null)}>‹ {tr('Charts and family trees')}</button>
    <h1>{table.title}</h1>
    <p class="intro">{table.intro}</p>
    {#each table.groups as g, gi (gi)}
      {#if g.title}<h2>{g.title}</h2>{/if}
      <div class="table">
        {#each g.rows as cells, ri (ri)}
          <div class="row">
            <strong>{text(cells[0])}</strong>
            {#each cells.slice(1) as cell, ci (ci)}
              {@const col = table.columns[ci + 1]}
              {@const last = ci === cells.length - 2}
              {#if text(cell)}
                {#if table.chips || (last && isRef(cell))}
                  {@const p = isRef(cell) ? placeOf(cell[1], cell[2], cell[3]) : null}
                  <button class="ref" disabled={!p} onclick={() => p && go(p)}>{table.chips ? `${col} ${text(cell)}` : text(cell)}</button>
                {:else}
                  <p><span class="col">{col}:</span> {text(cell)}</p>
                  {#if isRef(cell)}
                    {@const p = placeOf(cell[1], cell[2], cell[3])}
                    <button class="ref" disabled={!p} onclick={() => p && go(p)}>{text(cell)}</button>
                  {/if}
                {/if}
              {/if}
            {/each}
          </div>
        {/each}
      </div>
    {/each}
  {:else}
    <h1>{tr('Charts and family trees')}</h1>
    {#if charts}
      <h2>{tr('Family trees')}</h2>
      {#each charts.trees as t (t.id)}
        <button class="item" onclick={() => onopen(t.id)}><strong>{t.title}</strong><span>{t.under}</span></button>
      {/each}
      <h2>{tr('Charts')}</h2>
      {#each charts.tables as t (t.id)}
        <button class="item" onclick={() => onopen(t.id)}><strong>{t.title}</strong><span>{t.under}</span></button>
      {/each}
    {:else}
      <p class="quiet">…</p>
    {/if}
  {/if}
</div>

<style>
  .charts {
    max-width: 760px;
    margin: 0 auto;
    padding: var(--space-4) var(--space-5) 140px;
  }
  h1 {
    font-family: var(--heading-font), serif;
    font-size: clamp(2rem, 8vw, 3rem);
    margin: var(--space-3) 0;
    line-height: 1.1;
  }
  h2 {
    font-family: var(--heading-font), serif;
    font-size: 1.3rem;
    margin: var(--space-6) 0 var(--space-2);
    color: var(--accent);
  }
  .intro {
    font-family: Spectral, serif;
    font-size: 1.08rem;
    line-height: 1.55;
  }
  .quiet {
    color: var(--muted);
  }
  .back {
    min-height: 44px;
    padding: 0;
    border: none;
    background: none;
    color: var(--accent);
    font: inherit;
    font-weight: 600;
    cursor: pointer;
  }
  .item {
    display: grid;
    gap: 2px;
    width: 100%;
    padding: var(--space-3) 0;
    border: none;
    border-bottom: 1px solid color-mix(in srgb, var(--line) 60%, transparent);
    background: none;
    color: var(--text);
    font: inherit;
    text-align: left;
    cursor: pointer;
  }
  .item strong {
    font-family: Spectral, serif;
    font-size: 1.12rem;
  }
  .item span {
    color: var(--muted);
  }
  .person {
    margin-left: calc(6px + var(--d) * 22px);
    border-left: 2px solid var(--line);
    position: relative;
    animation: grow 0.4s ease-out backwards;
    animation-delay: calc(min(var(--i), 30) * 18ms);
  }
  .person::before {
    content: '';
    position: absolute;
    left: -6px;
    top: 17px;
    width: 10px;
    height: 10px;
    border-radius: 50%;
    background: var(--accent);
  }
  .person button {
    display: grid;
    gap: 1px;
    width: 100%;
    padding: 8px 4px 8px 18px;
    border: none;
    background: none;
    color: var(--text);
    font: inherit;
    text-align: left;
    cursor: pointer;
  }
  .person button:disabled {
    cursor: default;
  }
  .person strong {
    font-family: Spectral, serif;
    font-size: 1.12rem;
  }
  .person span {
    line-height: 1.4;
  }
  .person small {
    color: var(--accent);
    font-size: 0.82rem;
  }
  .row {
    padding: 10px 0;
    border-top: 1px solid var(--line);
  }
  .row:first-child {
    border-top: none;
  }
  .row strong {
    display: block;
    font-family: Spectral, serif;
    font-size: 1.12rem;
  }
  .row p {
    margin: 2px 0;
    line-height: 1.4;
  }
  .col {
    color: var(--muted);
  }
  .ref {
    min-height: 36px;
    margin-right: 14px;
    padding: 0 2px;
    border: none;
    background: none;
    color: var(--accent);
    font: inherit;
    font-weight: 500;
    cursor: pointer;
  }
  .ref:disabled {
    color: var(--muted);
    cursor: default;
  }
  @keyframes grow {
    from {
      opacity: 0;
      transform: translateX(-8px);
    }
  }
  @media (prefers-reduced-motion: reduce) {
    .person {
      animation: none;
    }
  }
</style>
