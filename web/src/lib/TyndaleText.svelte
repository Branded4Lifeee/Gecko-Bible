<script lang="ts">
  // Notes, introductions and articles from Tyndale, set as reading. A
  // reference in them opens that passage.
  import { blocksOf, piecesOf, plainOf } from './tyndale';
  import type { Place } from './settings.svelte';

  let { body, go, level = 4 }: { body: string; go: (p: Place) => void; level?: number } = $props();
  const blocks = $derived(blocksOf(body));
</script>

{#snippet line(text: string)}{#each piecesOf(text) as p}{#if p.link}{@const l = p.link}<a
        href="#{l.book}.{l.chapter}.{l.verse}"
        class:b={p.bold}
        class:i={p.italic}
        class:q={p.quoted}
        class:sc={p.capitals}
        onclick={(e) => { e.preventDefault(); go({ book: l.book, chapter: l.chapter, verse: l.verse || undefined }); }}>{p.text}</a
      >{:else}<span class:b={p.bold} class:i={p.italic} class:q={p.quoted} class:sc={p.capitals} class:he={p.hebrew}>{p.text}</span>{/if}{/each}{/snippet}

<div class="tyndale">
  {#each blocks as block}
    {#if block.kind === 'heading'}
      <p class="h" role="heading" aria-level={level}>{plainOf(block.text)}</p>
    {:else if block.kind === 'item'}
      <p class="item">{@render line(block.text)}</p>
    {:else if block.kind === 'quotation'}
      <blockquote>{@render line(block.text)}</blockquote>
    {:else}
      <p>{@render line(block.text)}</p>
    {/if}
  {/each}
</div>

<style>
  .tyndale { font-family: var(--reading-font); font-size: 1.05rem; line-height: 1.6; }
  p { margin: 0 0 0.7em; }
  .h { font-family: var(--ui-font); font-size: 1rem; font-weight: 600; margin: 1em 0 0.4em; }
  .item { padding-left: 1.1em; text-indent: -0.8em; }
  .item::before { content: '• '; }
  blockquote { margin: 0 0 0.8em 4px; padding-left: 12px; border-left: 2px solid var(--accent); font-style: italic; }
  .b { font-weight: 700; }
  .q { font-weight: 600; }
  .i { font-style: italic; }
  .sc { font-variant: small-caps; letter-spacing: 0.03em; }
  .he { font-family: 'Noto Serif Hebrew', serif; }
  a { color: var(--accent); text-decoration: underline; text-decoration-color: color-mix(in srgb, var(--accent) 40%, transparent); }
</style>
