<script lang="ts">
  import { t as tr } from '../i18n/index.svelte';
  // Where the copies differ (lib/study/variants_screen.dart).
  import { load, type Book } from '../data';
  import type { Place } from '../settings.svelte';

  let { books, go }: { books: Book[]; go: (p: Place) => void } = $props();
  type Variant = { title: string; code: string; chapter: number; verse: number; show: string; early: string; later: string; inApp: string; note?: string };
  let variants: Variant[] = $state([]);
  let intro = $state('');
  load<{ variants: Variant[]; variantsIntro: string }>('lists.json').then((l) => {
    variants = l.variants;
    intro = l.variantsIntro;
  });
  function read(v: Variant) {
    const b = books.find((x) => x.code === v.code);
    if (b) go({ book: b.id, chapter: v.chapter, verse: v.verse });
  }
</script>

<div class="pg">
  <h1>{tr('Where the copies differ')}</h1>
  <p class="intro">{intro}</p>
  {#each variants as v, i (v.title)}
    <article style="--i: {i}">
      <h2>{v.title}</h2>
      <p class="quiet">{v.show}</p>
      <h3>{tr('The oldest copies')}</h3>
      <p class="text">{v.early}</p>
      <h3>{tr('Later copies')}</h3>
      <p class="text">{v.later}</p>
      <h3>{tr('Here')}</h3>
      <p class="text">{v.inApp}</p>
      {#if v.note}<p class="quiet">{v.note}</p>{/if}
      <button class="link" onclick={() => read(v)}>{tr('Read {place}', { place: v.show })}</button>
    </article>
  {/each}
</div>

<style>
  article { padding-bottom: var(--space-4); border-bottom: 1px solid var(--line); animation: pg-rise var(--dur-calm) var(--ease-out) both; animation-delay: calc(var(--i) * 40ms); }
  h3 { font-size: 0.8rem; letter-spacing: 0.08em; text-transform: uppercase; color: var(--muted); margin: var(--space-3) 0 var(--space-1); }
  p { margin: 0 0 var(--space-2); }
  .link { min-height: 44px; }
</style>
