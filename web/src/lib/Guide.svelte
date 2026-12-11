<script lang="ts">
  import { t as tr } from './i18n/index.svelte';
  // "How are you?": passages for a feeling, as lib/guide/guide_screen.dart.
  // Nothing typed here is saved or sent anywhere.
  import type { Book } from './data';
  import type { Place } from './settings.svelte';
  import { feelings, matchFeelings, needsUrgentHelp, type Feeling } from './feelings';
  import { reference, verseTexts, verseId } from './search';
  import UrgentHelp from './UrgentHelp.svelte';

  let { books, go, country = null }: { books: Book[]; go: (p: Place) => void; country?: string | null } = $props();

  let typed = $state('');
  let chosen: Feeling[] = $state([]);
  let urgent = $state(false);
  let unmatched = $state(false);
  let texts: Map<number, string> = $state(new Map());

  const showsHelp = $derived(urgent || chosen.some((f) => f.name === 'Hopeless'));

  function describe(e: SubmitEvent) {
    e.preventDefault();
    let found = matchFeelings(typed);
    urgent = needsUrgentHelp(typed);
    if (urgent && !found.length) found = [feelings.find((f) => f.name === 'Hopeless')!];
    unmatched = !found.length && !!typed.trim();
    show(found);
  }

  function choose(f: Feeling) {
    urgent = false;
    unmatched = false;
    show([f]);
  }

  function show(found: Feeling[]) {
    chosen = found;
    const ids = found.flatMap((f) => f.references.map(idOf)).filter((x): x is number => x !== null);
    void verseTexts(ids).then((t) => (texts = new Map([...texts, ...t])));
  }

  function idOf(ref: string): number | null {
    const p = reference(ref, books);
    return p ? verseId(p.book, p.chapter, p.verse ?? 1) : null;
  }
</script>

<div class="guide">
  <h1>{tr('How are you?')}</h1>
  <form onsubmit={describe}>
    <input bind:value={typed} type="text" enterkeyhint="search" placeholder={tr('I feel anxious about…')} aria-label={tr('How you feel')} autocomplete="off" />
    <small>{tr('Stays on this device. Not saved.')}</small>
  </form>
  <div class="chips" role="group" aria-label={tr('Feelings')}>
    {#each feelings as f}
      <button class:on={chosen.includes(f)} aria-pressed={chosen.includes(f)} onclick={() => choose(f)}>{f.name}</button>
    {/each}
  </div>

  {#if showsHelp}<UrgentHelp {country} />{/if}
  {#if unmatched}<p class="quiet">{tr('Choose the closest feeling above.')}</p>{/if}

  {#each chosen as f (f.name)}
    <h2>When you feel {f.name.toLowerCase()}</h2>
    {#each f.references as ref}
      {@const p = reference(ref, books)}
      {@const id = idOf(ref)}
      {#if p && id !== null}
        <button class="verse" onclick={() => go(p)}>
          <span class="ref">{ref}</span>
          <span class="text">{texts.get(id) ?? '…'}</span>
        </button>
      {/if}
    {/each}
  {/each}
</div>

<style>
  .guide {
    max-width: 720px;
    margin: 0 auto;
    padding: var(--space-4) var(--space-5) 140px;
  }
  h1 {
    font-family: var(--heading-font), serif;
    font-size: clamp(2.2rem, 9vw, 3.2rem);
    margin: var(--space-4) 0;
  }
  h2 {
    font-family: var(--heading-font), serif;
    font-size: 1.2rem;
    margin: var(--space-6) 0 var(--space-2);
    animation: rise var(--dur-calm) var(--ease-out) both;
  }
  @keyframes rise {
    from {
      opacity: 0;
      transform: translateY(10px);
    }
  }
  form {
    display: grid;
    gap: var(--space-1);
  }
  input {
    min-height: 52px;
    padding: 0 var(--space-5);
    border-radius: 999px;
    border: 1px solid var(--line);
    background: color-mix(in srgb, var(--raised) 90%, transparent);
    color: var(--text);
    font: inherit;
    font-size: 1.05rem;
  }
  input:focus {
    outline: none;
    border-color: var(--accent);
    box-shadow: 0 0 0 3px color-mix(in srgb, var(--accent) 30%, transparent);
  }
  form small,
  .quiet {
    color: var(--muted);
    padding-left: var(--space-5);
  }
  .chips {
    display: flex;
    flex-wrap: wrap;
    gap: var(--space-2);
    margin: var(--space-4) 0;
  }
  .chips button {
    min-height: 44px;
    padding: 0 var(--space-4);
    border-radius: 999px;
    border: 1px solid var(--line);
    background: var(--surface);
    color: var(--text);
    font: inherit;
    cursor: pointer;
  }
  .chips button.on {
    border-color: var(--accent);
    background: var(--accent);
    color: var(--base);
    font-weight: 600;
  }
  .verse {
    display: grid;
    gap: var(--space-1);
    width: 100%;
    padding: var(--space-3) 0;
    border: none;
    border-bottom: 1px solid color-mix(in srgb, var(--line) 50%, transparent);
    background: none;
    color: var(--text);
    font: inherit;
    text-align: left;
    cursor: pointer;
    animation: rise var(--dur-calm) var(--ease-out) both;
  }
  .ref {
    color: var(--accent);
    font-weight: 600;
  }
  .text {
    font-family: Spectral, serif;
    font-size: 1.15rem;
    line-height: 1.5;
  }
  @media (prefers-reduced-motion: reduce) {
    h2,
    .verse {
      animation: none;
    }
  }
</style>
