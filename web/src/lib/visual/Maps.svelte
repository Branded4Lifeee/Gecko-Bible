<script lang="ts">
  import { t as tr } from '../i18n/index.svelte';
  // Maps, as lib/study/maps_screen.dart, atlas_screen.dart and bible_map.dart:
  // Atlas in motion, every place that can be shown, and one place on the map.
  import { onDestroy } from 'svelte';
  import type { Book } from '../data';
  import type { Place } from '../settings.svelte';
  import { mapLines, paths, project, places as allPlaces, debuts as allDebuts, viewAround, BOUNDS, NARROW, LANDMARKS, type MappedPlace } from './map';

  let { books, go, opened = null, onopen }: { books: Book[]; go: (p: Place) => void; opened?: string | null; onopen: (id: string | null) => void } = $props();

  let lines: ReturnType<typeof paths> | null = $state(null);
  let list: MappedPlace[] = $state([]);
  let debuts: MappedPlace[] = $state([]);
  let failed = $state(false);
  let typed = $state('');

  Promise.all([mapLines(), allPlaces(), allDebuts()]).then(
    ([l, p, d]) => {
      lines = paths(l);
      list = p;
      debuts = d;
    },
    () => (failed = true),
  );

  const W = (BOUNDS.east - BOUNDS.west) * NARROW;
  const H = BOUNDS.north - BOUNDS.south;
  const where = (p: Place | null) => (p ? `${books.find((b) => b.id === p.book)?.name ?? ''} ${p.chapter}:${p.verse ?? 1}` : '');
  const shown = $derived.by(() => {
    const t = typed.trim().toLowerCase();
    return t ? list.filter((p) => p.name.toLowerCase().includes(t)) : list;
  });
  let limit = $state(80);
  const place = $derived(opened === 'atlas' ? null : (list.find((p) => String(p.id) === opened) ?? null));

  // Atlas in motion.
  let count = $state(0);
  let timer: ReturnType<typeof setInterval> | null = $state(null);
  function play() {
    if (timer) return stop();
    if (count >= debuts.length) count = 0;
    // The whole Bible takes about fifteen seconds to unfold.
    const step = Math.max(1, Math.ceil(debuts.length / 200));
    timer = setInterval(() => {
      if (count >= debuts.length) return stop();
      count = Math.min(debuts.length, count + step);
    }, 75);
  }
  function stop() {
    if (timer) clearInterval(timer);
    timer = null;
  }
  onDestroy(stop);
  const latest = $derived(count ? debuts[count - 1] : null);
</script>

