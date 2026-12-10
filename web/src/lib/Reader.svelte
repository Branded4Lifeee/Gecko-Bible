<script lang="ts">
  import { flushSync } from 'svelte';
  import { chapter as loadChapter, translated, warm, direction, TRANSLATIONS, TRANSLATION_LANG, HeldError, type Book, type Verse } from './data';
  import { settings, type Place } from './settings.svelte';
  import { step } from './route.svelte';

  let {
    books,
    place,
    go,
    held,
  }: { books: Book[]; place: Place; go: (p: Place, from?: 'next' | 'prev' | 'pick') => void; held: string[] } = $props();

  let verses: Verse[] = $state([]);
  let other: Map<number, string> = $state(new Map());
  let otherNote = $state('');
  let shown: Place | null = $state(null);
  let error = $state('');

  const book = $derived(books.find((b) => b.id === place.book)!);
  const prev = $derived(step(place, -1, books));
  const next = $derived(step(place, 1, books));
  const focus = $derived(settings.focus);
  const translation = $derived(focus || !settings.translation || held.includes(settings.translation) ? null : settings.translation);

  // Load the chapter, then swap it in. The swap is the moment the page
  // animates, so the old page stays until the new one is ready.
  $effect(() => {
    const want = { ...place };
    const code = translation;
    let cancelled = false;
    error = '';
    Promise.all([
      loadChapter(want.book, want.chapter),
      code
        ? translated(code, want.book, want.chapter).catch((e) => (e instanceof HeldError ? 'held' : 'failed'))
        : Promise.resolve(new Map<number, string>()),
    ])
      .then(([v, t]) => {
        if (cancelled) return;
        const swap = () => {
          verses = v;
          other = t instanceof Map ? t : new Map();
          otherNote =
            t === 'held'
              ? 'This translation is not offered where you are.'
              : t === 'failed'
                ? 'The other translation could not be loaded.'
                : code && other.size === 0
                  ? `${TRANSLATIONS[code].title} does not have this chapter.`
                  : '';
          const moved = !shown || shown.book !== want.book || shown.chapter !== want.chapter;
          shown = want;
          if (moved) scrollTo({ top: 0, behavior: 'instant' });
        };
        const moving = shown && (shown.book !== want.book || shown.chapter !== want.chapter);
        if (moving && document.startViewTransition && !matchMedia('(prefers-reduced-motion: reduce)').matches) {
          document.startViewTransition(() => flushSync(swap));
        } else swap();
        // Have the neighbours ready.
        if (next) warm(next.book);
        if (prev) warm(prev.book);
      })
      .catch(() => {
        if (!cancelled) error = 'This chapter could not be loaded. Check the connection and try again.';
      });
    return () => {
      cancelled = true;
    };
  });

  function move(to: Place | null, dir: 'next' | 'prev') {
    if (!to) return;
    document.documentElement.dataset.move = dir;
    go(to, dir);
  }

  // Keyboard: arrows between chapters, unless typing or a dialog is open.
  function onkey(e: KeyboardEvent) {
    if (e.defaultPrevented || e.altKey || e.ctrlKey || e.metaKey) return;
    const t = e.target as HTMLElement;
    if (t.closest('input, textarea, select, dialog, [contenteditable]')) return;
    if (e.key === 'ArrowRight') move(next, 'next');
    else if (e.key === 'ArrowLeft') move(prev, 'prev');
  }

  // Swipe: the page follows the finger, then either goes or springs back.
  let dx = $state(0);
  let dragging = $state(false);
  let start: { x: number; y: number; id: number; locked: boolean | null } | null = null;
  function down(e: PointerEvent) {
    if (e.pointerType === 'mouse') return;
    start = { x: e.clientX, y: e.clientY, id: e.pointerId, locked: null };
  }
  function moveFinger(e: PointerEvent) {
    if (!start || e.pointerId !== start.id) return;
    const x = e.clientX - start.x;
    const y = e.clientY - start.y;
    if (start.locked === null && Math.hypot(x, y) > 10) start.locked = Math.abs(x) > Math.abs(y) * 1.4;
    if (!start.locked) return;
    dragging = true;
    const edge = (x > 0 && !prev) || (x < 0 && !next);
    dx = edge ? x * 0.15 : x;
  }
  function up(e: PointerEvent) {
    if (!start || e.pointerId !== start.id) return;
    const go = dragging && Math.abs(dx) > Math.min(110, innerWidth * 0.22);
    const dir = dx < 0 ? 'next' : 'prev';
    start = null;
    dragging = false;
    if (go) {
      dx = 0;
      move(dir === 'next' ? next : prev, dir);
    } else dx = 0;
  }
</script>

<svelte:window onkeydown={onkey} />

<div
  class="chapter"
  class:dragging
  style="--dx: {dx}px; --size: {settings.textSize}px; --spacing: {settings.lineSpacing}; --reading: {settings.font === 'clear'
    ? "'Atkinson Hyperlegible', system-ui, sans-serif"
    : "'Spectral', Georgia, serif"}"
  onpointerdown={down}
  onpointermove={moveFinger}
  onpointerup={up}
  onpointercancel={up}
  role="presentation"
