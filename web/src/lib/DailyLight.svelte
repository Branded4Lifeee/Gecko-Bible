<script lang="ts">
  import { t as tr, lang, locale } from './i18n/index.svelte';
  // Daily Light on the Daily Path, as lib/today/daily_light_screen.dart: a
  // morning and an evening reading for each day, made of Bible verses.
  import type { Place } from './settings.svelte';
  import { eveningAt } from './prayer';
  import { dailyLight, readingOf, DAILY_LIGHT_CREDIT, type DailyReading, type DailyQuote, type DailyPlace } from './feasts';

  let { go }: { go: (p: Place) => void } = $props();

  const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  const now = new Date();
  let date = $state(new Date(now.getFullYear(), now.getMonth(), now.getDate()));
  let evening = $state(eveningAt(now));
  let light: Map<number, DailyReading> | null = $state(null);
  let failed = $state(false);

  dailyLight().then((l) => (light = l), () => (failed = true));

  const reading = $derived(light ? readingOf(light, date, evening) : null);
  const isToday = $derived(date.getMonth() === now.getMonth() && date.getDate() === now.getDate());
  const target = (p: DailyPlace): Place => (p.verse ? { book: p.book, chapter: p.chapter, verse: p.verse } : { book: p.book, chapter: p.chapter });

  function step(by: number) {
    date = new Date(date.getFullYear(), date.getMonth(), date.getDate() + by);
  }
</script>

{#snippet quote(q: DailyQuote)}{q.text}{#if q.place}{@const p = q.place}<button class="src" onclick={() => go(target(p))} aria-label={tr('Read {place}', { place: p.label })}>{p.label}</button>{/if}{/snippet}

<div class="light">
  <h1>Daily Light</h1>
  <div class="day">
    <button class="arrow" onclick={() => step(-1)} aria-label={tr('Day before')}>‹</button>
    <p class="date">{lang.code === 'en' ? `${MONTHS[date.getMonth()]} ${date.getDate()}` : date.toLocaleDateString(locale(), { month: 'long', day: 'numeric' })}</p>
    <button class="arrow" onclick={() => step(1)} aria-label={tr('Day after')}>›</button>
  </div>
  <div class="when" role="radiogroup" aria-label={tr('Reading')}>
    <button role="radio" aria-checked={!evening} class:on={!evening} onclick={() => (evening = false)}>{tr('Morning')}</button>
    <button role="radio" aria-checked={evening} class:on={evening} onclick={() => (evening = true)}>{tr('Evening')}</button>
  </div>
  {#if !isToday}<button class="link center" onclick={() => (date = new Date(now.getFullYear(), now.getMonth(), now.getDate()))}>{tr('Back to today')}</button>{/if}

  {#if failed}
    <p class="quiet">{tr('The readings could not be opened.')}</p>
  {:else if reading}
    {#key reading}
      <article>
        <p class="key">{@render quote(reading.key)}</p>
        {#each reading.paragraphs as paragraph}
          <p>{#each paragraph as q, i}{#if i > 0}{' — '}{/if}{@render quote(q)}{/each}</p>
        {/each}
        {#if !reading.matched && reading.places.length}
          <h2>{tr('Taken from')}</h2>
          <div class="chips">
            {#each reading.places as p}<button onclick={() => go(target(p))}>{p.label}</button>{/each}
          </div>
        {/if}
      </article>
    {/key}
    <p class="quiet">{DAILY_LIGHT_CREDIT}</p>
  {:else}
    <p class="quiet">…</p>
  {/if}
</div>

<style>
  .light {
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
    margin: var(--space-5) 0 var(--space-2);
  }
  .day {
    display: grid;
    grid-template-columns: 48px 1fr 48px;
    align-items: center;
    text-align: center;
  }
  .date {
    font-family: var(--heading-font), serif;
    font-size: 1.3rem;
    margin: 0;
  }
  .arrow {
    width: 44px;
    height: 44px;
    border-radius: 50%;
    border: 1px solid var(--line);
    background: none;
    color: var(--text);
    font-size: 1.4rem;
    cursor: pointer;
  }
  .when {
    display: flex;
    margin: var(--space-4) 0;
    border: 1px solid var(--line);
    border-radius: 999px;
    overflow: hidden;
  }
  .when button {
    flex: 1;
    min-height: 44px;
    border: none;
    background: none;
    color: var(--text);
    font: inherit;
    cursor: pointer;
  }
  .when button.on {
    background: var(--accent);
    color: var(--base);
    font-weight: 600;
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
  .center {
    display: block;
    margin: 0 auto;
  }
  article {
    font-family: Spectral, serif;
    font-size: 1.07rem;
    line-height: 1.6;
    animation: rise 0.35s ease-out;
  }
  .key {
    font-size: 1.35rem;
    font-style: italic;
    line-height: 1.45;
  }
  .src {
    display: inline;
    padding: 0 6px;
    border: none;
    background: none;
    color: var(--accent);
    font: 600 0.8rem var(--ui-font, system-ui), sans-serif;
    font-style: normal;
    cursor: pointer;
  }
  .chips {
    display: flex;
    flex-wrap: wrap;
    gap: 6px;
  }
  .chips button {
    min-height: 36px;
    padding: 0 12px;
    border: 1px solid var(--line);
    border-radius: 999px;
    background: none;
    color: var(--text);
    font: 0.85rem var(--ui-font, system-ui), sans-serif;
    cursor: pointer;
  }
  .quiet {
    color: var(--muted);
    font-size: 0.85rem;
    margin-top: var(--space-6);
  }
  @keyframes rise {
    from {
      opacity: 0;
      transform: translateY(8px);
    }
  }
  @media (prefers-reduced-motion: reduce) {
    article {
      animation: none;
    }
  }
</style>
