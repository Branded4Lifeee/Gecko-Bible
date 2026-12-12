<script lang="ts">
  // The page a /s/<id> link opens: it fetches what was shared and opens it in
  // its place. Anything after the # (a reading code) is passed along.
  import { t } from './i18n/index.svelte';
  import type { Book } from './data';
  import { href } from './route.svelte';
  import { fetchShare, type Share } from './shares';
  import { follow, readBody, getStudy, stepName } from './studies';

  let { id, books, openStudy }: { id: string; books: Book[]; openStudy: (id: string) => void } = $props();
  let following = $state(false);
  let busy = $state(false);
  const preview = $derived.by(() => {
    if (share?.kind !== 'study') return null;
    try {
      return readBody(books, share.body);
    } catch {
      return null;
    }
  });
  async function take() {
    if (!share) return;
    busy = true;
    const s = await follow(books, share);
    busy = false;
    openStudy(s.id);
  }
  let share: Share | null = $state(null);
  let problem = $state('');

  $effect(() => {
    const want = id;
    share = null;
    problem = '';
    fetchShare(want).then(
      (s) => {
        if (want !== id) return;
        share = s;
        if (s.kind === 'study') void getStudy(`f-${s.id}`).then((had) => (following = !!had));
        if (s.kind === 'friend') {
          const b = s.body as { book: number; chapter: number };
          location.replace(href({ book: b.book, chapter: b.chapter }, books) + location.hash);
        }
      },
      (e) => (problem = e instanceof Error ? t(e.message) : t('Could not open the link. Check the connection and try again.')),
    );
  });
</script>

<div class="pg">
  {#if problem}
    <h1>{t('Shared with you')}</h1>
    <p class="quiet" role="alert">{problem}</p>
  {:else if share && share.kind === 'study' && preview}
    <h1>{share.title}</h1>
    {#if preview.intro}<p class="intro">{preview.intro}</p>{/if}
    <p class="quiet">{t('A study of {n} passages, each with a note, to follow one at a time.', { n: preview.steps.length })}</p>
    <ol class="peek">
      {#each preview.steps.slice(0, 6) as s}<li>{stepName(books, s)}</li>{/each}
      {#if preview.steps.length > 6}<li class="quiet">…</li>{/if}
    </ol>
    <button class="go" disabled={busy || !preview.steps.length} onclick={take}>{following ? t('Open the study') : t('Follow this study')}</button>
    <p class="quiet small">{t('Following keeps a copy on this device, with your place in it. Nothing about you is sent to the person who shared it.')}</p>
  {:else if share && share.kind !== 'friend'}
    <h1>{share.title}</h1>
    <p class="quiet">{t('This version of the site cannot open this kind of link yet. Reload the page to get the newest version.')}</p>
  {:else}
    <p class="quiet">{t('Opening…')}</p>
  {/if}
</div>

<style>
  .intro { font-style: italic; color: var(--muted); }
  .peek { color: var(--text); padding-left: 1.2em; }
  .small { font-size: 0.88rem; }
  .go { min-height: 48px; padding: 0 var(--space-5); border-radius: 999px; border: none; background: var(--accent); color: var(--base); font: inherit; font-weight: 600; cursor: pointer; margin-top: var(--space-3); }
</style>
