<script lang="ts">
  import { t as tr } from '../i18n/index.svelte';
  // Story books (lib/stories/stories_screen.dart): unfoldingWord Open Bible
  // Stories, a picture and its words at a time, read aloud if asked.
  import { onDestroy } from 'svelte';
  import { load, type Book } from '../data';
  import { at } from '../base';
  import type { Place } from '../settings.svelte';
  import { say, hush, canSpeak } from '../speech';

  let { books, go, opened = null, onopen }: { books: Book[]; go: (p: Place) => void; opened?: string | null; onopen: (k: string | null) => void } = $props();
  type Story = { id: string; title: string; from: string; frames: string[] };
  type Data = { books: { number: number; title: string; first: number; last: number }[]; stories: Story[]; pictures: { stories: boolean } };
  let data: Data | null = $state(null);
  const d = () => data as Data | null;
  load<Data>('stories.json').then((x) => (data = x));

  // "3" is a story book; "s12" is story 12.
  const book = $derived(opened && !opened.startsWith('s') ? (d()?.books.find((b) => String(b.number) === opened) ?? null) : null);
  const storyIndex = $derived(opened?.startsWith('s') ? Number(opened.slice(1)) - 1 : -1);
  const story = $derived(storyIndex >= 0 ? (d()?.stories[storyIndex] ?? null) : null);
  const bookOf = (i: number) => d()?.books.find((b) => i + 1 >= b.first && i + 1 <= b.last) ?? null;

  let page = $state(0);
  let reading = $state(false);
  let turn = 0;
  $effect(() => {
    void storyIndex;
    page = 0;
    stop();
  });
  function stop() {
    reading = false;
    turn++;
    hush();
  }
  onDestroy(stop);
  async function readToMe() {
    if (!story) return;
    if (reading) return stop();
    reading = true;
    const mine = ++turn;
    if (page >= story.frames.length) page = 0;
    while (turn === mine && page < story.frames.length) {
      await say(story.frames[page]);
      if (turn !== mine) return;
      page++;
    }
    reading = false;
  }
  function firstPassage(from: string): Place | null {
    const named = from.slice(from.indexOf(':') + 1).trim();
    const m = /^((?:[123] )?[A-Za-z]+(?: of [A-Za-z]+)?) (\d+)(?::(\d+))?/.exec(named);
    if (!m) return null;
    const name = m[1] === 'Psalm' ? 'Psalms' : m[1];
    const b = books.find((x) => x.name === name);
    const chapter = Number(m[2]);
    if (!b || chapter < 1 || chapter > b.chapters) return null;
    return m[3] ? { book: b.id, chapter, verse: Number(m[3]) } : { book: b.id, chapter };
  }
  const picture = (s: Story, p: number) => (d()?.pictures.stories ? at(`data/pictures/stories/${s.id}/${p + 1}.webp`) : at(`data/stories/story-${s.id}.webp`));
  function key(e: KeyboardEvent) {
    if (!story) return;
    if (e.key === 'ArrowRight') page = Math.min(page + 1, story.frames.length);
    if (e.key === 'ArrowLeft') page = Math.max(page - 1, 0);
  }
  let startX = 0;
</script>

<svelte:window onkeydown={key} />

