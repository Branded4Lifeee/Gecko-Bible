<script lang="ts">
  import { t as tr } from '../i18n/index.svelte';
  // Connections (lib/connect/connect_screen.dart): a verse with its strongest
  // cross-references around it. Choosing one moves there, leaving a trail.
  import { untrack } from 'svelte';
  import { crossRefs, verseText, type Book, type CrossRef } from '../data';
  import type { Place } from '../settings.svelte';
  import { placeName } from '../refs';

  let { books, start, go }: { books: Book[]; start: Place; go: (p: Place) => void } = $props();
  type At = { book: number; chapter: number; verse: number };
  // The trail starts where the reader is; it does not follow later moves.
  let trail: At[] = $state(untrack(() => [{ book: start.book, chapter: start.chapter, verse: start.verse ?? 1 }]));
  const here = $derived(trail[trail.length - 1]);
  let links: CrossRef[] = $state([]);
  let text = $state('');
  let ready = $state(false);
  $effect(() => {
    const h = here;
    ready = false;
    Promise.all([crossRefs(h.book, h.chapter, h.verse).catch(() => []), verseText(h.book, h.chapter, h.verse).catch(() => '')]).then(([l, t]) => {
      links = l.filter((r) => !r.loose).slice(0, 7);
      text = t;
      ready = true;
    });
  });
  const label = (p: At) => placeName(p, books);
  // Where each link sits around the centre, as fractions of the map.
  const spots = $derived(links.map((_, i) => ({ x: 0.5 + Math.cos((2 * Math.PI * i) / links.length - Math.PI / 2) * 0.36, y: 0.5 + Math.sin((2 * Math.PI * i) / links.length - Math.PI / 2) * 0.4 })));
  function thread(x: number, y: number) {
    const [cx, cy] = [50, 50];
    const [px, py] = [x * 100, y * 100];
    const [mx, my] = [(cx + px) / 2, (cy + py) / 2];
    return `M${cx},${cy} Q${mx - (py - cy) * 0.18},${my + (px - cx) * 0.18} ${px},${py}`;
  }
</script>

<div class="pg">
  <h1>{tr('Connections')}</h1>
  {#if trail.length > 1}
    <button class="back" onclick={() => (trail = trail.slice(0, -1))}>↶ {tr('Back to {place}', { place: label(trail[trail.length - 2]) })}</button>
  {/if}
  {#key `${here.book}.${here.chapter}.${here.verse}`}
    {#if ready && !links.length}
      <p class="quiet">{tr('No cross-references for this verse yet. Open a verse in the Old or New Testament, then come back.')}</p>
    {:else}
      <div class="map" aria-label={tr('Verses linked to {place}', { place: label(here) })}>
        <svg viewBox="0 0 100 100" preserveAspectRatio="none" aria-hidden="true">
          {#each spots as s, i}
            <path d={thread(s.x, s.y)} pathLength="1" style="--i: {i}; --strength: {1 - i / (spots.length + 2)}" />
          {/each}
        </svg>
        <div class="node centre">{label(here)}</div>
        {#each links as l, i}
          <button class="node" style="left: {spots[i].x * 100}%; top: {spots[i].y * 100}%; --i: {i}" onclick={() => (trail = [...trail, { book: l.book, chapter: l.chapter, verse: l.verse }])}>
            {placeName(l, books)}{l.end ? `–${l.end}` : ''}
          </button>
        {/each}
      </div>
    {/if}
    <p class="where">{label(here)}</p>
    <p class="verse">{text}</p>
  {/key}
  <div class="chips"><button class="on" onclick={() => go(here)}>{tr('Read in context')}</button></div>
</div>

<style>
  .map { position: relative; aspect-ratio: 0.92; max-height: 70vh; margin: var(--space-3) auto; }
  svg { position: absolute; inset: 0; width: 100%; height: 100%; overflow: visible; }
  path { fill: none; stroke: var(--accent); stroke-width: calc(1px + 1.5px * var(--strength)); vector-effect: non-scaling-stroke; opacity: calc(0.25 + 0.6 * var(--strength)); stroke-dasharray: 1; stroke-dashoffset: 1; animation: draw 700ms var(--ease-out) forwards; animation-delay: calc(var(--i) * 40ms); }
  @keyframes draw { to { stroke-dashoffset: 0; } }
  .node { position: absolute; transform: translate(-50%, -50%); width: 92px; min-height: 52px; padding: 4px 8px; border-radius: 999px; border: 1px solid color-mix(in srgb, var(--accent) 50%, transparent); background: var(--raised); color: var(--text); font-family: var(--reading-font); font-size: 0.78rem; line-height: 1.2; text-align: center; cursor: pointer; box-shadow: 0 4px 12px rgb(0 0 0 / 0.25); animation: out 700ms var(--ease-out) both; animation-delay: calc(var(--i) * 40ms); }
  @keyframes out { from { left: 50%; top: 50%; opacity: 0; } }
  .centre { left: 50%; top: 50%; width: 128px; min-height: 76px; display: grid; place-items: center; background: var(--accent); color: var(--base); font-size: 1rem; font-weight: 600; box-shadow: 0 0 32px color-mix(in srgb, var(--accent) 60%, transparent); animation: none; cursor: default; }
  .where { color: var(--accent); font-weight: 600; margin: var(--space-2) 0 var(--space-1); }
  .verse { font-family: var(--reading-font); font-size: 1.25rem; line-height: 1.5; margin: 0 0 var(--space-3); animation: pg-rise var(--dur-calm) var(--ease-out) both; }
  @media (prefers-reduced-motion: reduce) { path { stroke-dashoffset: 0; animation: none; } .node { animation: none; } }
</style>
