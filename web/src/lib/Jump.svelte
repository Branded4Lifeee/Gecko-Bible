<script lang="ts">
  import { t } from './i18n/index.svelte';
  // Keyboard jump: press / (or g) anywhere, type "rom 8 28", press Enter.
  import type { Book } from './data';
  import type { Place } from './settings.svelte';
  import { reference } from './search';
  import { placeName } from './refs';

  let { books, go }: { books: Book[]; go: (p: Place) => void } = $props();
  let open = $state(false);
  let text = $state('');
  let input: HTMLInputElement | undefined = $state();
  const found = $derived(reference(text, books));

  function onkey(e: KeyboardEvent) {
    const t = e.target as HTMLElement | null;
    if (open || e.metaKey || e.ctrlKey || e.altKey) return;
    if (t && (t.isContentEditable || /^(INPUT|TEXTAREA|SELECT)$/.test(t.tagName))) return;
    if (e.key === '/' || e.key === 'g') {
      e.preventDefault();
      text = '';
      open = true;
      queueMicrotask(() => input?.focus());
    }
  }
  function submit(e: Event) {
    e.preventDefault();
    if (found) {
      open = false;
      go(found);
    }
  }
</script>

<svelte:window onkeydown={onkey} />

{#if open}
  <div class="back" role="presentation" onclick={() => (open = false)}></div>
  <form class="jump" role="dialog" aria-label={t('Go to a verse')} onsubmit={submit} onkeydown={(e) => e.key === 'Escape' && (open = false)}>
    <label for="jump-in">{t('Go to')}</label>
    <input id="jump-in" bind:this={input} bind:value={text} placeholder="rom 8 28" autocomplete="off" autocapitalize="off" spellcheck="false" />
    <p aria-live="polite">{found ? t('Press Enter for {place}', { place: `${placeName(found, books)}${found.verse ? `:${found.verse}` : ''}` }) : text ? t('Type a book, chapter and verse') : t('A book, a chapter and a verse')}</p>
  </form>
{/if}

<style>
  .back { position: fixed; inset: 0; background: rgb(0 0 0 / 0.5); z-index: 60; }
  .jump { position: fixed; z-index: 61; top: 18vh; left: 50%; translate: -50% 0; width: min(92vw, 420px); padding: var(--space-4); border-radius: var(--radius); background: var(--surface); border: 1px solid var(--line); color: var(--text); }
  label { font-weight: 600; color: var(--accent); }
  input { display: block; width: 100%; min-height: 48px; margin: var(--space-2) 0; padding: 0 var(--space-3); border-radius: 12px; border: 1px solid var(--line); background: var(--base); color: var(--text); font: inherit; font-size: 1.2rem; }
  p { margin: 0; color: var(--muted); font-size: 0.9rem; }
</style>
