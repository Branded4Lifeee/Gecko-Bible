<script lang="ts">
  import { t } from './i18n/index.svelte';
  import { settings } from './settings.svelte';
  // Highlight, bookmark, note and learn one verse. Every change is saved at
  // once; a note is saved a moment after typing stops, and on leaving.
  import { onDestroy } from 'svelte';
  import { getMark, saveMark, NO_MARK, learn, forget, isLearning, lists, createList, addItem, type Mark } from './user/store';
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
  let panel: 'list' | 'reflect' | null = $state(null);
  let myLists: { id: number; name: string; size: number }[] = $state([]);
  let newList = $state('');
  let added = $state('');
  const QUESTIONS = $derived([t('What does this say about God?'), t('What does it say about people?'), t('What will I do about it?')]);
  let answers = $state(['', '', '']);
  const canShare = typeof navigator !== 'undefined' && 'share' in navigator;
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

  async function openLists() {
    panel = panel === 'list' ? null : 'list';
    added = '';
    if (panel) myLists = await lists();
  }

  async function addTo(id: number, name: string) {
    await saving(addItem(id, book, chapter, verse));
    added = name;
    myLists = await lists();
  }

  async function addToNew() {
    const name = newList.trim();
    if (!name) return;
    const id = await createList(name);
    newList = '';
    await addTo(id, name);
  }

  // Three questions, written into the verse's note under the date (the app's Reflect).
  function reflect() {
    const d = new Date();
    const date = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
    const lines = QUESTIONS.map((q, i) => (answers[i].trim() ? `${q} ${answers[i].trim()}` : '')).filter(Boolean);
    if (lines.length) {
      const written = `Reflection, ${date}\n${lines.join('\n')}`;
      const kept = mark.note.trim();
      store({ ...mark, note: kept ? `${kept}\n\n${written}` : written });
      noteOpen = true;
    }
    answers = ['', '', ''];
    panel = null;
  }

  async function share() {
    try {
      await navigator.share({ text: `${text}\n— ${title}` });
    } catch {}
  }

  let drawing = $state(false);
  async function picture() {
    drawing = true;
    try {
      const { versePicture, sharePicture } = await import('./picture');
      await sharePicture(await versePicture(text, title, settings.theme), title.replace(/\W+/g, '-').toLowerCase());
    } catch (e) {
      console.error('picture', e);
    }
    drawing = false;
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
    <button class="close" onclick={() => { flush(); onclose(); }} aria-label={t('Close')}>×</button>
  </header>
  {#if ready}
    <div class="row">
      <button class="tool study" onclick={() => { flush(); onstudy(); }}><span aria-hidden="true">✦</span> {t('Study')}</button>
      <div class="colours" role="group" aria-label={t('Highlight')}>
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
        <span aria-hidden="true">{mark.bookmarked ? '★' : '☆'}</span> {t('Bookmark')}
      </button>
      <button class="tool" class:on={noteOpen} aria-expanded={noteOpen} onclick={() => (noteOpen = !noteOpen)}>
        <span aria-hidden="true">✎</span> {t('Note')}
      </button>
      <button class="tool" class:on={learning} aria-pressed={learning} onclick={toggleLearn}>
        <span aria-hidden="true">♡</span> {t('Learn')}
      </button>
      <button class="tool" class:on={panel === 'list'} aria-expanded={panel === 'list'} onclick={openLists}><span aria-hidden="true">≡</span> {t('List')}</button>
      <button class="tool" class:on={panel === 'reflect'} aria-expanded={panel === 'reflect'} onclick={() => (panel = panel === 'reflect' ? null : 'reflect')}><span aria-hidden="true">✧</span> {t('Reflect')}</button>
      <button class="tool" onclick={copy}><span aria-hidden="true">⧉</span> {copied ? 'Copied' : 'Copy'}</button>
      <button class="tool" disabled={drawing} onclick={picture}><span aria-hidden="true">▣</span> {drawing ? 'Drawing…' : 'Picture'}</button>
      {#if canShare}<button class="tool" onclick={share}><span aria-hidden="true">↗</span> {t('Share')}</button>{/if}
    </div>
    {#if panel === 'list'}
      <div class="panel">
        {#if added}<p class="done" role="status">Added to {added}.</p>{/if}
        {#each myLists as l (l.id)}
          <button class="pick" onclick={() => addTo(l.id, l.name)}>{l.name} <small>{l.size}</small></button>
        {/each}
        <form class="new" onsubmit={(e) => { e.preventDefault(); void addToNew(); }}>
          <input bind:value={newList} placeholder={t('New list')} aria-label={t('New list name')} />
          <button type="submit" disabled={!newList.trim()}>{t('Add')}</button>
        </form>
      </div>
    {:else if panel === 'reflect'}
      <div class="panel">
        {#each QUESTIONS as q, i}
          <label class="q">{q}<textarea rows="2" bind:value={answers[i]}></textarea></label>
        {/each}
        <div class="actions">
          <button onclick={() => (panel = null)}>{t('Cancel')}</button>
          <button class="primary" onclick={reflect}>{t('Add to my note')}</button>
        </div>
      </div>
    {/if}
    {#if noteOpen}
      <textarea
        placeholder={t('Write a note on this verse')}
        value={mark.note}
        oninput={(e) => typed(e.currentTarget.value)}
        onblur={flush}
        rows="3"
        aria-label="Note on {title}"
      ></textarea>
      <input
        class="folder"
        placeholder={t('Folder (optional)')}
        value={mark.folder}
        oninput={(e) => typed(mark.note, e.currentTarget.value)}
        onblur={flush}
        aria-label={t('Folder')}
      />
    {/if}
  {/if}
</section>

<style>
  .panel { display: grid; gap: var(--space-2); margin-top: var(--space-3); max-height: 40vh; overflow-y: auto; }
  .pick { display: flex; justify-content: space-between; align-items: center; min-height: 44px; padding: 0 var(--space-3); border-radius: 12px; border: 1px solid var(--line); background: none; color: var(--text); font: inherit; cursor: pointer; text-align: left; }
  .pick small { color: var(--muted); }
  .new { display: flex; gap: var(--space-2); }
  .new input { flex: 1; min-height: 44px; padding: 0 var(--space-3); border-radius: 12px; border: 1px solid var(--line); background: var(--surface); color: var(--text); font: inherit; }
  .new button, .actions button { min-height: 44px; padding: 0 var(--space-4); border-radius: 999px; border: 1px solid var(--line); background: none; color: var(--text); font: inherit; cursor: pointer; }
  .actions { display: flex; justify-content: flex-end; gap: var(--space-2); }
  .actions .primary { background: var(--accent); border-color: var(--accent); color: var(--base); font-weight: 600; }
  .q { display: grid; gap: var(--space-1); font-size: 0.9rem; color: var(--muted); }
  .q textarea { font: inherit; color: var(--text); background: var(--surface); border: 1px solid var(--line); border-radius: 12px; padding: var(--space-2) var(--space-3); resize: vertical; }
  .done { color: var(--accent); margin: 0; }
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
