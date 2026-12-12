<script lang="ts">
  import { t as tr } from '../i18n/index.svelte';
  // Timeline, as lib/library/timeline_screen.dart: every book in the order it
  // was probably written, with a chart of when the writing happened.
  import type { Book } from '../data';
  import type { Place } from '../settings.svelte';
  import { addItem, createList, lists } from '../user/store';
  import { saving } from '../user/status.svelte';

  let { books, go }: { books: Book[]; go: (p: Place) => void } = $props();

  /** Where each period ends, and its name. */
  const PERIODS: [number, string][] = [
    [-500, 'Before 500 BC'],
    [-200, '500 to 200 BC'],
    [1, '200 BC to the turn of the era'],
    [100, 'First century AD'],
    [200, 'Second century'],
    [400, 'Third and fourth centuries'],
    [700, 'Fifth to seventh centuries'],
    [9999, 'Later'],
  ];
  const UNDATED = 8;
  const START = -1000;
  const END = 1000;
  const CANONS: [string, string][] = [
    ['J', 'Jewish'],
    ['P', 'Protestant'],
    ['C', 'Catholic'],
    ['O', 'Orthodox'],
    ['E', 'Ethiopian'],
  ];
  const DATE_NOTE =
    'Dates are estimates of when a book was written, not of the events in it. Scholars disagree about many, and religious traditions often date them earlier.';

  const periodOf = (year: number) => PERIODS.findIndex(([end]) => year < end);
  const along = (year: number) => Math.min(1, Math.max(0, (year - START) / (END - START)));

  let canon: string | null = $state(null);
  let current = $state(0);
  let saved = $state('');
  const included = (b: Book) => canon == null || b.canons.includes(canon);

  const groups = $derived.by(() => {
    const dated = books.filter((b) => b.from != null && b.to != null).sort((a, b) => a.from! + a.to! - (b.from! + b.to!) || a.id - b.id);
    const out: [number, Book[]][] = [];
    for (const b of dated) {
      const p = periodOf(Math.trunc((b.from! + b.to!) / 2));
      if (!out.length || out[out.length - 1][0] !== p) out.push([p, []]);
      out[out.length - 1][1].push(b);
    }
    const undated = books.filter((b) => b.from == null);
    if (undated.length) out.push([UNDATED, undated]);
    return out;
  });

  // How much writing fell in each half century; an uncertain date is shared out.
  const YEARS = 50;
  const BINS = (END - START) / YEARS;
  const bars = $derived.by(() => {
    const weight = new Array<number>(BINS).fill(0);
    for (const b of books) {
      if (b.from == null || b.to == null || !included(b)) continue;
      const first = Math.min(BINS - 1, Math.max(0, Math.trunc((b.from - START) / YEARS)));
      const last = Math.min(BINS - 1, Math.max(first, Math.trunc((b.to - START) / YEARS)));
      for (let i = first; i <= last; i++) weight[i] += 1 / (last - first + 1);
    }
    const most = Math.max(1, ...weight);
    return weight.map((w, i) => ({ h: Math.max(0.03, Math.sqrt(w / most)), period: periodOf(START + i * YEARS + YEARS / 2) }));
  });

  const headings: Record<number, HTMLElement> = {};
  function jump(e: MouseEvent) {
    const box = (e.currentTarget as HTMLElement).getBoundingClientRect();
    const year = Math.round(START + ((e.clientX - box.left) / box.width) * (END - START));
    const wanted = periodOf(year);
    const g = groups.find(([p]) => p >= wanted) ?? groups[groups.length - 1];
    headings[g[0]]?.scrollIntoView({ behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'instant' : 'smooth', block: 'start' });
  }

  // The period whose heading is nearest the top lights its bars.
  $effect(() => {
    void groups;
    const seen = new IntersectionObserver(
      (entries) => {
        for (const en of entries) if (en.isIntersecting) current = Number((en.target as HTMLElement).dataset.period);
      },
      { rootMargin: '-230px 0px -50% 0px' },
    );
    for (const el of Object.values(headings)) if (el) seen.observe(el);
    return () => seen.disconnect();
  });

  /** Keeps the books shown, oldest first, as a reading list. */
  async function makeList() {
    const name = canon == null ? 'In the order written' : `In the order written: ${CANONS.find(([l]) => l === canon)![1]}`;
    const chosen = groups.filter(([p]) => p !== UNDATED).flatMap(([, bs]) => bs.filter(included));
    await saving(
      (async () => {
        const id = (await lists()).find((l) => l.name === name)?.id ?? (await createList(name));
        for (const b of chosen) await addItem(id, b.id, 0, 0);
      })(),
    );
    saved = `Saved ${chosen.length} books to your lists as “${name}”.`;
  }
