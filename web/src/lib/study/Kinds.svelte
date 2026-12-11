<script lang="ts">
  // Browse by kind (lib/study/kinds_screen.dart): every parable, miracle or
  // prayer in one list.
  import { load, type Book } from '../data';
  import type { Place } from '../settings.svelte';
  import { resolveRef, spoken } from '../refs';

  let { books, go, opened = null, onopen }: { books: Book[]; go: (p: Place) => void; opened?: string | null; onopen: (k: string | null) => void } = $props();
  type Kind = { id: string; title: string; under: string; items: [string, string][] };
  let kinds: Kind[] = $state([]);
  load<{ kinds: Kind[] }>('lists.json').then((l) => (kinds = l.kinds));
  const kind = $derived(kinds.find((k) => k.id === opened) ?? null);
</script>

<div class="pg">
  {#if kind}
    <button class="back" onclick={() => onopen(null)}>‹ Browse by kind</button>
    <h1>{kind.title}</h1>
    <p class="intro">{kind.under}</p>
    {#each kind.items as [title, ref], i}
      {@const p = resolveRef(ref, books)}
      <button class="row" style="--i: {i}" disabled={!p} onclick={() => p && go(p)}><strong>{title}</strong><span>{spoken(ref, books)}</span></button>
    {/each}
  {:else}
    <h1>Browse by kind</h1>
    <p class="intro">Every parable, miracle or prayer in one list, so you can read them side by side or pick one.</p>
    {#each kinds as k, i (k.id)}
      <button class="row" style="--i: {i}" onclick={() => onopen(k.id)}><strong>{k.title}</strong><span>{k.items.length} passages. {k.under}</span></button>
    {/each}
  {/if}
</div>
