<script lang="ts">
  import { t as tr, lang, locale } from './i18n/index.svelte';
  // Feasts and seasons, as lib/study/calendar_screen.dart: the coming feasts of
  // the church year and the Jewish year, each with a few readings.
  import type { Book } from './data';
  import type { Place } from './settings.svelte';
  import { reference } from './search';
  import { allFeasts, upcomingFeasts, feastDate, feastShort, daysUntil, KIND_TITLES, type Feast, type FeastKind } from './feasts';

  let { books, go }: { books: Book[]; go: (p: Place) => void } = $props();

  const now = new Date();
  let feasts: Feast[] = $state([]);
  let failed = $state(false);
  let only: FeastKind | null = $state(null);
  let opened: string | null = $state(null);

  allFeasts().then((f) => (feasts = f), () => (failed = true));

  const coming = $derived(upcomingFeasts(feasts, now, 16, only ? [only] : ['church', 'jewish']));

  /** A reading's place: "1MA 4:36" by the book's code, or a name such as "Isaiah 64:1". */
  function placeOf(ref: string): Place | null {
    const plain = ref.trim().replace(/\s*[–—-]\s*\d+(?::\d+)?$/, '');
    const coded = /^([A-Z0-9]{2,6})\s+(\d+)(?::(\d+))?$/.exec(plain);
    if (coded) {
      const book = books.find((b) => b.code === coded[1]);
      const chapter = Number(coded[2]);
      if (book && chapter >= 1 && chapter <= book.chapters) return { book: book.id, chapter, ...(coded[3] ? { verse: Number(coded[3]) } : {}) };
    }
    return reference(plain, books);
  }
  // Dates and "in 3 days" in the reader's language; English keeps the app's wording.
  const DAY_MS = 86400000;
  const short = (day: number) => (lang.code === 'en' ? feastShort(day) : new Date(day * DAY_MS).toLocaleDateString(locale(), { month: 'long', day: 'numeric', timeZone: 'UTC' }));
  const long = (day: number) => (lang.code === 'en' ? feastDate(day) : new Date(day * DAY_MS).toLocaleDateString(locale(), { weekday: 'long', month: 'long', day: 'numeric', year: 'numeric', timeZone: 'UTC' }));
  function until(day: number) {
    const said = daysUntil(day, now);
    if (said === 'today') return tr('today');
    if (said === 'tomorrow') return tr('tomorrow');
    return tr('in {n} days', { n: Number(said.replace(/\D/g, '')) });
  }
</script>

<div class="feasts">
  <h1>{tr('Feasts and seasons')}</h1>
  <div class="chips" role="radiogroup" aria-label={tr('Show')}>
    <button role="radio" aria-checked={only === null} class:on={only === null} onclick={() => (only = null)}>{tr('All')}</button>
    {#each ['church', 'jewish'] as const as k}
      <button role="radio" aria-checked={only === k} class:on={only === k} onclick={() => (only = k)}>{tr(KIND_TITLES[k])}</button>
    {/each}
  </div>
  {#if failed}
    <p class="quiet">{tr('The feasts could not be loaded. Check the connection and try again.')}</p>
  {/if}
  <div class="rows">
    {#each coming as d (d.feast.id + d.day)}
      {@const open = opened === d.feast.id + d.day}
      <div class="feast" class:open>
        <button class="row" aria-expanded={open} onclick={() => (opened = open ? null : d.feast.id + d.day)}>
          <strong>{d.feast.name}</strong>
          <span>{short(d.day)}, {until(d.day)}{d.feast.kind === 'jewish' ? `. ${tr('Begins at sundown the evening before')}` : ''}</span>
        </button>
        {#if open}
          <div class="detail">
            <p class="date">{long(d.day)}</p>
            <p>{d.feast.about}</p>
            <h2>{tr('Read')}</h2>
            {#each d.feast.readings as [ref, label]}
              {@const p = placeOf(ref)}
              {#if p}
                <button class="reading" onclick={() => go(p)}>{label}<span aria-hidden="true">›</span></button>
              {:else}
                <p class="reading off">{label}</p>
              {/if}
            {/each}
          </div>
        {/if}
      </div>
    {/each}
  </div>
  <p class="quiet">{tr('Church dates follow the Western churches. Jewish dates follow the fixed Hebrew calendar.')}</p>
</div>

<style>
  .feasts {
    max-width: 720px;
    margin: 0 auto;
    padding: var(--space-4) var(--space-5) 140px;
  }
  h1 {
    font-family: var(--heading-font), serif;
    font-size: clamp(2.2rem, 9vw, 3.2rem);
    margin: var(--space-3) 0;
    line-height: 1.1;
  }
  h2 {
    font-size: 1rem;
    margin: var(--space-4) 0 var(--space-1);
  }
  .chips {
    display: flex;
    gap: var(--space-2);
    margin-bottom: var(--space-2);
  }
  .chips button {
    min-height: 40px;
    padding: 0 var(--space-4);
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
  .feast {
    border-bottom: 1px solid color-mix(in srgb, var(--line) 60%, transparent);
  }
  .row {
    display: grid;
    gap: 2px;
    width: 100%;
    padding: var(--space-4) 0;
    border: none;
    background: none;
    color: var(--text);
    font: inherit;
    text-align: left;
    cursor: pointer;
  }
  .row strong {
    font-family: Spectral, serif;
    font-size: 1.15rem;
  }
  .row span,
  .quiet {
    color: var(--muted);
  }
  .quiet {
    font-size: 0.85rem;
    margin-top: var(--space-5);
  }
  .detail {
    padding: 0 0 var(--space-4);
    line-height: 1.55;
    animation: open 0.25s ease-out;
  }
  .date {
    color: var(--accent);
    font-weight: 600;
    margin: 0;
  }
  .reading {
    display: flex;
    justify-content: space-between;
    width: 100%;
    min-height: 44px;
    align-items: center;
    padding: 0;
    border: none;
    border-top: 1px solid color-mix(in srgb, var(--line) 40%, transparent);
    background: none;
    color: var(--accent);
    font: inherit;
    font-weight: 600;
    text-align: left;
    cursor: pointer;
  }
  .reading.off {
    color: var(--muted);
    font-weight: 400;
    cursor: default;
  }
  @keyframes open {
    from {
      opacity: 0;
      transform: translateY(-6px);
    }
  }
  @media (prefers-reduced-motion: reduce) {
    .detail {
      animation: none;
    }
  }
</style>
