<script lang="ts">
  // Highlight, bookmark, note and learn one verse. Every change is saved at
  // once; a note is saved a moment after typing stops, and on leaving.
  import { onDestroy } from 'svelte';
  import { getMark, saveMark, NO_MARK, learn, forget, isLearning, type Mark } from './user/store';
  import { saving } from './user/status.svelte';

  let {
    book,
    chapter,
    verse,
    title,
    text,
    onclose,
    onstudy,
  }: { book: number; chapter: number; verse: number; title: string; text: string; onclose: () => void; onstudy: () => void } = $props();

  // Highlight colours as in the app (lib/study/mark_bar.dart).
  const HIGHLIGHT_NAMES = ['Yellow', 'Green', 'Blue', 'Pink'];

  let mark: Mark = $state({ ...NO_MARK });
  let learning = $state(false);
  let ready = $state(false);
  let noteOpen = $state(false);
  let copied = $state(false);
  let timer: ReturnType<typeof setTimeout> | null = null;

  $effect(() => {
    const at = [book, chapter, verse] as const;
    ready = false;
    flush();
    Promise.all([getMark(...at), isLearning(...at)]).then(([m, l]) => {
      mark = m;
      learning = l;
      noteOpen = !!m.note;
      ready = true;
    });
  });

  function store(next: Mark) {
    mark = next;
    void saving(saveMark(book, chapter, verse, $state.snapshot(next)));
  }

  function typed(note: string, folder = mark.folder) {
    mark = { ...mark, note, folder };
    if (timer) clearTimeout(timer);
    timer = setTimeout(flush, 300);
  }

  function flush() {
    if (!timer) return;
    clearTimeout(timer);
    timer = null;
    void saving(saveMark(book, chapter, verse, $state.snapshot(mark)));
  }

  onDestroy(flush);

  async function toggleLearn() {
    learning = !learning;
    await saving(learning ? learn(book, chapter, verse) : forget(book, chapter, verse));
  }

  async function copy() {
    try {
      await navigator.clipboard.writeText(`${text}\n${title}`);
      copied = true;
      setTimeout(() => (copied = false), 1600);
    } catch {}
  }
</script>

<svelte:window onpagehide={flush} />
<svelte:document onvisibilitychange={() => document.hidden && flush()} />

<section class="bar" aria-label="Mark {title}">
  <header>
    <strong>{title}</strong>
    <button class="close" onclick={() => { flush(); onclose(); }} aria-label="Close">×</button>
  </header>
  {#if ready}
    <div class="row">
      <button class="tool study" onclick={() => { flush(); onstudy(); }}><span aria-hidden="true">✦</span> Study</button>
      <div class="colours" role="group" aria-label="Highlight">
        {#each HIGHLIGHT_NAMES as name, i}
          <button
            class="dot h{i}"
            class:on={mark.highlight === i}
            aria-label="{name} highlight"
            aria-pressed={mark.highlight === i}
            onclick={() => store({ ...mark, highlight: mark.highlight === i ? null : i })}
          ></button>
        {/each}
      </div>
      <button class="tool" class:on={mark.bookmarked} aria-pressed={mark.bookmarked} onclick={() => store({ ...mark, bookmarked: !mark.bookmarked })}>
        <span aria-hidden="true">{mark.bookmarked ? '★' : '☆'}</span> Bookmark
      </button>
      <button class="tool" class:on={noteOpen} aria-expanded={noteOpen} onclick={() => (noteOpen = !noteOpen)}>
        <span aria-hidden="true">✎</span> Note
      </button>
      <button class="tool" class:on={learning} aria-pressed={learning} onclick={toggleLearn}>
        <span aria-hidden="true">♡</span> Learn
      </button>
      <button class="tool" onclick={copy}><span aria-hidden="true">⧉</span> {copied ? 'Copied' : 'Copy'}</button>
    </div>
    {#if noteOpen}
      <textarea
        placeholder="Write a note on this verse"
        value={mark.note}
        oninput={(e) => typed(e.currentTarget.value)}
        onblur={flush}
        rows="3"
        aria-label="Note on {title}"
      ></textarea>
      <input
        class="folder"
        placeholder="Folder (optional)"
        value={mark.folder}
        oninput={(e) => typed(mark.note, e.currentTarget.value)}
        onblur={flush}
        aria-label="Folder"
      />
    {/if}
  {/if}
</section>

<style>
  .bar {
    position: fixed;
    left: 50%;
    bottom: max(var(--space-3), env(safe-area-inset-bottom));
    transform: translateX(-50%);
    width: min(680px, calc(100vw - 2 * var(--space-3)));
    z-index: 20;
    background: color-mix(in srgb, var(--raised) 92%, transparent);
    backdrop-filter: blur(18px) saturate(1.4);
    -webkit-backdrop-filter: blur(18px) saturate(1.4);
    border: 1px solid var(--line);
    border-radius: 20px;
    padding: var(--space-3) var(--space-4) var(--space-4);
    box-shadow: 0 24px 60px -20px rgb(0 0 0 / 0.6);
    animation: up var(--dur-calm) var(--ease-spring);
  }
  @keyframes up {
    from {
      transform: translate(-50%, 120%);
    }
  }
  header {
    display: flex;
    justify-content: space-between;
    align-items: center;
  }
  header strong {
    font-family: var(--heading-font), serif;
  }
  .close {
    width: 44px;
    height: 44px;
    border: none;
    background: none;
    color: var(--muted);
    font-size: 1.6rem;
    cursor: pointer;
  }
  .row {
    display: flex;
    flex-wrap: wrap;
    gap: var(--space-2);
    align-items: center;
  }
  .colours {
    display: flex;
    gap: var(--space-1);
    margin-right: var(--space-2);
  }
  .dot {
    width: 44px;
    height: 44px;
    border-radius: 50%;
    border: 2px solid transparent;
    cursor: pointer;
    background-clip: content-box;
    padding: 6px;
    transition: transform var(--dur-quick) var(--ease-spring);
  }
  .dot.on {
    border-color: var(--text);
    transform: scale(1.08);
  }
  .dot:active {
    transform: scale(0.88);
  }
  .h0 { background-color: rgb(255 214 0); }
  .h1 { background-color: rgb(102 187 106); }
  .h2 { background-color: rgb(66 165 245); }
  .h3 { background-color: rgb(236 64 122); }
  .tool {
    min-height: 44px;
    padding: 0 var(--space-3);
    border-radius: 999px;
    border: 1px solid var(--line);
    background: var(--surface);
    color: var(--text);
    font: inherit;
    font-size: 0.9rem;
    cursor: pointer;
  }
  .tool.study {
    background: var(--accent);
    border-color: var(--accent);
    color: var(--base);
    font-weight: 600;
  }
  .tool.on {
    border-color: var(--accent);
    color: var(--accent);
  }
  textarea,
  .folder {
    width: 100%;
    margin-top: var(--space-3);
    border-radius: 12px;
    border: 1px solid var(--line);
    background: var(--surface);
    color: var(--text);
    font: 1rem/1.5 var(--reading-font);
    padding: var(--space-3);
    resize: vertical;
  }
  .folder {
    font-family: var(--ui-font);
    min-height: 44px;
    padding: 0 var(--space-3);
  }
</style>