{#snippet land(view: string, stroke: number)}
  {#if lines}
    <path class="coast" d={lines.coast} style="stroke-width: {stroke}" />
    <path class="lake" d={lines.lake} style="stroke-width: {stroke}" />
    <path class="river" d={lines.river} style="stroke-width: {stroke * 0.8}" />
  {/if}
  <title>{view}</title>
{/snippet}

<div class="maps">
  {#if failed}
    <p class="quiet">{tr('The map could not be loaded. Check the connection and try again.')}</p>
  {:else if opened === 'atlas'}
    <button class="back" onclick={() => onopen(null)}>‹ {tr('Maps')}</button>
    <h1>{tr('Atlas in motion')}</h1>
    <p class="lead">{tr('Watch the Bible spread across the land. Each place appears at the verse that first names it.')}</p>
    <svg class="map" viewBox="0 0 {W} {H}" role="img" aria-label={tr('Map of the Bible lands with {n} places shown', { n: count })}>
      {@render land('The Bible lands', 0.06)}
      {#each debuts.slice(0, count) as p, i (p.id)}
        {@const [x, y] = project(p.lat, p.lon)}
        <circle class="dot" class:fresh={i >= count - 6} cx={x} cy={y} r={i >= count - 6 ? 0.22 : 0.13} />
      {/each}
      {#if latest}
        {@const [x, y] = project(latest.lat, latest.lon)}
        <circle class="ring" cx={x} cy={y} r="0.45" />
        <text x={Math.min(x + 0.6, W - 6)} y={y + 0.2} class="label">{latest.name}</text>
      {/if}
    </svg>
    <div class="player">
      <button class="play" onclick={play} aria-label={timer ? tr('Pause') : tr('Play')} disabled={!debuts.length}>{timer ? '❚❚' : '▶'}</button>
      <input type="range" min="0" max={debuts.length} bind:value={count} oninput={stop} aria-label={tr('Places shown')} />
    </div>
    <p class="status" aria-live="polite">{count === 0 ? tr('Press play or drag the slider.') : tr('{n} of {all} places', { n: count, all: debuts.length })}</p>
    {#if latest}
      <button class="card" onclick={() => (stop(), onopen(String(latest.id)))}>
        <strong>{latest.name}</strong>
        <span>{tr('First named in {place}', { place: where(latest.first) })}</span>
      </button>
    {/if}
  {:else if place}
    {@const [x, y] = project(place.lat, place.lon)}
    {@const vb = viewAround(place.lat, place.lon)}
    <button class="back" onclick={() => history.back()}>‹ {tr('Back')}</button>
    <h1>{place.name}</h1>
    <svg class="map square" viewBox={vb.join(' ')} role="img" aria-label="{place.name} on the map">
      {@render land(place.name, vb[2] / 300)}
      {#each LANDMARKS as [name, lat, lon]}
        {@const [lx, ly] = project(lat, lon)}
        {#if Math.hypot(lx - x, ly - y) > vb[2] / 9}
          <circle class="landmark" cx={lx} cy={ly} r={vb[2] / 110} />
          <text class="small" x={lx + vb[2] / 70} y={ly + vb[2] / 110} style="font-size: {vb[2] / 26}px">{name}</text>
        {/if}
      {/each}
      <circle class="pulse" cx={x} cy={y} r={vb[2] / 40} />
      <circle class="here" cx={x} cy={y} r={vb[2] / 60} />
      <text class="label" x={x + vb[2] / 40} y={y + vb[2] / 80} style="font-size: {vb[2] / 20}px">{place.name}</text>
    </svg>
    {#if place.summary}<p class="lead">{place.summary}</p>{/if}
    <p class="quiet">{place.uses === 1 ? tr('Named in 1 verse') : tr('Named in {n} verses', { n: place.uses })}.</p>
    {#if place.first}{@const f = place.first}<button class="primary" onclick={() => go(f)}>{tr('Read where it is first named, {place}', { place: where(f) })}</button>{/if}
  {:else}
    <h1>{tr('Maps')}</h1>
    <button class="atlas" onclick={() => onopen('atlas')}>
      <svg viewBox="0 0 {W} {H}" aria-hidden="true">{@render land('', 0.08)}</svg>
      <span><strong>{tr('Atlas in motion')}</strong><small>{tr('The Bible spreading across the land')}</small></span>
    </button>
    <input class="find" type="search" placeholder={tr('Find a place')} bind:value={typed} aria-label={tr('Find a place')} />
    <p class="quiet">
      {shown.length === 0 && list.length ? tr('No place by that name.') : typed.trim() ? tr('{n} found', { n: shown.length }) : tr('{n} places, the most often named first.', { n: list.length })}
    </p>
    <div class="rows">
      {#each shown.slice(0, limit) as p (p.id)}
        <button class="row" onclick={() => onopen(String(p.id))}>
          <strong>{p.name}</strong>
          <span>{p.uses === 1 ? tr('Named in 1 verse') : tr('Named in {n} verses', { n: p.uses })}</span>
        </button>
      {/each}
    </div>
    {#if shown.length > limit}<button class="more" onclick={() => (limit += 200)}>{tr('Show more')}</button>{/if}
  {/if}
</div>

<style>
  .maps {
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
  .lead {
    line-height: 1.55;
  }
  .quiet,
  .status {
    color: var(--muted);
    font-size: 0.9rem;
  }
  .back,
  .more {
    min-height: 44px;
    padding: 0;
    border: none;
    background: none;
    color: var(--accent);
    font: inherit;
    font-weight: 600;
    cursor: pointer;
  }
  .map {
    display: block;
    width: 100%;
    border-radius: 18px;
    background: color-mix(in srgb, var(--raised) 90%, transparent);
    border: 1px solid var(--line);
  }
  .map.square {
    aspect-ratio: 1;
    animation: zoom 0.7s cubic-bezier(0.2, 0.8, 0.2, 1);
  }
  path {
    fill: none;
    stroke-linejoin: round;
    stroke-linecap: round;
  }
  .coast {
    stroke: var(--muted);
  }
  .lake {
    stroke: #6fb3d9;
  }
  .river {
    stroke: #6fb3d9;
    opacity: 0.6;
  }
  .dot {
    fill: var(--accent);
    opacity: 0.5;
  }
  .dot.fresh {
    opacity: 1;
    animation: drop 0.5s ease-out;
    transform-box: fill-box;
    transform-origin: center;
  }
  .ring {
    fill: none;
    stroke: var(--accent);
    stroke-width: 0.07;
  }
  .label {
    fill: var(--text);
    font: 600 0.75px var(--ui-font, system-ui), sans-serif;
  }
  .small {
    fill: var(--muted);
    font-family: var(--ui-font, system-ui), sans-serif;
  }
  .landmark {
    fill: var(--muted);
  }
  .here {
    fill: var(--accent);
  }
  .pulse {
    fill: var(--accent);
    opacity: 0.35;
    animation: pulse 2s ease-out infinite;
    transform-box: fill-box;
    transform-origin: center;
  }
  .player {
    display: flex;
    gap: var(--space-3);
    align-items: center;
    margin-top: var(--space-3);
  }
  .play {
    flex: none;
    width: 52px;
    height: 52px;
    border: none;
    border-radius: 50%;
    background: var(--accent);
    color: var(--base);
    font-size: 1.1rem;
    cursor: pointer;
  }
  input[type='range'] {
    flex: 1;
    accent-color: var(--accent);
  }
  .card,
  .row,
  .atlas {
    display: grid;
    gap: 2px;
    width: 100%;
    border: none;
    background: none;
    color: var(--text);
    font: inherit;
    text-align: left;
    cursor: pointer;
  }
  .card {
    padding: var(--space-3) var(--space-4);
    border: 1px solid var(--line);
    border-radius: 16px;
    background: color-mix(in srgb, var(--raised) 85%, transparent);
  }
  .card span,
  .row span {
    color: var(--muted);
  }
  .atlas {
    position: relative;
    overflow: hidden;
    padding: 0;
    border-radius: 20px;
    border: 1px solid var(--line);
    background: color-mix(in srgb, var(--raised) 90%, transparent);
  }
  .atlas svg {
    width: 100%;
    height: 150px;
    opacity: 0.7;
  }
  .atlas span {
    position: absolute;
    left: var(--space-4);
    bottom: var(--space-3);
    display: grid;
  }
  .atlas strong {
    font-family: var(--heading-font), serif;
    font-size: 1.4rem;
  }
  .atlas small {
    color: var(--muted);
  }
  .find {
    width: 100%;
    box-sizing: border-box;
    min-height: 48px;
    margin-top: var(--space-4);
    padding: 0 var(--space-4);
    border: 1px solid var(--line);
    border-radius: 999px;
    background: color-mix(in srgb, var(--base) 70%, transparent);
    color: var(--text);
    font: inherit;
  }
  .row {
    padding: var(--space-3) 0;
    border-bottom: 1px solid color-mix(in srgb, var(--line) 60%, transparent);
  }
  .row strong {
    font-family: Spectral, serif;
    font-size: 1.08rem;
  }
  .primary {
    width: 100%;
    min-height: 50px;
    margin-top: var(--space-3);
    padding: 0 var(--space-4);
    border: none;
    border-radius: 999px;
    background: var(--accent);
    color: var(--base);
    font: inherit;
    font-weight: 700;
    cursor: pointer;
  }
  @keyframes zoom {
    from {
      opacity: 0;
      transform: scale(0.92);
    }
  }
  @keyframes drop {
    from {
      transform: scale(3);
      opacity: 0;
    }
  }
  @keyframes pulse {
    from {
      transform: scale(1);
      opacity: 0.45;
    }
    to {
      transform: scale(3);
      opacity: 0;
    }
  }
  @media (prefers-reduced-motion: reduce) {
    .map.square,
    .dot.fresh,
    .pulse {
      animation: none;
    }
  }
</style>
