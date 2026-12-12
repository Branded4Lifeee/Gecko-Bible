<script lang="ts">
  import { t as tr } from '../i18n/index.svelte';
  // Every connection, as lib/connect/web_screen.dart: all the cross-references
  // at once as arcs over a line from Genesis to Revelation.
  import { onDestroy, onMount } from 'svelte';
  import { at } from '../base';
  import type { Book } from '../data';
  import type { Place } from '../settings.svelte';
  import { ARC_BACKGROUND, ARC_KINDS, kindCounts, partners, type ArcData } from './arcs';

  let { books, go }: { books: Book[]; go: (p: Place) => void } = $props();

  const WIDTH = 1800;
  const HEIGHT = 560;
  const hex = (n: number) => `#${n.toString(16).padStart(6, '0')}`;
  const commas = (n: number) => n.toLocaleString('en-US');

  let data: ArcData | null = $state.raw(null);
  let failed = $state(false);
  let drawing = $state(true);
  let chosen = $state(-1);
  let zoom = $state(1);
  let canvas: HTMLCanvasElement | undefined = $state();
  let scroller: HTMLDivElement | undefined = $state();
  let worker: Worker | null = null;
  let viewWidth = $state(360);
  let turn = 0;
  let whole: ImageData | null = null;

  onMount(() => {
    worker = new Worker(new URL('./arcs.worker.ts', import.meta.url), { type: 'module' });
    worker.onmessage = (e) => {
      const m = e.data;
      if (m.kind === 'loaded') {
        data = m.data;
        draw(-1);
      } else if (m.kind === 'drawn' && m.turn === turn) {
        const image = new ImageData(m.pixels, m.width, m.height);
        if (chosen < 0) whole = image;
        canvas?.getContext('2d')?.putImageData(image, 0, 0);
        drawing = false;
      } else if (m.kind === 'failed') failed = true;
    };
    worker.postMessage({ kind: 'load', url: new URL(at('data/arcs.bin.gz'), location.href).href });
  });
  onDestroy(() => worker?.terminate());

  function draw(highlight: number) {
    if (highlight < 0 && whole) {
      canvas?.getContext('2d')?.putImageData(whole, 0, 0);
      drawing = false;
      return;
    }
    drawing = true;
    worker?.postMessage({ kind: 'draw', width: WIDTH, height: HEIGHT, highlight, turn: ++turn });
  }

  function pick(e: MouseEvent) {
    const d = data;
    if (!d) return;
    const box = (e.currentTarget as HTMLElement).getBoundingClientRect();
    const place = Math.floor(((e.clientX - box.left) / box.width) * d.verses);
    const book = d.bookOf[Math.max(0, Math.min(d.verses - 1, place))];
    chosen = book === chosen ? -1 : book;
    draw(chosen);
  }

  function choose(i: number) {
    chosen = i;
    draw(i);
  }

  /** The book's name where it fits, else its code, else nothing. */
  function label(b: { name: string; code: string; count: number }, verses: number) {
    const room = (b.count / verses) * viewWidth * zoom;
    return room > 7.5 * b.name.length ? b.name : room > 30 ? b.code : '';
  }

  function setZoom(z: number) {
    const s = scroller;
    const middle = s ? (s.scrollLeft + s.clientWidth / 2) / s.scrollWidth : 0.5;
    zoom = z;
    requestAnimationFrame(() => {
      if (s) s.scrollLeft = middle * s.scrollWidth - s.clientWidth / 2;
    });
  }

  const counts = $derived(data ? kindCounts(data) : []);
  const detail = $derived.by(() => {
    const d = data;
    if (!d || chosen < 0) return null;
    const { total, others } = partners(d, chosen);
    const ranked = others
      .map((n, i) => [i, n])
      .filter(([, n]) => n > 0)
      .sort((a, b) => b[1] - a[1])
      .slice(0, 8);
    const book = d.books[chosen];
    return { book, total, ranked, id: books.find((b) => b.code === book.code)?.id ?? null };
  });
</script>

