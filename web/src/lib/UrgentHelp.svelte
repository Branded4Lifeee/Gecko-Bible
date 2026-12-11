<script lang="ts">
  import { t, lang } from './i18n/index.svelte';
  // Shown wherever someone's words suggest they may be in danger, as
  // lib/ui/urgent_help.dart. The line offered follows the country the visit
  // comes from (or else the browser's language), and names it.
  import { helplineFor, helplines, helplineDirectory } from './feelings';

  let { country = null }: { country?: string | null } = $props();
  let others = $state(false);
  const local = $derived(helplineFor(country) ?? helplineFor(navigator.language.split('-')[1]));
  const tel = (n: string) => `tel:${n.replaceAll(' ', '')}`;
  const the = (c: string) => (c.startsWith('United') ? `the ${c}` : c);
</script>

  <section class="urgent" role="alert">
    <p>{t('If you might hurt yourself or you are in danger, please reach a person now. Telling someone near you helps too.')}</p>
    {#if local}
      <p>{t('In {country}:', { country: lang.code === 'en' ? the(local.country) : local.country })} {local.service}</p>
      <a class="call" href={tel(local.number)}>{t('Call {number}', { number: local.number })}</a>
    {/if}
    <p>
      {local ? t('If you are somewhere else, or it does not connect, call your local emergency number.') : t('Call your local emergency number.')}
    </p>
    <button class="link" onclick={() => (others = !others)} aria-expanded={others}>{t('Lines in other countries')}</button>
    {#if others}
      <ul class="lines">
        <li><a href={helplineDirectory} target="_blank" rel="noopener">{t('Another country: findahelpline.com')}</a></li>
        {#each helplines as line}
          <li><a href={tel(line.number)}>{line.country} · {line.number}</a> <small>{line.service}</small></li>
        {/each}
      </ul>
    {/if}
  </section>

<style>
  .urgent {
    margin-top: var(--space-2);
    padding: var(--space-4) var(--space-5);
    border-radius: var(--radius);
    border: 1px solid var(--accent);
    background: color-mix(in srgb, var(--accent) 14%, var(--raised));
    line-height: 1.5;
  }
  .urgent p {
    margin: 0 0 var(--space-3);
  }
  .call {
    display: inline-flex;
    align-items: center;
    min-height: 48px;
    padding: 0 var(--space-5);
    margin-bottom: var(--space-3);
    border-radius: 999px;
    background: var(--accent);
    color: var(--base);
    font-weight: 700;
    text-decoration: none;
  }
  .lines {
    list-style: none;
    padding: 0;
    margin: 0;
    display: grid;
    gap: var(--space-2);
  }
  .lines a {
    color: var(--text);
  }
  .lines small {
    color: var(--muted);
  }
  .link {
    min-height: 44px;
    padding: 0;
    border: none;
    background: none;
    color: var(--accent);
    font: inherit;
    font-weight: 600;
    cursor: pointer;
  }
</style>
