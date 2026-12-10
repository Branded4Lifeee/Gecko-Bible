<script lang="ts">
  import Aurora from './lib/Aurora.svelte';
  import Reader from './lib/Reader.svelte';
  import BookSheet from './lib/BookSheet.svelte';
  import DisplaySheet from './lib/DisplaySheet.svelte';
  import { themes } from './lib/themes';
  import { books as loadBooks, type Book } from './lib/data';
  import { settings, persistSettings, type Place } from './lib/settings.svelte';
  import { parse, href } from './lib/route.svelte';

  persistSettings();

  let books: Book[] = $state([]);
  let place: Place = $state({ ...settings.place });
  let held: string[] = $state([]);
  let pickBook = $state(false);
  let display = $state(false);
  let failed = $state(false);

  const t = $derived(themes[settings.theme]);
  const book = $derived(books.find((b) => b.id === place.book));

  // Colours from the chosen look.
  $effect(() => {
    const root = document.documentElement;
    root.dataset.theme = settings.theme;
    for (const [k, v] of Object.entries(t)) {
      if (typeof v === 'string' && k !== 'label') root.style.setProperty(`--${k === 'headingFont' ? 'heading-font' : k}`, v);
    }
    root.style.colorScheme = t.dark ? 'dark' : 'light';
    document.querySelector('meta[name="theme-color"]')?.setAttribute('content', t.base);
  });

  // Keep the address, the title and the saved place in step with the chapter.
  $effect(() => {
    if (!books.length || !book) return;
    const url = href(place, books);
    if (location.pathname !== url) history.replaceState(null, '', url);
    document.title = `${book.name}${book.chapters > 1 ? ' ' + place.chapter : ''} · Branded 4 Life`;
    settings.place = { ...place };
  });

  loadBooks()
    .then((b) => {
      books = b;
      const fromUrl = parse(location.pathname, b);
      if (fromUrl) place = fromUrl;
      else if (!b.some((x) => x.id === place.book && place.chapter <= x.chapters)) place = { book: 1, chapter: 1 };
    })
    .catch(() => (failed = true));

  fetch('/api/region')
    .then((r) => (r.ok ? r.json() : null))
    .then((r) => {
      if (r && Array.isArray(r.held)) held = r.held;
    })
    .catch(() => {});

  function go(p: Place, from?: 'next' | 'prev' | 'pick') {
    if (from === 'pick') document.documentElement.dataset.move = 'pick';
    if (p.book === place.book && p.chapter === place.chapter) return;
    history.pushState(null, '', href(p, books));
    place = p;
  }
</script>

<svelte:window
  onpopstate={() => {
    const p = parse(location.pathname, books);
    if (p) {
      document.documentElement.dataset.move = 'pick';
      place = p;
    }
  }}
/>

<Aurora base={t.base} glow={t.glow} />

<header class="bar">
  <a class="mark" href="/" aria-label="Branded 4 Life Study Bible">
    <img src="/brand/mark.webp" alt="" width="34" height="34" />
  </a>
  <button class="place" onclick={() => (pickBook = true)} disabled={!books.length} aria-haspopup="dialog">
    {#if book}
      {book.name}{book.chapters > 1 ? ` ${place.chapter}` : ''}
    {:else}
      Branded 4 Life
    {/if}
    <span aria-hidden="true">▾</span>
  </button>
  <button class="aa" onclick={() => (display = true)} aria-label="Reading display" aria-haspopup="dialog">Aa</button>
</header>

<main>
  {#if failed}
    <p class="failed">The books could not be loaded. Check the connection and reload the page.</p>
  {:else if books.length}
    <Reader {books} {place} {go} {held} />
  {/if}
</main>

{#if books.length}
  <BookSheet bind:open={pickBook} {books} current={place} go={(p) => go(p, 'pick')} />
{/if}
<DisplaySheet bind:open={display} {held} />

<style>
  .bar {
    position: sticky;
    top: 0;
    z-index: 10;
    display: grid;
    grid-template-columns: 48px 1fr 48px;
    align-items: center;
    gap: var(--space-2);
    padding: max(var(--space-2), env(safe-area-inset-top)) var(--space-3) var(--space-2);
    background: color-mix(in srgb, var(--base) 72%, transparent);
    backdrop-filter: blur(16px) saturate(1.3);
    -webkit-backdrop-filter: blur(16px) saturate(1.3);
    border-bottom: 1px solid color-mix(in srgb, var(--line) 60%, transparent);
    view-transition-name: bar;
  }
  .mark {
    display: grid;
    place-items: center;
    width: 44px;
    height: 44px;
  }
  .mark img {
    filter: drop-shadow(0 2px 10px color-mix(in srgb, var(--glow) 40%, transparent));
  }
  .place {
    justify-self: center;
    min-height: 44px;
    padding: 0 var(--space-4);
    border-radius: 999px;
    border: 1px solid transparent;
    background: none;
    color: var(--text);
    font-family: var(--heading-font), serif;
    font-size: 1.1rem;
    font-weight: 600;
    cursor: pointer;
    transition: border-color var(--dur-quick), background-color var(--dur-quick);
  }
  .place:hover {
    border-color: var(--line);
    background: var(--raised);
  }
  .place span {
    font-size: 0.7em;
    color: var(--accent);
    margin-left: 0.3em;
  }
  .aa {
    width: 44px;
    height: 44px;
    border-radius: 50%;
    border: 1px solid var(--line);
    background: none;
    color: var(--text);
    font-family: Spectral, serif;
    font-size: 1.05rem;
    cursor: pointer;
  }
  .failed {
    text-align: center;
    color: var(--muted);
    padding: var(--space-7) var(--space-5);
  }
</style>