<div class="pg">
  {#if story}
    {@const frames = story.frames.length}
    {@const sb = bookOf(storyIndex)}
    <button class="back" onclick={() => (stop(), onopen(sb ? String(sb.number) : null))}>‹ {sb?.title ?? tr('Story books')}</button>
    <h1>{story.title}</h1>
    <div class="stage" role="group" aria-label={tr('Page {n}', { n: page + 1 })} ontouchstart={(e) => (startX = e.touches[0].clientX)} ontouchend={(e) => { const dx = e.changedTouches[0].clientX - startX; if (Math.abs(dx) > 50) page = Math.max(0, Math.min(frames, page + (dx < 0 ? 1 : -1))); }}>
      {#key page}
        {#if page < frames}
          <figure class="frame">
            <img src={picture(story, page)} alt="" />
            <figcaption>{story.frames[page]}</figcaption>
          </figure>
        {:else}
          {@const p = firstPassage(story.from)}
          {@const next = d()?.stories[storyIndex + 1]}
          <div class="end">
            <p class="the-end">{tr('The end')}</p>
            <p>{story.from}</p>
            <div class="chips">
              {#if p}<button class="on" onclick={() => (stop(), go(p))}>{tr('Read it in the Bible')}</button>{/if}
              {#if next}<button onclick={() => onopen(`s${storyIndex + 2}`)}>{tr('Next: {title}', { title: next.title })}</button>{/if}
            </div>
          </div>
        {/if}
      {/key}
    </div>
    <div class="controls">
      <button class="round" aria-label={tr('Page back')} disabled={page === 0} onclick={() => (stop(), (page = Math.max(0, page - 1)))}>‹</button>
      <div class="mid">
        {#if canSpeak}<button class="read" onclick={readToMe}>{reading ? tr('Stop') : tr('Read to me')}</button>{/if}
        <span>{page >= frames ? tr('The end') : tr('Page {n} of {all}', { n: page + 1, all: frames })}</span>
      </div>
      <button class="round" aria-label={tr('Next page')} disabled={page >= frames} onclick={() => (stop(), (page = Math.min(frames, page + 1)))}>›</button>
    </div>
    <p class="credit">unfoldingWord® Open Bible Stories, openbiblestories.org, CC BY-SA 4.0. Pictures © Sweet Publishing, sweetpublishing.com, CC BY-SA 3.0.</p>
  {:else if book}
    <button class="back" onclick={() => onopen(null)}>‹ {tr('Story books')}</button>
    <img class="hero" src={at(`data/stories/book-${book.number}.webp`)} alt="" />
    <h1>{book.title}</h1>
    {#each (d()?.stories ?? []).slice(book.first - 1, book.last) as s, i (s.id)}
      <button class="row story" style="--i: {i}" onclick={() => onopen(`s${book.first + i}`)}>
        <img src={at(`data/stories/story-${s.id}.webp`)} alt="" loading="lazy" />
        <div><strong>{s.title}</strong><span>{s.frames.length} pages</span></div>
      </button>
    {/each}
  {:else}
    <h1>{tr('Story books')}</h1>
    <p class="intro">{tr('Fifty stories from the whole Bible, a picture and a few words at a time.')}</p>
    <div class="grid">
      {#each d()?.books ?? [] as b, i (b.number)}
        <button class="cover" style="--i: {i}" onclick={() => onopen(String(b.number))}>
          <img src={at(`data/stories/book-${b.number}.webp`)} alt="" loading="lazy" />
          <strong>{b.title}</strong>
          <span>{b.last - b.first + 1} stories</span>
        </button>
      {/each}
    </div>
  {/if}
</div>

<style>
  .stage { position: relative; min-height: 50vh; touch-action: pan-y; }
  .frame { margin: 0; animation: turn var(--dur-calm) var(--ease-out) both; }
  @keyframes turn { from { opacity: 0; transform: translateX(24px) scale(0.98); } }
  .frame img { width: 100%; aspect-ratio: 16 / 9; object-fit: cover; border-radius: var(--radius); box-shadow: 0 12px 40px rgb(0 0 0 / 0.35); background: var(--surface); }
  figcaption { font-family: var(--reading-font); font-size: 1.25rem; line-height: 1.55; margin-top: var(--space-4); }
  .end { text-align: center; padding: var(--space-6) 0; animation: turn var(--dur-calm) var(--ease-out) both; }
  .the-end { font-family: var(--reading-font); font-size: 2rem; margin: 0 0 var(--space-2); }
  .end .chips { justify-content: center; }
  .controls { display: flex; align-items: center; gap: var(--space-3); margin-top: var(--space-4); }
  .round { width: 52px; height: 52px; border-radius: 50%; border: 1px solid var(--line); background: var(--surface); color: var(--text); font-size: 1.6rem; cursor: pointer; }
  .round:disabled { opacity: 0.35; }
  .mid { flex: 1; display: grid; justify-items: center; gap: var(--space-1); color: var(--muted); }
  .read { min-height: 44px; padding: 0 var(--space-5); border-radius: 999px; border: none; background: var(--accent); color: var(--base); font: inherit; font-weight: 600; cursor: pointer; }
  .hero { width: 100%; max-height: 280px; object-fit: cover; border-radius: var(--radius); margin-top: var(--space-2); }
  .story { grid-template-columns: 72px 1fr; align-items: center; gap: var(--space-3); }
  .story img { width: 72px; height: 54px; object-fit: cover; border-radius: 8px; }
  .story div { display: grid; }
  .grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(140px, 1fr)); gap: var(--space-4); }
  .cover { display: grid; gap: 2px; padding: 0; border: none; background: none; color: var(--text); font: inherit; text-align: left; cursor: pointer; animation: pg-rise var(--dur-calm) var(--ease-out) both; animation-delay: calc(var(--i) * 50ms); }
  .cover img { width: 100%; aspect-ratio: 3 / 4; object-fit: cover; border-radius: 10px; box-shadow: 0 8px 24px rgb(0 0 0 / 0.35); }
  .cover strong { font-family: var(--reading-font); margin-top: var(--space-2); }
  .cover span { color: var(--muted); font-size: 0.85rem; }
  @media (prefers-reduced-motion: reduce) { .frame, .end { animation: none; } }
</style>
