<script lang="ts">
  // The Library tab (lib/library/library_screen.dart): the story books, every
  // book by section with the canons that hold it, the timeline and your shelf.
  import { load, type Book } from '../data';
  import { at } from '../base';
  import type { Place } from '../settings.svelte';
  import { SECTION_NOTES, DATE_NOTE, acceptance } from '../sections';
  import { onChange } from '../user/store';
  import AddToList from '../AddToList.svelte';
  import { chaptersSeen } from '../seen';

  let { books, go, open }: { books: Book[]; go: (p: Place) => void; open: (view: string, key?: string | null) => void } = $props();
  type StoryBook = { number: number; title: string; first: number; last: number };
  let storyBooks: StoryBook[] = $state([]);
  load<{ books: StoryBook[] }>('stories.json').then((s) => (storyBooks = s.books), () => {});

  const CANONS: [string, string][] = [['J', 'Jewish'], ['P', 'Protestant'], ['C', 'Catholic'], ['O', 'Orthodox'], ['E', 'Ethiopian']];
  let canon: string | null = $state(null);
  const lit = $derived(canon ? books.filter((b) => b.canons.includes(canon!)).length : books.length);
  const sections = $derived([...new Set(books.map((b) => b.section))]);
  let openBook: number | null = $state(null);
  let seen: Set<string> = $state(new Set());
  const refresh = () => chaptersSeen(books).then((s) => (seen = s));
  void refresh();
  $effect(() => onChange((w) => (w === 'read' || w === 'kv') && void refresh()));
  const readIn = (b: Book) => Array.from({ length: b.chapters }, (_, i) => i + 1).filter((c) => seen.has(`${b.id}.${c}`)).length;
  let adding = $state(false);
</script>

<div class="pg">
  <h1>Library</h1>

  {#if storyBooks.length}
    <h2>Story books</h2>
    <div class="covers">
      {#each storyBooks as sb, i (sb.number)}
        <button class="cover" style="--i: {i}" onclick={() => open('stories', String(sb.number))}>
          <img src={at(`data/stories/book-${sb.number}.webp`)} alt="" loading="lazy" />
          <strong>{sb.title}</strong>
          <span>{sb.last - sb.first + 1} stories</span>
        </button>
      {/each}
    </div>
  {/if}

  <h2>Every book</h2>
  <p class="count">{canon ? `${lit} of ${books.length} in the ${CANONS.find(([l]) => l === canon)?.[1]} canon` : `${books.length} books`}</p>
  <div class="chips" role="radiogroup" aria-label="Canon">
    <button role="radio" aria-checked={canon === null} class:on={canon === null} onclick={() => (canon = null)}>All</button>
    {#each CANONS as [letter, title]}
      <button role="radio" aria-checked={canon === letter} class:on={canon === letter} onclick={() => (canon = letter)}>{title}</button>
    {/each}
  </div>
  <button class="row" onclick={() => open('timeline')}><strong>See them on a timeline</strong><span>{DATE_NOTE}</span></button>
  <button class="row" onclick={() => open('shelf')}><strong>Your bookshelf</strong><span>How far you have read in each book</span></button>

  {#each sections as section}
    <h2>{section}</h2>
    <p class="quiet">{SECTION_NOTES[section] ?? ''}</p>
    {#each books.filter((b) => b.section === section) as b (b.id)}
      {@const read = readIn(b)}
      <button class="row book" class:dim={canon && !b.canons.includes(canon)} aria-expanded={openBook === b.id} onclick={() => ((openBook = openBook === b.id ? null : b.id), (adding = false))}>
        <strong>{b.name}</strong>
        <span>{b.date}{read ? ` · ${read === b.chapters ? 'All read' : `${read} of ${b.chapters} read`}` : ''}</span>
      </button>
      {#if openBook === b.id}
        <div class="details">
          {#if b.intro}<p class="text">{b.intro}</p>{/if}
          <p class="quiet">{acceptance(b)}</p>
          <div class="chips">
            <button onclick={() => open('guides', b.code)}>Read the book guide</button>
            <button aria-expanded={adding} onclick={() => (adding = !adding)}>Add book to a list</button>
          </div>
          {#if adding}<AddToList book={b.id} />{/if}
          <div class="chapters" aria-label="Chapters of {b.name}">
            {#each Array.from({ length: b.chapters }, (_, i) => i + 1) as c}
              <button class:read={seen.has(`${b.id}.${c}`)} onclick={() => go({ book: b.id, chapter: c })} aria-label="Chapter {c}{seen.has(`${b.id}.${c}`) ? ', read' : ''}">{c}</button>
            {/each}
          </div>
        </div>
      {/if}
    {/each}
  {/each}
</div>

<style>
  .covers { display: flex; gap: var(--space-3); overflow-x: auto; scroll-snap-type: x mandatory; scroll-padding-inline: var(--space-5); padding-bottom: var(--space-2); margin: 0 calc(-1 * var(--space-5)); padding-inline: var(--space-5); }
  .cover { flex: 0 0 140px; scroll-snap-align: start; display: grid; gap: 2px; padding: 0; border: none; background: none; color: var(--text); font: inherit; text-align: left; cursor: pointer; animation: pg-rise var(--dur-calm) var(--ease-out) both; animation-delay: calc(var(--i) * 50ms); }
  .cover img { width: 140px; aspect-ratio: 3 / 4; object-fit: cover; border-radius: 10px; box-shadow: 0 8px 24px rgb(0 0 0 / 0.35); transition: transform var(--dur-quick) var(--ease-spring); }
  .cover:active img { transform: scale(0.96); }
  .cover strong { font-family: var(--reading-font); font-size: 1rem; line-height: 1.25; margin-top: var(--space-2); }
  .cover span { color: var(--muted); font-size: 0.85rem; }
  .count { color: var(--accent); margin: 0; }
  .book.dim { opacity: 0.4; }
  .details { padding: var(--space-2) 0 var(--space-4); animation: pg-rise var(--dur-calm) var(--ease-out) both; }
  .chapters { display: grid; grid-template-columns: repeat(auto-fill, minmax(44px, 1fr)); gap: 6px; margin-top: var(--space-3); }
  .chapters button { min-height: 44px; border-radius: 10px; border: 1px solid var(--line); background: var(--surface); color: var(--text); font: inherit; cursor: pointer; }
  .chapters button.read { background: var(--accent); border-color: var(--accent); color: var(--base); font-weight: 600; }
</style>
