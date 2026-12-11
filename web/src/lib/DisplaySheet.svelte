<script lang="ts">
  import Sheet from './Sheet.svelte';
  import { settings, LINE_SPACINGS, MIN_TEXT, MAX_TEXT } from './settings.svelte';
  import { themes, themeNames } from './themes';
  import { TRANSLATIONS } from './data';
  import { t as tr, msg } from './i18n/index.svelte';
  import LanguagePicker from './i18n/LanguagePicker.svelte';

  let { open = $bindable(false), held }: { open: boolean; held: string[] } = $props();
  const spacingNames = [msg('spacing|Close'), msg('spacing|Roomy'), msg('spacing|Airy')];
</script>

<Sheet bind:open label={tr('Reading display')}>
  <h2>{tr('Reading display')}</h2>

  <label class="row">
    <span>{tr('Reading focus')}<small>{tr('Only the words, nothing else')}</small></span>
    <input type="checkbox" bind:checked={settings.focus} />
  </label>

  <h3>{tr('Look')}</h3>
  <div class="chips">
    {#each themeNames as name}
      <button
        class:on={settings.theme === name}
        aria-pressed={settings.theme === name}
        onclick={() => (settings.theme = name)}
        style="--swatch: {themes[name].base}; --swatch-glow: {themes[name].glow}"
      >
        <span class="swatch" aria-hidden="true"></span>{tr(themes[name].label)}
      </button>
    {/each}
  </div>

  <h3 id="size-label">{tr('Text size')}</h3>
  <div class="size">
    <span aria-hidden="true" style="font-size: 14px">A</span>
    <input type="range" min={MIN_TEXT} max={MAX_TEXT} step="1" bind:value={settings.textSize} aria-labelledby="size-label" />
    <span aria-hidden="true" style="font-size: 34px">A</span>
  </div>

  <h3>{tr('Typeface')}</h3>
  <div class="chips">
    <button class:on={settings.font === 'classic'} aria-pressed={settings.font === 'classic'} onclick={() => (settings.font = 'classic')} style="font-family: Spectral, serif">{tr('Classic')}</button>
    <button class:on={settings.font === 'clear'} aria-pressed={settings.font === 'clear'} onclick={() => (settings.font = 'clear')} style="font-family: 'Atkinson Hyperlegible', sans-serif">{tr('typeface|Clear')}</button>
  </div>

  <h3>{tr('Line spacing')}</h3>
  <div class="chips">
    {#each LINE_SPACINGS as s, i}
      <button class:on={settings.lineSpacing === s} aria-pressed={settings.lineSpacing === s} onclick={() => (settings.lineSpacing = s)}>{tr(spacingNames[i])}</button>
    {/each}
  </div>

  <label class="row">
    <span>{tr('Wider letters and words')}<small>{tr('More room between letters, for easier reading')}</small></span>
    <input type="checkbox" bind:checked={settings.airy} />
  </label>

  <label class="row">
    <span>{tr('Reading ruler')}<small>{tr('A band that follows your finger along the line')}</small></span>
    <input type="checkbox" bind:checked={settings.ruler} />
  </label>

  <label class="row">
    <span>{tr('Hebrew, Aramaic and Greek')}<small>{tr('The original under each verse')}</small></span>
    <input type="checkbox" bind:checked={settings.showOriginal} />
  </label>

  <label class="row">
    <span>{tr('Engravings')}<small>{tr('Doré’s pictures beside the verses they show')}</small></span>
    <input type="checkbox" bind:checked={settings.showArt} />
  </label>

  <label class="row">
    <span>{tr('Footnotes')}<small>{tr('Small letters that open notes on a verse')}</small></span>
    <input type="checkbox" bind:checked={settings.showNotes} />
  </label>

  <h3>{tr('Another translation')}</h3>
  <div class="chips">
    <button class:on={settings.translation === null} aria-pressed={settings.translation === null} onclick={() => (settings.translation = null)}>{tr('None')}</button>
    {#each Object.entries(TRANSLATIONS) as [code, t]}
      {#if !held.includes(code)}
        <button class:on={settings.translation === code} aria-pressed={settings.translation === code} onclick={() => (settings.translation = code)} title={t.title}>{t.short}</button>
      {/if}
    {/each}
  </div>

  <h3>{tr('Language')}</h3>
  <LanguagePicker />
</Sheet>

<style>
  h2 {
    font-family: var(--heading-font), serif;
    margin: 0 0 var(--space-4);
  }
  h3 {
    font-size: 0.8rem;
    letter-spacing: 0.08em;
    text-transform: uppercase;
    color: var(--muted);
    margin: var(--space-5) 0 var(--space-2);
  }
  .row {
    display: flex;
    justify-content: space-between;
    align-items: center;
    gap: var(--space-4);
    min-height: 56px;
    margin-top: var(--space-3);
    cursor: pointer;
  }
  .row small {
    display: block;
    color: var(--muted);
    font-size: 0.85rem;
  }
  .row input {
    width: 22px;
    height: 22px;
    accent-color: var(--accent);
    flex: none;
  }
  .chips {
    display: flex;
    flex-wrap: wrap;
    gap: var(--space-2);
  }
  .chips button {
    min-height: 44px;
    display: inline-flex;
    align-items: center;
    gap: var(--space-2);
    padding: 0 var(--space-4);
    border-radius: 999px;
    border: 1px solid var(--line);
    background: var(--surface);
    color: var(--text);
    font: inherit;
    cursor: pointer;
    transition: transform var(--dur-quick) var(--ease-spring), border-color var(--dur-quick);
  }
  .chips button:active {
    transform: scale(0.94);
  }
  .chips button.on {
    border-color: var(--accent);
    color: var(--accent);
  }
  .swatch {
    width: 16px;
    height: 16px;
    border-radius: 50%;
    background: radial-gradient(circle at 30% 30%, var(--swatch-glow), var(--swatch) 70%);
    border: 1px solid var(--line);
  }
  .size {
    display: flex;
    align-items: center;
    gap: var(--space-3);
  }
  .size input {
    flex: 1;
    accent-color: var(--accent);
    min-height: 44px;
  }
</style>