>
  {#if error}
    <p class="error" role="alert">{error}</p>
  {:else if shown}
    <article aria-labelledby="chapter-title">
      <h1 id="chapter-title">
        <span class="book">{books.find((b) => b.id === shown!.book)?.name}</span>
        {#if (books.find((b) => b.id === shown!.book)?.chapters ?? 1) > 1}<span class="number">{shown.chapter}</span>{/if}
      </h1>
      {#if translation && otherNote}<p class="other-note">{otherNote}</p>{/if}
      {#each verses as v, i (i)}
        {#if v.heading && !focus}<h2 class="heading">{v.heading}</h2>{/if}
        <p class="verse" class:title={v.label === '0'}>
          {#if v.label !== '0'}<sup>{v.label}</sup>{/if}<span lang="en">{v.english}</span>
          {#if !focus && settings.showOriginal && v.original}
            <span class="original" class:hebrew={direction(v.lang) === 'rtl'} lang={v.lang ?? undefined} dir={direction(v.lang)}>{v.original}</span>
          {/if}
          {#if translation && other.get(Number(v.label))}
            <span class="other" lang={TRANSLATION_LANG[translation]}>
              <b>{TRANSLATIONS[translation].short}</b>
              {other.get(Number(v.label))}
            </span>
          {/if}
        </p>
      {/each}
    </article>

    <nav class="turn" aria-label="Chapters">
      <button disabled={!prev} onclick={() => move(prev, 'prev')}>
        <span aria-hidden="true">‹</span>
        {prev ? `${books.find((b) => b.id === prev.book)?.name} ${prev.chapter}` : ''}
      </button>
      <button disabled={!next} onclick={() => move(next, 'next')}>
        {next ? `${books.find((b) => b.id === next.book)?.name} ${next.chapter}` : ''}
        <span aria-hidden="true">›</span>
      </button>
    </nav>
  {:else}
    <div class="loading" aria-label="Loading {book?.name} {place.chapter}">
      {#each { length: 8 } as _, i}<span style="--w: {100 - ((i * 37) % 30)}%"></span>{/each}
    </div>
  {/if}
</div>

<style>
  .chapter {
    max-width: 720px;
    margin: 0 auto;
    padding: var(--space-4) var(--space-5) var(--space-7);
    transform: translateX(var(--dx));
    transition: transform var(--dur-calm) var(--ease-spring);
    touch-action: pan-y;
    view-transition-name: chapter;
  }
  .chapter.dragging {
    transition: none;
  }

  h1 {
    font-family: var(--heading-font), serif;
    font-weight: 600;
    text-align: center;
    margin: var(--space-6) 0 var(--space-6);
    line-height: 1;
  }
  h1 .book {
    display: block;
    font-size: 1rem;
    letter-spacing: 0.14em;
    text-transform: uppercase;
    color: var(--accent);
    margin-bottom: var(--space-3);
  }
  h1 .number {
    font-size: clamp(3.5rem, 14vw, 5.5rem);
    font-weight: 400;
  }

  .heading {
    font-family: var(--heading-font), serif;
    font-size: 1rem;
    font-weight: 600;
    color: var(--accent);
    margin: var(--space-6) 0 var(--space-3);
  }

  .verse {
    font-family: var(--reading);
    font-size: var(--size);
    line-height: calc(1.65 * var(--spacing));
    margin: 0 0 calc(var(--space-3) * var(--spacing));
    content-visibility: auto;
    contain-intrinsic-size: auto 4em;
  }
  .verse.title {
    font-style: italic;
    color: var(--muted);
  }
  sup {
    color: var(--accent);
    font-family: var(--ui-font);
    font-size: 0.55em;
    font-weight: 600;
    margin-right: 0.35em;
    vertical-align: 0.6em;
    line-height: 0;
  }
  .original {
    display: block;
    font-family: 'Noto Serif Hebrew', 'Times New Roman', serif;
    font-size: 0.92em;
    line-height: 1.85;
    color: var(--muted);
    margin-top: var(--space-1);
  }
  .original:not(.hebrew) {
    font-family: 'Times New Roman', serif;
  }
  .other {
    display: block;
    font-size: 0.85em;
    color: var(--muted);
    margin-top: var(--space-1);
    padding-left: var(--space-3);
    border-left: 2px solid var(--line);
  }
  .other b {
    font-family: var(--ui-font);
    font-size: 0.7em;
    letter-spacing: 0.06em;
    color: var(--accent);
    margin-right: 0.4em;
  }
  .other-note,
  .error {
    color: var(--muted);
    text-align: center;
  }

  .turn {
    display: flex;
    justify-content: space-between;
    gap: var(--space-3);
    margin-top: var(--space-6);
  }
  .turn button {
    min-height: 48px;
    display: inline-flex;
    align-items: center;
    gap: var(--space-2);
    padding: 0 var(--space-4);
    border-radius: 999px;
    border: 1px solid var(--line);
    background: color-mix(in srgb, var(--raised) 70%, transparent);
    color: var(--text);
    font: inherit;
    cursor: pointer;
    max-width: 48%;
  }
  .turn button span {
    font-size: 1.4rem;
    line-height: 1;
    color: var(--accent);
  }
  .turn button:disabled {
    visibility: hidden;
  }

  .loading {
    padding-top: 120px;
    display: grid;
    gap: 14px;
  }
  .loading span {
    height: 14px;
    border-radius: 7px;
    background: linear-gradient(90deg, var(--line), var(--raised), var(--line));
    background-size: 200% 100%;
    animation: shimmer 1.4s linear infinite;
    width: var(--w);
  }
  @keyframes shimmer {
    to {
      background-position: -200% 0;
    }
  }
</style>
