<script lang="ts">
  import { t as tr } from '../i18n/index.svelte';
  // Your bookshelf (lib/library/bookshelf_screen.dart): every book as a spine,
  // taller for longer books, filled from the foot as far as it has been read.
  import type { Book } from '../data';
  import type { Place } from '../settings.svelte';
  import { onChange, markRead, markUnread, chaptersRead } from '../user/store';
  import { saving } from '../user/status.svelte';
  import { chaptersSeen } from '../seen';

  let { books, go }: { books: Book[]; go: (p: Place) => void } = $props();
  let seen: Set<string> = $state(new Set());
  let noted: Set<string> = $state(new Set());
  const refresh = async () => {
    seen = await chaptersSeen(books);
    noted = new Set((await chaptersRead()).keys());
  };
  void refresh();
  $effect(() => onChange((w) => (w === 'read' || w === 'kv') && void refresh()));
  const readIn = (b: Book) => Array.from({ length: b.chapters }, (_, i) => i + 1).filter((c) => seen.has(`${b.id}.${c}`)).length;
  const total = $derived(books.reduce((n, b) => n + b.chapters, 0));
  const read = $derived(books.reduce((n, b) => n + readIn(b), 0));
  const finished = $derived(books.filter((b) => readIn(b) === b.chapters).length);
  const sections = $derived([...new Set(books.map((b) => b.section))]);
  let opened: Book | null = $state(null);
  const range = (b: Book) => Array.from({ length: b.chapters }, (_, i) => i + 1);
  async function all(b: Book, on: boolean) {
    for (const c of range(b)) await saving(on ? markRead(b.id, c) : markUnread(b.id, c));
  }
</script>

<div class="pg">
  <h1>{tr('Your bookshelf')}</h1>
  <p class="big">{read.toLocaleString('en-US')} of {total.toLocaleString('en-US')} chapters read</p>
  <p class="count">{finished === 1 ? `1 book of ${books.length} finished` : `${finished} books of ${books.length} finished`}</p>
  <div class="bar"><span style="width: {total ? (read / total) * 100 : 0}%"></span></div>

  {#each sections as section}
    <h2>{section}</h2>
    <div class="shelf">
      {#each books.filter((b) => b.section === section) as b, i (b.id)}
        {@const f = readIn(b) / b.chapters}
        <button class="spine" class:done={f === 1} style="--h: {112 + Math.min(b.chapters, 50) * 0.8}px; --f: {f}; --i: {i}" onclick={() => (opened = opened?.id === b.id ? null : b)} aria-label="{b.name}, {readIn(b)} of {b.chapters} chapters read" aria-expanded={opened?.id === b.id}>
          <span class="fill"></span>
          <span class="name">{b.name}</span>
        </button>
      {/each}
    </div>
    {#if opened && opened.section === section}
      {@const b = opened}
      <div class="sheet">
        <h3>{b.name}</h3>
        <p class="quiet">{tr('Filled chapters are read. Tap one to open it.')}</p>
        <div class="chapters">
          {#each range(b) as c}
            <button class:read={seen.has(`${b.id}.${c}`)} onclick={() => go({ book: b.id, chapter: c })} aria-label="Chapter {c}, {seen.has(`${b.id}.${c}`) ? 'read' : 'not read'}">{c}</button>
          {/each}
        </div>
        <div class="chips">
          {#if readIn(b) < b.chapters}<button onclick={() => all(b, true)}>{tr('I have read all of it')}</button>{/if}
          {#if range(b).some((c) => noted.has(`${b.id}.${c}`))}<button onclick={() => all(b, false)}>{tr('Clear what is marked')}</button>{/if}
        </div>
      </div>
    {/if}
  {/each}
</div>

<style>
  .big { font-family: var(--reading-font); font-size: 1.4rem; margin: 0; }
  .count { color: var(--accent); margin: var(--space-1) 0 var(--space-2); }
  .bar { height: 4px; border-radius: 2px; background: var(--line); overflow: hidden; }
  .bar span { display: block; height: 100%; background: var(--accent); transition: width var(--dur-calm) var(--ease-out); }
  .shelf { display: flex; flex-wrap: wrap; align-items: flex-end; gap: 14px 4px; }
  .spine { position: relative; width: 32px; height: var(--h); padding: 0; border: none; border-bottom: 5px solid color-mix(in srgb, var(--accent) 55%, transparent); border-radius: 4px 4px 0 0; background: var(--raised); overflow: hidden; cursor: pointer; animation: pg-rise var(--dur-calm) var(--ease-out) both; animation-delay: calc(min(var(--i), 30) * 15ms); transition: transform var(--dur-quick) var(--ease-spring); }
  .spine:hover { transform: translateY(-4px); }
  .fill { position: absolute; left: 0; right: 0; bottom: 0; height: calc(var(--f) * 100%); background: color-mix(in srgb, var(--accent) 45%, transparent); transition: height var(--dur-calm) var(--ease-out); }
  .done .fill { background: var(--accent); }
  .name { position: absolute; inset: 6px 0; writing-mode: vertical-rl; transform: rotate(180deg); font-family: var(--reading-font); font-size: 0.78rem; color: var(--text); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; display: flex; align-items: center; justify-content: flex-end; }
  .done .name { color: var(--base); }
  .sheet { margin-top: var(--space-3); padding: var(--space-4); border: 1px solid var(--line); border-radius: var(--radius); background: var(--surface); animation: pg-rise var(--dur-calm) var(--ease-out) both; }
  .sheet h3 { font-family: var(--reading-font); font-size: 1.4rem; margin: 0; }
  .chapters { display: grid; grid-template-columns: repeat(auto-fill, minmax(44px, 1fr)); gap: 6px; margin: var(--space-3) 0; }
  .chapters button { min-height: 44px; border-radius: 10px; border: 1px solid var(--line); background: var(--base); color: var(--text); font: inherit; cursor: pointer; }
  .chapters button.read { background: var(--accent); border-color: var(--accent); color: var(--base); font-weight: 600; }
</style>
