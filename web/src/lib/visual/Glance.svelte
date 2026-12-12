<script lang="ts">
  import { t as tr } from '../i18n/index.svelte';
  // Your Bible at a glance, as lib/mine/reading_map_screen.dart: every chapter
  // of every book as a small square, lit when it has been read.
  import type { Book } from '../data';
  import type { Place } from '../settings.svelte';
  import { chaptersRead, onChange } from '../user/store';
  import { allPlans, daysRead, planDays } from '../plans';

  let { books, go }: { books: Book[]; go: (p: Place) => void } = $props();

  let seen: Set<string> = $state(new Set());
  let everything = $state(false);
  let ready = $state(false);

  /** Chapters read, and chapters in any ticked day of a plan. */
  async function refresh() {
    const s = new Set((await chaptersRead()).keys());
    for (const plan of await allPlans().catch(() => [])) {
      const ticked = await daysRead(plan.key);
      if (!ticked.size) continue;
      const days = await planDays(plan, books);
      for (const d of ticked) for (const p of days[d] ?? []) s.add(`${p.book}.${p.chapter}`);
    }
    seen = s;
    ready = true;
  }
  void refresh();
  $effect(() => onChange((what) => (what === 'read' || what === 'kv') && void refresh()));

  const shown = $derived(books.filter((b) => everything || b.canons.includes('P')));
  const sections = $derived([...new Set(shown.map((b) => b.section))]);
  const count = (bs: Book[]) => {
    let read = 0;
    let total = 0;
    for (const b of bs) {
      total += b.chapters;
      for (let c = 1; c <= b.chapters; c++) if (seen.has(`${b.id}.${c}`)) read++;
    }
    return { read, total };
  };
  const overall = $derived(count(shown));
  const commas = (n: number) => n.toLocaleString('en-US');
</script>

<div class="glance">
  <h1>{tr('Your Bible at a glance')}</h1>
  <p class="big"><strong>{commas(overall.read)}</strong> of {commas(overall.total)} chapters read</p>
  <div class="bar" role="progressbar" aria-valuemin="0" aria-valuemax={overall.total} aria-valuenow={overall.read} aria-label="{commas(overall.read)} of {commas(overall.total)} chapters read">
    <span style="width: {overall.total ? (overall.read / overall.total) * 100 : 0}%"></span>
  </div>
  {#if ready}
    <p class="quiet">
      {overall.read === 0 ? tr('A chapter lights up here when you read it, or when a day of a reading plan that holds it is ticked.') : tr('Touch a square to read that chapter.')}
    </p>
  {/if}
  <div class="segments" role="radiogroup" aria-label={tr('Books')}>
    <button role="radio" aria-checked={!everything} class:on={!everything} onclick={() => (everything = false)}>{tr('The 66 books')}</button>
    <button role="radio" aria-checked={everything} class:on={everything} onclick={() => (everything = true)}>{tr('Every book')}</button>
  </div>

  {#each sections as section (section)}
    {@const inside = shown.filter((b) => b.section === section)}
    {@const c = count(inside)}
    <h2><span>{section}</span><small>{c.read} of {c.total}</small></h2>
    {#each inside as b (b.id)}
      {@const bc = count([b])}
      <div class="book">
        <div class="name">
          <strong>{b.name}</strong>
          <small class:done={bc.read === bc.total}>{bc.read === bc.total ? tr('All read') : tr('{n} of {all}', { n: bc.read, all: bc.total })}</small>
        </div>
        <div class="squares">
          {#each { length: b.chapters } as _, i}
            {@const read = seen.has(`${b.id}.${i + 1}`)}
            <button
              class:read
              style="--i: {i}"
              aria-label="{b.name} {i + 1}, {read ? 'read' : 'not read yet'}"
              title="{b.name} {i + 1}"
              onclick={() => go({ book: b.id, chapter: i + 1 })}
            ></button>
          {/each}
        </div>
      </div>
    {/each}
  {/each}
</div>

<style>
  .glance {
    max-width: 820px;
    margin: 0 auto;
    padding: var(--space-4) var(--space-5) 140px;
  }
  h1 {
    font-family: var(--heading-font), serif;
    font-size: clamp(2.2rem, 9vw, 3.2rem);
    margin: var(--space-3) 0;
    line-height: 1.1;
  }
  .big {
    font-family: Spectral, serif;
    font-size: 1.15rem;
    margin: 0 0 var(--space-2);
  }
  .big strong {
    font-family: var(--heading-font), serif;
    font-size: 2.2rem;
    color: var(--accent);
  }
  .bar {
    height: 8px;
    border-radius: 4px;
    background: color-mix(in srgb, var(--line) 70%, transparent);
    overflow: hidden;
  }
  .bar span {
    display: block;
    height: 100%;
    background: var(--accent);
    transition: width 0.6s ease;
  }
  .quiet {
    color: var(--muted);
  }
  .segments {
    display: flex;
    margin: var(--space-3) 0;
    border: 1px solid var(--line);
    border-radius: 999px;
    overflow: hidden;
  }
  .segments button {
    flex: 1;
    min-height: 44px;
    border: none;
    background: none;
    color: var(--text);
    font: inherit;
    cursor: pointer;
  }
  .segments button.on {
    background: var(--accent);
    color: var(--base);
    font-weight: 600;
  }
  h2 {
    display: flex;
    justify-content: space-between;
    align-items: baseline;
    font-family: var(--heading-font), serif;
    font-size: 1.35rem;
    margin: var(--space-6) 0 var(--space-1);
  }
  h2 small {
    font-family: var(--ui-font, system-ui), sans-serif;
    font-size: 0.85rem;
    color: var(--muted);
    font-weight: 400;
  }
  .book {
    padding: 10px 0 2px;
  }
  .name {
    display: flex;
    justify-content: space-between;
    align-items: baseline;
    margin-bottom: 6px;
  }
  .name strong {
    font-family: Spectral, serif;
  }
  .name small {
    color: var(--muted);
    font-size: 0.8rem;
  }
  .name small.done {
    color: var(--accent);
  }
  .squares {
    display: flex;
    flex-wrap: wrap;
    gap: 3px;
  }
  .squares button {
    width: 16px;
    height: 16px;
    padding: 0;
    border: none;
    border-radius: 3px;
    background: color-mix(in srgb, var(--line) 80%, transparent);
    cursor: pointer;
    transition: transform 0.15s ease;
  }
  .squares button.read {
    background: var(--accent);
    animation: glow 0.6s ease-out backwards;
    animation-delay: calc(var(--i) * 6ms);
  }
  .squares button:hover,
  .squares button:focus-visible {
    transform: scale(1.35);
  }
  @keyframes glow {
    from {
      opacity: 0;
      transform: scale(0.4);
    }
  }
  @media (prefers-reduced-motion: reduce) {
    .squares button.read {
      animation: none;
    }
    .bar span,
    .squares button {
      transition: none;
    }
  }
</style>
