<script lang="ts">
  import Sheet from './Sheet.svelte';
  import type { Book } from './data';
  import type { Place } from './settings.svelte';
  import { t } from './i18n/index.svelte';

  let {
    open = $bindable(false),
    books,
    current,
    go,
  }: { open: boolean; books: Book[]; current: Place; go: (p: Place) => void } = $props();

  let filter = $state('');
  let picked: Book | null = $state(null);

  $effect(() => {
    if (open) {
      filter = '';
      picked = null;
    }
  });

  const sections = $derived.by(() => {
    const q = filter.trim().toLowerCase();
    const groups = new Map<string, Book[]>();
    for (const b of books) {
      if (q && !b.name.toLowerCase().includes(q) && !b.code.toLowerCase().startsWith(q)) continue;
      const list = groups.get(b.section) ?? [];
      list.push(b);
      groups.set(b.section, list);
    }
    return [...groups];
  });

  function choose(book: Book) {
    if (book.chapters === 1) {
      go({ book: book.id, chapter: 1 });
      open = false;
    } else picked = book;
  }
</script>

<Sheet bind:open label={t('Choose a book')}>
  {#if picked}
    {@const book = picked}
    <div class="head">
      <button class="back" onclick={() => (picked = null)} aria-label={t('Back to the books')}>‹</button>
      <h2>{book.name}</h2>
    </div>
    <div class="grid">
      {#each { length: book.chapters } as _, i}
        <button
          class:on={current.book === book.id && current.chapter === i + 1}
          onclick={() => {
            go({ book: book.id, chapter: i + 1 });
            open = false;
          }}>{i + 1}</button
        >
      {/each}
    </div>
  {:else}
    <input class="filter" type="search" placeholder={t('Find a book')} bind:value={filter} aria-label={t('Find a book')} />
    {#each sections as [section, list] (section)}
      <h3>{t(section)}</h3>
      <ul>
        {#each list as book (book.id)}
          <li>
            <button class:on={current.book === book.id} onclick={() => choose(book)}>
              {book.name}
              <span>{book.chapters}</span>
            </button>
          </li>
        {/each}
      </ul>
    {:else}
      <p class="none">{t('No book by that name.')}</p>
    {/each}
  {/if}
</Sheet>

<style>
  .head {
    display: flex;
    align-items: center;
    gap: var(--space-2);
    margin-bottom: var(--space-4);
  }
  h2 {
    font-family: var(--heading-font), serif;
    margin: 0;
    font-size: 1.4rem;
  }
  h3 {
    font-size: 0.8rem;
    letter-spacing: 0.08em;
    text-transform: uppercase;
    color: var(--accent);
    margin: var(--space-5) 0 var(--space-2);
  }
  .back {
    width: 44px;
    height: 44px;
    border-radius: 50%;
    border: 1px solid var(--line);
    background: none;
    color: var(--text);
    font-size: 1.6rem;
    line-height: 1;
    cursor: pointer;
  }
  .filter {
    width: 100%;
    min-height: 48px;
    border-radius: 12px;
    border: 1px solid var(--line);
    background: var(--surface);
    color: var(--text);
    padding: 0 var(--space-4);
    font: inherit;
  }
  ul {
    list-style: none;
    margin: 0;
    padding: 0;
    display: grid;
    grid-template-columns: repeat(auto-fill, minmax(160px, 1fr));
    gap: var(--space-1);
  }
  ul button {
    width: 100%;
    min-height: 44px;
    display: flex;
    justify-content: space-between;
    align-items: center;
    gap: var(--space-2);
    padding: var(--space-2) var(--space-3);
    border-radius: 10px;
    border: none;
    background: none;
    color: var(--text);
    font: inherit;
    text-align: left;
    cursor: pointer;
  }
  ul button span {
    color: var(--muted);
    font-size: 0.8rem;
  }
  ul button:hover,
  .grid button:hover {
    background: var(--surface);
  }
  .on {
    color: var(--accent) !important;
    font-weight: 600;
  }
  .grid {
    display: grid;
    grid-template-columns: repeat(auto-fill, minmax(52px, 1fr));
    gap: var(--space-2);
  }
  .grid button {
    min-height: 48px;
    border-radius: 12px;
    border: 1px solid var(--line);
    background: none;
    color: var(--text);
    font: inherit;
    cursor: pointer;
    transition: transform var(--dur-quick) var(--ease-spring);
  }
  .grid button:active {
    transform: scale(0.9);
  }
  .grid button.on {
    border-color: var(--accent);
  }
  .none {
    color: var(--muted);
  }
</style>
