<script lang="ts">
  // The page a /s/<id> link opens: it fetches what was shared and opens it in
  // its place. Anything after the # (a reading code) is passed along.
  import { t } from './i18n/index.svelte';
  import type { Book } from './data';
  import { href } from './route.svelte';
  import { fetchShare, type Share } from './shares';

  let { id, books }: { id: string; books: Book[] } = $props();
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
  {:else if share && share.kind !== 'friend'}
    <h1>{share.title}</h1>
    <p class="quiet">{t('This version of the site cannot open this kind of link yet. Reload the page to get the newest version.')}</p>
  {:else}
    <p class="quiet">{t('Opening…')}</p>
  {/if}
</div>
