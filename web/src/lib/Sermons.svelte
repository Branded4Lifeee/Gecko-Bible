<script lang="ts">
  import { t as tr } from './i18n/index.svelte';
  // Sermon notes: typed on this device, with every typed verse opened out under its paragraph.
  import { untrack } from 'svelte';
  import type { Book } from './data';
  import type { Place } from './settings.svelte';
  import { placeName } from './refs';
  import { saving } from './user/status.svelte';
  import { sermons as loadAll, saveSermon, deleteSermon, newId, findRefs, versesOf, paragraphs, sermonSlides, prayFor, type Sermon, type Found, type Slide } from './sermons';

  let { books, go, opened = null, onopen }: { books: Book[]; go: (p: Place) => void; opened?: string | null; onopen: (k: string | null) => void } = $props();

  let all: Sermon[] = $state([]);
  let current: Sermon | null = $state(null);
  let mode: 'write' | 'read' = $state('write');
  let state_ = $state('');
  let timer: ReturnType<typeof setTimeout> | undefined;
  const cur = () => current as Sermon | null;

  async function refresh() {
    all = await loadAll();
  }
  $effect(() => {
    const k = opened;
    untrack(() => {
      mode = 'write';
      state_ = '';
      if (!k) {
        current = null;
        void refresh();
      } else if (k === 'new') {
        current = { id: newId(), title: '', date: new Date().toISOString().slice(0, 10), text: '', at: 0 };
      } else {
        void loadAll().then((l) => (current = l.find((s) => s.id === k) ?? null));
      }
    });
  });

  function changed() {
    state_ = tr('Saving…');
    clearTimeout(timer);
    timer = setTimeout(save, 600);
  }
  async function save() {
    const s = cur();
    if (!s || (!s.title.trim() && !s.text.trim())) return;
    await saving(saveSermon({ ...s, title: s.title.trim() || 'Untitled' }));
    state_ = tr('Saved on this device');
  }
  async function leave() {
    clearTimeout(timer);
    await save();
    onopen(null);
  }
  async function remove() {
    const s = cur();
    if (!s || !confirm(s.title ? tr('Delete “{title}”?', { title: s.title }) : tr('Delete these notes?'))) return;
    clearTimeout(timer);
    await saving(deleteSermon(s.id));
    onopen(null);
  }

  // Reading: paragraphs, each followed by the verses typed in it.
  type Para = { text: string; refs: { f: Found; label: string; verses: { n: string; text: string }[] }[] };
  let paras: Para[] = $state([]);
  async function build() {
    const s = cur();
    if (!s) return;
    const out: Para[] = [];
    for (const text of paragraphs(s.text)) {
      const refs = [];
      const seen = new Set<string>();
      for (const f of findRefs(text, books)) {
        const k = `${f.book}.${f.chapter}.${f.first}.${f.last}`;
        if (seen.has(k)) continue;
        seen.add(k);
        const label = placeName({ book: f.book, chapter: f.chapter, verse: f.first || undefined }, books) + (f.last > f.first ? `–${f.last}` : '');
        refs.push({ f, label, verses: await versesOf(f) });
      }
      out.push({ text, refs });
    }
    paras = out;
  }
  $effect(() => {
    if (mode === 'read') void build();
  });
  const place = (f: Found): Place => ({ book: f.book, chapter: f.chapter, verse: f.first || undefined });

  // Sermon mode: the notes on a TV or projector, a point and then its verses.
  let slides: Slide[] | null = $state(null);
  async function present() {
    const s = cur();
    if (!s) return;
    clearTimeout(timer);
    void save();
    slides = await sermonSlides(s, books, (book, chapter, verse) => placeName({ book, chapter, verse: verse || undefined }, books));
  }
  // A line of the notes into the prayer journal.
  let prayed: Set<string> = $state(new Set());
  async function pray(text: string) {
    const s = cur();
    if (!s || prayed.has(text)) return;
    await saving(prayFor(text, tr('From sermon notes: {title}, {date}', { title: s.title || tr('Untitled'), date: s.date })));
    prayed = new Set([...prayed, text]);
  }

  async function share() {
    const s = cur();
    if (!s) return;
    const text = `${s.title}\n${s.date}\n\n${s.text}`;
    if (navigator.share) await navigator.share({ title: s.title, text }).catch(() => {});
    else await navigator.clipboard?.writeText(text);
  }
</script>

