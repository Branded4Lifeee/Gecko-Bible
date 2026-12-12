<script lang="ts">
  import { t as tr } from './i18n/index.svelte';
  // A screen for a TV or projector: one verse at a time, very large. Arrow keys,
  // space, or a tap on either side steps; F goes full screen; Escape leaves.
  import { chapter as loadChapter, type Book, type Verse } from './data';
  import type { Place } from './settings.svelte';
  import { placeName } from './refs';

  let { books, place, close }: { books: Book[]; place: Place; close: () => void } = $props();
  let verses: Verse[] = $state([]);
  let i = $state(0);
  let scale = $state(1);
  let box: HTMLDivElement | undefined = $state();

  const shown = $derived(verses.filter((v) => parseInt(v.label, 10) > 0 && v.english.trim()));
  const cur = $derived(shown[i] ?? null);

  $effect(() => {
    const p = place;
    loadChapter(p.book, p.chapter).then((v) => {
      verses = v;
      const at = v.filter((x) => parseInt(x.label, 10) > 0 && x.english.trim()).findIndex((x) => parseInt(x.label, 10) >= (p.verse ?? 1));
      i = Math.max(0, at);
    }, () => (verses = []));
  });
  $effect(() => {
    box?.focus();
  });

  const step = (by: number) => (i = Math.min(shown.length - 1, Math.max(0, i + by)));
  function key(e: KeyboardEvent) {
    if (e.key === 'ArrowRight' || e.key === 'ArrowDown' || e.key === ' ' || e.key === 'PageDown') step(1);
    else if (e.key === 'ArrowLeft' || e.key === 'ArrowUp' || e.key === 'PageUp') step(-1);
    else if (e.key === 'Escape') close();
    else if (e.key === 'f' || e.key === 'F') void toggleFull();
    else if (e.key === '+' || e.key === '=') scale = Math.min(1.6, scale + 0.1);
    else if (e.key === '-') scale = Math.max(0.6, scale - 0.1);
    else return;
    e.preventDefault();
  }
  async function toggleFull() {
    if (document.fullscreenElement) await document.exitFullscreen();
    else await box?.requestFullscreen?.();
  }
  const text = $derived((cur?.english ?? '').replace(/\s+/g, ' ').trim());
  const size = $derived(`${scale * (text.length > 260 ? 3.4 : text.length > 140 ? 4.4 : 5.6)}vmin`);
</script>

<div class="present" bind:this={box} role="dialog" aria-label={tr('Presenter')} tabindex="-1" onkeydown={key}>
  <div class="bar">
    <button onclick={close} aria-label={tr('Leave the presenter')}>✕</button>
    <button onclick={() => (scale = Math.max(0.6, scale - 0.1))} aria-label={tr('Smaller text')}>A−</button>
    <button onclick={() => (scale = Math.min(1.6, scale + 0.1))} aria-label={tr('Larger text')}>A+</button>
    <button onclick={toggleFull}>{tr('Full screen')}</button>
  </div>
  <button class="side left" onclick={() => step(-1)} aria-label={tr('Verse before')}></button>
  <button class="side right" onclick={() => step(1)} aria-label={tr('Next verse')}></button>
  {#if cur}
    <p class="verse" style="font-size: {size}" aria-live="polite">{text}</p>
    <p class="ref">{placeName({ book: place.book, chapter: place.chapter, verse: parseInt(cur.label, 10) }, books)}</p>
  {/if}
</div>

<style>
  .present { position: fixed; inset: 0; z-index: 100; background: #000; color: #fff; display: grid; place-content: center; padding: 6vmin 9vmin; text-align: center; outline: none; }
  .verse { font-family: 'Spectral', Georgia, serif; line-height: 1.3; margin: 0 0 4vmin; max-width: 70ch; }
  .ref { color: #d9b45a; font-size: 3.2vmin; letter-spacing: 0.1em; text-transform: uppercase; margin: 0; }
  .side { position: absolute; top: 12vmin; bottom: 0; width: 18vw; border: none; background: none; cursor: pointer; }
  .left { left: 0; } .right { right: 0; }
  .bar { position: absolute; top: 0; left: 0; right: 0; display: flex; gap: 8px; padding: 8px; opacity: 0.35; z-index: 2; }
  .bar:hover, .bar:focus-within { opacity: 1; }
  .bar button { min-width: 44px; min-height: 44px; padding: 0 14px; border-radius: 999px; border: 1px solid #555; background: #111; color: #fff; font: inherit; cursor: pointer; }
</style>