<div class="connections">
  <h1>{tr('Every connection')}</h1>
  <p class="lead">
    {#if data}
      All {commas(data.from.length)} links between verses, at once. The line runs from Genesis on the left to Revelation on the right. Each arc joins two verses that point to one another, and the farther apart they are, the higher it rises.
    {:else if failed}
      The links could not be loaded. Check the connection and try again.
    {:else}
      Drawing every link between verses…
    {/if}
  </p>

  <div class="viewer" style="--bg: {hex(ARC_BACKGROUND)}">
    {#if drawing && !failed}<div class="busy" aria-hidden="true"></div>{/if}
    <div class="scroll" bind:this={scroller} bind:clientWidth={viewWidth}>
      <div class="inner" style="width: {zoom * 100}%">
        <button class="sky" onclick={pick} aria-label={tr('Arcs for every link between verses. Choose a book to bring its links forward.')}>
          <canvas bind:this={canvas} width={WIDTH} height={HEIGHT}></canvas>
        </button>
        {#if data}
          {@const d = data}
          <div class="strip">
            {#each d.books as b, i (b.code)}
              <button
                class="book"
                class:nt={b.section === 'New Testament'}
                class:other={b.section !== 'New Testament' && b.section !== 'Old Testament'}
                class:on={i === chosen}
                style="flex: {b.count} 0 0"
                title={b.name}
                onclick={() => choose(i === chosen ? -1 : i)}
              ><span>{label(b, d.verses)}</span></button>
            {/each}
          </div>
        {/if}
      </div>
    </div>
  </div>
  <div class="zoom" role="group" aria-label={tr('Zoom')}>
    {#each [1, 2, 4, 8] as z}<button class:on={zoom === z} aria-pressed={zoom === z} onclick={() => setZoom(z)}>{z}×</button>{/each}
    <span>{tr('Zoom in and scroll sideways. Choose a book to bring its links forward.')}</span>
  </div>

  {#if detail}
    <section class="detail">
      <h2>{detail.book.name}</h2>
      <p>{commas(detail.total)} links begin or end in {detail.book.name}. Most are with:</p>
      <div class="partners">
        {#each detail.ranked as [i, n] (i)}
          <button onclick={() => choose(i)}>{data?.books[i].name} <small>{commas(n)}</small></button>
        {/each}
      </div>
      <div class="actions">
        {#if detail.id}{@const id = detail.id}<button class="primary" onclick={() => go({ book: id, chapter: 1 })}>{tr('Open {book}', { book: detail.book.name })}</button>{/if}
        <button class="link" onclick={() => choose(-1)}>{tr('Show all')}</button>
      </div>
    </section>
  {/if}

  {#if data}
    <ul class="legend">
      {#each ARC_KINDS as k, i}
        {#if counts[i]}<li><span style="background: {hex(k.color)}"></span>{k.title} <small>{commas(counts[i])}</small></li>{/if}
      {/each}
    </ul>
  {/if}
</div>

<style>
  .connections {
    max-width: 1100px;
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
    font-family: Spectral, serif;
    font-size: 1.08rem;
    line-height: 1.55;
    max-width: 680px;
  }
  .viewer {
    position: relative;
    border-radius: 18px;
    overflow: hidden;
    background: var(--bg);
    box-shadow: 0 20px 60px rgb(0 0 0 / 0.35);
  }
  .busy {
    position: absolute;
    inset: 0 0 auto;
    height: 2px;
    z-index: 2;
    background: linear-gradient(90deg, transparent, #e6bd62, transparent);
    background-size: 40% 100%;
    background-repeat: no-repeat;
    animation: sweep 1.1s linear infinite;
  }
  .scroll {
    overflow-x: auto;
    overscroll-behavior-x: contain;
    scrollbar-width: thin;
  }
  .inner {
    min-width: 100%;
    transition: width 0.35s ease;
  }
  .sky {
    display: block;
    width: 100%;
    padding: 0;
    border: none;
    background: none;
    cursor: crosshair;
  }
  canvas {
    display: block;
    width: 100%;
    height: clamp(220px, 31vw, 340px);
  }
  .strip {
    display: flex;
    height: 26px;
  }
  .book {
    min-width: 0;
    padding: 0;
    border: none;
    border-right: 1px solid var(--bg);
    background: rgb(230 189 98 / 0.28);
    color: #fff;
    font: 600 10px var(--ui-font, system-ui), sans-serif;
    overflow: hidden;
    white-space: nowrap;
    cursor: pointer;
    transition: background 0.2s ease;
  }
  .book.nt {
    background: rgb(114 174 255 / 0.28);
  }
  .book.other {
    background: rgb(95 220 174 / 0.22);
  }
  .book.on {
    background: #e6bd62;
    color: var(--bg);
  }
  .book.nt.on {
    background: #72aeff;
  }
  .zoom {
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    gap: 6px;
    margin: var(--space-3) 0;
  }
  .zoom button {
    min-width: 44px;
    min-height: 40px;
    border: 1px solid var(--line);
    border-radius: 999px;
    background: none;
    color: var(--text);
    font: inherit;
    cursor: pointer;
  }
  .zoom button.on {
    background: var(--accent);
    border-color: var(--accent);
    color: var(--base);
    font-weight: 700;
  }
  .zoom span {
    color: var(--muted);
    font-size: 0.85rem;
    margin-left: 6px;
  }
  .detail {
    margin: var(--space-4) 0;
    padding: var(--space-4);
    border: 1px solid var(--line);
    border-radius: 20px;
    background: color-mix(in srgb, var(--raised) 80%, transparent);
    animation: rise 0.3s ease-out;
  }
  .detail h2 {
    font-family: var(--heading-font), serif;
    margin: 0 0 var(--space-1);
  }
  .partners {
    display: flex;
    flex-wrap: wrap;
    gap: 6px;
  }
  .partners button {
    min-height: 40px;
    padding: 0 12px;
    border: 1px solid var(--line);
    border-radius: 999px;
    background: none;
    color: var(--text);
    font: inherit;
    cursor: pointer;
  }
  .partners small {
    color: var(--accent);
    margin-left: 4px;
  }
  .actions {
    display: flex;
    flex-wrap: wrap;
    gap: var(--space-3);
    align-items: center;
    margin-top: var(--space-3);
  }
  .primary {
    min-height: 46px;
    padding: 0 20px;
    border: none;
    border-radius: 999px;
    background: var(--accent);
    color: var(--base);
    font: inherit;
    font-weight: 700;
    cursor: pointer;
  }
  .link {
    min-height: 44px;
    border: none;
    background: none;
    color: var(--accent);
    font: inherit;
    font-weight: 600;
    cursor: pointer;
  }
  .legend {
    display: flex;
    flex-wrap: wrap;
    gap: 8px 18px;
    padding: 0;
    list-style: none;
    font-size: 0.88rem;
  }
  .legend li {
    display: flex;
    align-items: center;
    gap: 6px;
  }
  .legend span {
    width: 12px;
    height: 12px;
    border-radius: 50%;
  }
  .legend small {
    color: var(--muted);
  }
  @keyframes sweep {
    from {
      background-position: -40% 0;
    }
    to {
      background-position: 140% 0;
    }
  }
  @keyframes rise {
    from {
      opacity: 0;
      transform: translateY(6px);
    }
  }
  @media (prefers-reduced-motion: reduce) {
    .busy,
    .detail {
      animation: none;
    }
    .inner {
      transition: none;
    }
  }
</style>