<div class="pg">
  {#if current}
    <button class="back" onclick={leave}>‹ {tr('Sermon notes')}</button>
    <div class="chips" role="group" aria-label={tr('View')}>
      <button aria-pressed={mode === 'write'} onclick={() => (mode = 'write')}>{tr('Write')}</button>
      <button aria-pressed={mode === 'read'} onclick={() => { clearTimeout(timer); void save(); mode = 'read'; }}>{tr('Read with verses')}</button>
      <button onclick={present}>▶ {tr('Present on a screen')}</button>
    </div>
    {#if mode === 'write'}
      <label class="lab" for="st">{tr('Title')}</label>
      <input id="st" class="search" bind:value={current.title} oninput={changed} placeholder={tr('Sermon or study title')} />
      <label class="lab" for="sd">{tr('Date')}</label>
      <input id="sd" class="search" type="date" bind:value={current.date} oninput={changed} />
      <label class="lab" for="sn">{tr('Notes')}</label>
      <textarea id="sn" bind:value={current.text} oninput={changed} rows="16" placeholder={tr('Type your notes. Type a verse such as John 3:16 or Rom 8:28-30 and it opens out in Read with verses.')}></textarea>
      <p class="quiet small" aria-live="polite">{state_}</p>
      <div class="chips">
        <button onclick={share}>{tr('Share or copy')}</button>
        <button onclick={remove}>{tr('Delete')}</button>
      </div>
    {:else}
      <h1>{current.title}</h1>
      <p class="quiet">{current.date}</p>
      {#each paras as p}
        <p class="note">{p.text}</p>
        <button class="link pray" disabled={prayed.has(p.text)} onclick={() => pray(p.text)}>{prayed.has(p.text) ? `✓ ${tr('In your prayer journal')}` : tr('Pray for this')}</button>
        {#each p.refs as r}
          <blockquote>
            <strong>{r.label}</strong>
            {#each r.verses as v}<p><sup>{v.n}</sup> {v.text}</p>{/each}
            {#if !r.verses.length}<p class="quiet">{tr('The text could not be loaded.')}</p>{/if}
            <button class="link" onclick={() => go(place(r.f))}>{tr('Open in the reader')}</button>
          </blockquote>
        {/each}
      {/each}
    {/if}
  {:else if opened && opened !== 'new'}
    <button class="back" onclick={() => onopen(null)}>‹ {tr('Sermon notes')}</button>
    <p class="quiet">{tr('These notes could not be found.')}</p>
  {:else}
    <h1>{tr('Sermon notes')}</h1>
    <p class="intro">{tr('Notes for a sermon, a Bible study or a class. Type a verse, such as John 3:16, and it opens out under its paragraph. They stay on this device and go into your backup.')}</p>
    <button class="chips-new" onclick={() => onopen('new')}>＋ {tr('New notes')}</button>
    {#each all as s, i (s.id)}
      <button class="row" style="--i: {i}" onclick={() => onopen(s.id)}><strong>{s.title}</strong><span>{s.date}{s.text ? ` · ${s.text.slice(0, 70).replace(/\s+/g, ' ')}` : ''}</span></button>
    {/each}
    {#if !all.length}<p class="quiet">{tr('Nothing here yet.')}</p>{/if}
  {/if}
</div>

{#if slides}
  {#await import('./Presenter.svelte') then { default: Presenter }}<Presenter {books} {slides} close={() => (slides = null)} />{/await}
{/if}

<style>
  .lab { display: block; margin-top: var(--space-3); font-weight: 600; color: var(--accent); }
  textarea { width: 100%; padding: var(--space-3); border-radius: var(--radius); border: 1px solid var(--line); background: var(--surface); color: var(--text); font-family: var(--reading-font); font-size: 1.05rem; line-height: 1.55; resize: vertical; }
  .small { font-size: 0.85rem; min-height: 1.2em; }
  .chips-new { min-height: 48px; padding: 0 var(--space-5); border-radius: 999px; border: none; background: var(--accent); color: var(--base); font: inherit; font-weight: 600; cursor: pointer; margin: var(--space-2) 0 var(--space-3); }
  .note { font-family: var(--reading-font); font-size: 1.1rem; line-height: 1.6; white-space: pre-wrap; margin: var(--space-4) 0 var(--space-2); }
  blockquote { margin: 0 0 var(--space-3); padding: var(--space-2) var(--space-3); border-left: 2px solid var(--accent); background: color-mix(in srgb, var(--surface) 70%, transparent); border-radius: 0 var(--radius) var(--radius) 0; }
  blockquote p { margin: var(--space-1) 0; font-family: var(--reading-font); }
  blockquote sup { color: var(--accent); font-size: 0.7rem; }
  .pray { font-size: 0.9rem; }
  .pray:disabled { color: var(--muted); cursor: default; }
  @media print { .chips, .back, .link { display: none; } }
</style>
