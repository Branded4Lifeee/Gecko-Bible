<script lang="ts">
  import { t as tr } from '../i18n/index.svelte';
  // Themes and people (ArticlesScreen in lib/study/tyndale_views.dart).
  import { articles, TYNDALE_CREDIT, type Article } from '../tyndale';
  import type { Place } from '../settings.svelte';
  import TyndaleText from '../TyndaleText.svelte';

  let { go, opened = null, onopen }: { go: (p: Place) => void; opened?: string | null; onopen: (k: string | null) => void } = $props();
  let all: Article[] = $state([]);
  let failed = $state(false);
  articles().then((a) => (all = a), () => (failed = true));
  let query = $state('');
  let kind: 'all' | 'person' | 'theme' = $state('all');
  const shown = $derived(all.filter((a) => (kind === 'all' || a.kind === kind) && a.title.toLowerCase().includes(query.trim().toLowerCase())));
  const article = $derived(opened ? (all.find((a) => String(a.id) === opened) ?? null) : null);
</script>

<div class="pg">
  {#if article}
    <button class="back" onclick={() => onopen(null)}>‹ {tr('Themes and people')}</button>
    <h1>{article.title}</h1>
    <TyndaleText body={article.body} {go} level={2} />
    <p class="credit">{TYNDALE_CREDIT}</p>
  {:else}
    <h1>{tr('Themes and people')}</h1>
    {#if failed}<p class="quiet">{tr('The articles could not be opened. Try again with a connection.')}</p>{/if}
    <input class="search" type="search" placeholder={tr('Search a theme or a person')} aria-label={tr('Search a theme or a person')} bind:value={query} />
    <div class="chips" role="radiogroup" aria-label={tr('Show')}>
      {#each [['all', tr('All')], ['person', tr('People')], ['theme', tr('Themes')]] as [k, label]}
        <button role="radio" aria-checked={kind === k} class:on={kind === k} onclick={() => (kind = k as typeof kind)}>{label}</button>
      {/each}
    </div>
    {#if all.length}
      <p class="quiet">{shown.length ? `${shown.length} articles from the Tyndale Open Study Notes, each with the passages to read for it.` : `Nothing matches “${query.trim()}”.`}</p>
    {/if}
    {#each shown as a (a.id)}
      <button class="row" onclick={() => onopen(String(a.id))}><strong>{a.title}</strong><span>{a.kind === 'person' ? tr('Person') : tr('Theme')}</span></button>
    {/each}
  {/if}
</div>
