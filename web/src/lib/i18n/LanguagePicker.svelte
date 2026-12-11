<script lang="ts">
  import { LANGUAGES, lang, setLang, fromBrowser, t } from './index.svelte';
</script>

<div class="chips" role="group" aria-label={t('Language')}>
  <button class:on={!lang.chosen} aria-pressed={!lang.chosen} onclick={() => setLang(null)}>
    {t('As the browser')} <small>({LANGUAGES.find((l) => l.code === fromBrowser())?.name})</small>
  </button>
  {#each LANGUAGES as l (l.code)}
    <button class:on={lang.chosen && lang.code === l.code} aria-pressed={lang.chosen && lang.code === l.code} lang={l.code} onclick={() => setLang(l.code)}>{l.name}</button>
  {/each}
</div>
<p class="note">{t('Menus and buttons change language. The Bible text stays in the translation you read.')}</p>

<style>
  .chips {
    display: flex;
    flex-wrap: wrap;
    gap: var(--space-2);
  }
  .chips button {
    min-height: 44px;
    padding: 0 var(--space-4);
    border: 1px solid var(--line);
    border-radius: 999px;
    background: var(--surface);
    color: var(--text);
    font: inherit;
    cursor: pointer;
  }
  .chips button.on {
    border-color: var(--accent);
    color: var(--accent);
  }
  small {
    color: var(--muted);
  }
  .note {
    margin: var(--space-2) 0 0;
    color: var(--muted);
    font-size: 0.85rem;
  }
</style>
