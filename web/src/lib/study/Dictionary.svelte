<script lang="ts">
  import { t as tr } from '../i18n/index.svelte';
  // Dictionary (lib/study/dictionary_screen.dart): Easton's and Smith's.
  import { dictionary, entryBody, type Entry } from '../search';

  let query = $state('');
  let entries: Entry[] = $state([]);
  let opened: Record<string, string> = $state({});
  $effect(() => {
    const q = query;
    dictionary(q, 120).then((e) => {
      if (q === query) entries = e;
    });
  });
  const key = (e: Entry) => `${e.source}|${e.term}`;
  async function toggle(e: Entry) {
    const k = key(e);
    if (opened[k] !== undefined) {
      const { [k]: _, ...rest } = opened;
      opened = rest;
      return;
    }
    opened = { ...opened, [k]: '…' };
    opened = { ...opened, [k]: await entryBody(e) };
  }
</script>

<div class="pg">
  <h1>{tr('Dictionary')}</h1>
  <input class="search" type="search" placeholder={tr('Search a term')} aria-label={tr('Search a term')} bind:value={query} />
  {#each entries as e (key(e))}
    <button class="row" aria-expanded={opened[key(e)] !== undefined} onclick={() => toggle(e)}><strong>{e.term}</strong><span>{e.source}</span></button>
    {#if opened[key(e)] !== undefined}<p class="text body">{opened[key(e)]}</p>{/if}
  {/each}
  {#if query.trim() && !entries.length}<p class="quiet">{tr('No entry starts with “{q}”.', { q: query.trim() })}</p>{/if}
  <p class="credit">{tr('Easton\'s Bible Dictionary (1897) and Smith\'s Bible Dictionary, public domain.')}</p>
</div>

<style>
  .body { white-space: pre-line; animation: pg-rise var(--dur-calm) var(--ease-out) both; }
</style>