</script>

<div class="timeline">
  <h1>{tr('Timeline')}</h1>
  <div class="chips" role="radiogroup" aria-label={tr('Canon')}>
    <button role="radio" aria-checked={canon === null} class:on={canon === null} onclick={() => (canon = null)}>{tr('All')}</button>
    {#each CANONS as [letter, title]}<button role="radio" aria-checked={canon === letter} class:on={canon === letter} onclick={() => (canon = letter)}>{title}</button>{/each}
  </div>

  <div class="chart-wrap">
    <button class="chart" onclick={jump} aria-label={tr('When the books were written. Choose a time to jump to that period.')}>
      {#each bars as bar, i (i)}
        <span class="bar" class:lit={bar.period === current} style="height: {bar.h * 100}%"></span>
      {/each}
    </button>
    <div class="years" aria-hidden="true">
      <span style="left: 0">1000 BC</span><span style="left: 25%">500 BC</span><span style="left: 50%">AD 1</span><span style="left: 75%">AD 500</span><span style="left: 100%">AD 1000</span>
    </div>
  </div>

  <p class="quiet">{DATE_NOTE} Each bar runs from 1000 BC to AD 1000.</p>
  <button class="link" onclick={makeList}>{tr('Make a reading list in this order')}</button>
  {#if saved}<p class="note" role="status">{saved}</p>{/if}

  {#each groups as [period, bs] (period)}
    {@const n = bs.filter(included).length}
    <h2 bind:this={headings[period]} data-period={period}>
      <span>{period === UNDATED ? tr('Date unknown or disputed') : PERIODS[period][1]}</span>
      <small>{n} {n === 1 ? 'book' : 'books'}</small>
    </h2>
    <ol class="spine">
      {#each bs as b (b.id)}
        <li class:dim={!included(b)}>
          <button onclick={() => go({ book: b.id, chapter: 1 })}>
            <strong>{b.name}</strong>
            <small>{b.date}</small>
            {#if b.from != null && b.to != null}
              <span class="span" aria-hidden="true"><i style="left: {Math.min(along(b.from) * 100, 99)}%; width: max({(along(b.to) - along(b.from)) * 100}%, 5px)"></i></span>
            {/if}
          </button>
        </li>
      {/each}
    </ol>
  {/each}
</div>

<style>
  .timeline {
    max-width: 760px;
    margin: 0 auto;
    padding: var(--space-4) var(--space-5) 140px;
  }
  h1 {
    font-family: var(--heading-font), serif;
    font-size: clamp(2.2rem, 9vw, 3.2rem);
    margin: var(--space-3) 0;
    line-height: 1.1;
  }
  .chips {
    display: flex;
    gap: 8px;
    overflow-x: auto;
    padding-bottom: 4px;
    scrollbar-width: none;
  }
  .chips button {
    flex: none;
    min-height: 40px;
    padding: 0 14px;
    border: 1px solid var(--line);
    border-radius: 999px;
    background: none;
    color: var(--text);
    font: inherit;
    cursor: pointer;
  }
  .chips button.on {
    background: var(--accent);
    border-color: var(--accent);
    color: var(--base);
    font-weight: 600;
  }
  .chart-wrap {
    position: sticky;
    top: 78px;
    z-index: 3;
    margin: var(--space-3) calc(-1 * var(--space-2)) 0;
    padding: var(--space-2) var(--space-2) 20px;
    border-radius: 16px;
    background: color-mix(in srgb, var(--base) 86%, transparent);
    backdrop-filter: blur(12px);
  }
  .chart {
    display: flex;
    align-items: flex-end;
    gap: 2px;
    width: 100%;
    height: 78px;
    padding: 0;
    border: none;
    background: none;
    cursor: pointer;
  }
  .bar {
    flex: 1;
    border-radius: 2px;
    background: color-mix(in srgb, var(--line) 90%, transparent);
    transition:
      background 0.3s ease,
      height 0.4s ease;
  }
  .bar.lit {
    background: var(--accent);
  }
  .years {
    position: relative;
    height: 14px;
    margin-top: 4px;
    font-size: 10px;
    color: var(--muted);
  }
  .years span {
    position: absolute;
    transform: translateX(-50%);
    white-space: nowrap;
  }
  .years span:first-child {
    transform: none;
  }
  .years span:last-child {
    transform: translateX(-100%);
  }
  .quiet,
  .note {
    color: var(--muted);
    font-size: 0.85rem;
    line-height: 1.5;
  }
  .note {
    color: var(--accent);
  }
  .link {
    min-height: 44px;
    padding: 0;
    border: none;
    background: none;
    color: var(--accent);
    font: inherit;
    font-weight: 600;
    cursor: pointer;
  }
  h2 {
    display: flex;
    justify-content: space-between;
    align-items: baseline;
    scroll-margin-top: 240px;
    margin: var(--space-6) 0 var(--space-2);
    font-family: Spectral, serif;
    font-weight: 500;
    font-size: 1.3rem;
    color: var(--accent);
  }
  h2 small {
    font-family: var(--ui-font, system-ui), sans-serif;
    font-size: 0.8rem;
    color: var(--muted);
  }
  .spine {
    list-style: none;
    margin: 0;
    padding: 0 0 0 28px;
    position: relative;
  }
  .spine::before {
    content: '';
    position: absolute;
    left: 9px;
    top: 0;
    bottom: 0;
    width: 1.5px;
    background: color-mix(in srgb, var(--accent) 35%, transparent);
  }
  .spine li {
    position: relative;
    margin-bottom: 8px;
    transition: opacity 0.3s ease;
  }
  .spine li::before {
    content: '';
    position: absolute;
    left: -23px;
    top: 18px;
    width: 8px;
    height: 8px;
    border-radius: 50%;
    background: var(--accent);
    box-shadow: 0 0 0 2px var(--base);
  }
  .spine li.dim {
    opacity: 0.35;
  }
  .spine li.dim::before {
    background: var(--base);
    border: 1.5px solid var(--accent);
    width: 5px;
    height: 5px;
  }
  .spine button {
    display: grid;
    gap: 2px;
    width: 100%;
    padding: 10px 14px 12px;
    border: 1px solid color-mix(in srgb, var(--line) 50%, transparent);
    border-radius: 16px;
    background: color-mix(in srgb, var(--raised) 75%, transparent);
    color: var(--text);
    font: inherit;
    text-align: left;
    cursor: pointer;
  }
  .spine strong {
    font-family: Spectral, serif;
    font-size: 1.06rem;
    font-weight: 500;
  }
  .spine small {
    color: var(--muted);
  }
  .span {
    position: relative;
    height: 4px;
    margin-top: 8px;
    border-radius: 2px;
    background: color-mix(in srgb, var(--line) 45%, transparent);
  }
  .span i {
    position: absolute;
    top: 0;
    bottom: 0;
    border-radius: 2px;
    background: var(--accent);
  }
  @media (prefers-reduced-motion: reduce) {
    .bar,
    .spine li {
      transition: none;
    }
  }
</style>
