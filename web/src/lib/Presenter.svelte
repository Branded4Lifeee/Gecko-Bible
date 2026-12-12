<script lang="ts">
  import { t as tr } from './i18n/index.svelte';
  // A screen for a TV or projector: one verse at a time, very large. Arrow keys,
  // space, or a tap on either side steps; F goes full screen; Escape leaves.
  // Sermon mode: given [slides], it steps through sermon notes instead, a point
  // and then each verse typed under it, with the notes shown or left off.
  import { chapter as loadChapter, type Book, type Verse } from './data';
  import type { Place } from './settings.svelte';
  import { placeName } from './refs';
  import type { Slide } from './sermons';

  let { books, place = null, slides = null, close }: { books: Book[]; place?: Place | null; slides?: Slide[] | null; close: () => void } = $props();
  /** In sermon mode, whether the points of the notes are shown or only the verses. */
  let notesShown = $state(localStorage.getItem('b4l.presentNotes') !== 'off');
  let verses: Verse[] = $state([]);
  let i = $state(0);
  let scale = $state(1);
  let box: HTMLDivElement | undefined = $state();

  type Screen = { text: string; ref: string; kind: Slide['kind'] };
  const shown: Screen[] = $derived(
    slides
      ? slides.filter((s) => notesShown || s.kind !== 'note').map((s) => ({ text: s.text, ref: s.kind === 'verse' ? s.label : '', kind: s.kind }))
      : verses
          .filter((v) => parseInt(v.label, 10) > 0 && v.english.trim())
          .map((v) => ({ text: v.english, ref: place ? placeName({ book: place.book, chapter: place.chapter, verse: parseInt(v.label, 10) }, books) : '', kind: 'verse' as const })),
  );
  const cur = $derived(shown[i] ?? null);
  function toggleNotes() {
    // Stay on the same verse, or the nearest screen before it.
    const at = cur;
    notesShown = !notesShown;
    localStorage.setItem('b4l.presentNotes', notesShown ? 'on' : 'off');
    const next = shown.findIndex((s) => s === at || (at && s.text === at.text && s.ref === at.ref));
    i = next >= 0 ? next : Math.min(i, Math.max(0, shown.length - 1));
  }

  $effect(() => {
    const p = place;
    if (!p) return;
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
  const text = $derived(cur?.kind === 'verse' ? cur.text.replace(/\s+/g, ' ').trim() : (cur?.text ?? '').replace(/[ \t]+/g, ' ').trim());
  const size = $derived(`${scale * (cur?.kind === 'title' ? 7 : text.length > 260 ? 3.4 : text.length > 140 ? 4.4 : 5.6)}vmin`);
</script>

<div class="present" bind:this={box} role="dialog" aria-label={tr('Presenter')} tabindex="-1" onkeydown={key}>
  <div class="bar">
    <button onclick={close} aria-label={tr('Leave the presenter')}>✕</button>
    <button onclick={() => (scale = Math.max(0.6, scale - 0.1))} aria-label={tr('Smaller text')}>A−</button>
    <button onclick={() => (scale = Math.min(1.6, scale + 0.1))} aria-label={tr('Larger text')}>A+</button>
    <button onclick={toggleFull}>{tr('Full screen')}</button>
    {#if slides}
      <button aria-pressed={notesShown} onclick={toggleNotes}>{notesShown ? tr('Notes shown') : tr('Verses only')}</button>
      <span class="count">{i + 1} / {shown.length}</span>
    {/if}
  </div>
  <button class="side left" onclick={() => step(-1)} aria-label={tr('Verse before')}></button>
  <button class="side right" onclick={() => step(1)} aria-label={tr('Next verse')}></button>
  {#if cur}
    <p class="verse" class:point={cur.kind !== 'verse'} class:title={cur.kind === 'title'} style="font-size: {size}" aria-live="polite">{text}</p>
    {#if cur.ref}<p class="ref">{cur.ref}</p>{/if}
  {:else if slides}
    <p class="verse point">{tr('Nothing to show. Type a verse such as John 3:16 in the notes.')}</p>
  {/if}
</div>

<style>
  .present { position: fixed; inset: 0; z-index: 100; background: #000; color: #fff; display: grid; place-content: center; padding: 6vmin 9vmin; text-align: center; outline: none; }
  .verse { font-family: 'Spectral', Georgia, serif; line-height: 1.3; margin: 0 0 4vmin; max-width: 70ch; }
  .point { font-family: var(--heading-font), 'Spectral', serif; color: #f3e6c8; white-space: pre-wrap; }
  .title { color: #d9b45a; }
  .count { align-self: center; color: #aaa; font-size: 0.9rem; margin-left: auto; padding-right: 8px; }
  .bar button[aria-pressed='false'] { color: #aaa; }
  .ref { color: #d9b45a; font-size: 3.2vmin; letter-spacing: 0.1em; text-transform: uppercase; margin: 0; }
  .side { position: absolute; top: 12vmin; bottom: 0; width: 18vw; border: none; background: none; cursor: pointer; }
  .left { left: 0; } .right { right: 0; }
  .bar { position: absolute; top: 0; left: 0; right: 0; display: flex; gap: 8px; padding: 8px; opacity: 0.35; z-index: 2; }
  .bar:hover, .bar:focus-within { opacity: 1; }
  .bar button { min-width: 44px; min-height: 44px; padding: 0 14px; border-radius: 999px; border: 1px solid #555; background: #111; color: #fff; font: inherit; cursor: pointer; }
</style>
