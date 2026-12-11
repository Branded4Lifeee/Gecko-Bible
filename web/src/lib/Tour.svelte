<script lang="ts">
  // A short tour for a first visit (lib/tour/tour_steps.dart, without pointing at the screen).
  import { t, msg } from './i18n/index.svelte';
  import LanguagePicker from './i18n/LanguagePicker.svelte';
  let { done }: { done: () => void } = $props();
  const STEPS: [string, string][] = [
    [msg('Welcome to Branded 4 Life'), msg('A short tour of what the site can do. It takes about a minute, and you can leave it at any point.')],
    [msg('Search everything'), msg('The magnifying glass at the top finds a verse like John 3:16, a name, a place, a word, or how you feel. Press / anywhere and type "rom 8 28" to jump straight to a verse.')],
    [msg('Read and listen'), msg('Read opens where you left off. Listen reads the chapter to you, lit up as it goes, in your device\'s voice or a recorded one. Present shows a verse very large for a room.')],
    [msg('Make it comfortable'), msg('Aa at the top changes the text size, the typeface, the look and the spacing, and shows or hides the original Hebrew, Aramaic and Greek.')],
    [msg('Study any verse'), msg('Tap a verse to highlight it, bookmark it, write a note, add it to a list, share it as a picture, or open its study: the original words, links to other passages, people and places, and notes.')],
    [msg('Study'), msg('The Study tab holds side-by-side accounts, study paths, learning by heart, connections, a dictionary, maps, a timeline, sermon notes and a prayer journal.')],
    [msg('Library'), msg('The Library has every book with its details, your bookshelf, and picture story books to read or have read to you.')],
    [msg('Yours'), msg('Everything you make stays on this device. Back it up from Yours, and your backup opens in the Android app too. Plans can be shared with a group by a link, with no accounts.')],
  ];
  let i = $state(0);
  let box: HTMLDivElement | undefined = $state();
  $effect(() => {
    box?.focus();
  });
</script>

<div class="back" role="presentation"></div>
<div class="tour" role="dialog" aria-modal="true" aria-labelledby="tour-t" bind:this={box} tabindex="-1" onkeydown={(e) => e.key === 'Escape' && done()}>
  <p class="count">{t('{n} of {all}', { n: i + 1, all: STEPS.length })}</p>
  <h2 id="tour-t">{t(STEPS[i][0])}</h2>
  <p>{t(STEPS[i][1])}</p>
  {#if i === 0}<div class="langs"><LanguagePicker /></div>{/if}
  <div class="line">
    <button onclick={done}>{i === STEPS.length - 1 ? t('Close') : t('Skip the tour')}</button>
    {#if i > 0}<button onclick={() => i--}>{t('Back')}</button>{/if}
    {#if i < STEPS.length - 1}<button class="go" onclick={() => i++}>{t('Next')}</button>{:else}<button class="go" onclick={done}>{t('Start reading')}</button>{/if}
  </div>
</div>

<style>
  .langs {
    margin: 0 0 var(--space-4);
  }
  .back { position: fixed; inset: 0; background: rgb(0 0 0 / 0.6); z-index: 90; }
  .tour { position: fixed; z-index: 91; left: 50%; bottom: 14vh; translate: -50% 0; width: min(92vw, 460px); padding: var(--space-5); border-radius: var(--radius); background: var(--surface); border: 1px solid var(--line); color: var(--text); outline: none; }
  h2 { font-family: var(--heading-font), serif; margin: var(--space-1) 0 var(--space-2); }
  .count { margin: 0; color: var(--muted); font-size: 0.85rem; }
  p { line-height: 1.5; }
  .line { display: flex; flex-wrap: wrap; gap: var(--space-2); justify-content: flex-end; }
  button { min-height: 44px; padding: 0 var(--space-4); border-radius: 999px; border: 1px solid var(--line); background: none; color: var(--text); font: inherit; cursor: pointer; }
  .go { background: var(--accent); border-color: var(--accent); color: var(--base); font-weight: 600; }
</style>
