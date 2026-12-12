<script lang="ts">
  import { t as tr } from './i18n/index.svelte';
  // A prayer journal: what you asked, when, the verses you prayed with (typed
  // as references, opened out below), and the day it was answered.
  import { untrack } from 'svelte';
  import type { Book } from './data';
  import type { Place } from './settings.svelte';
  import { placeName } from './refs';
  import { getValue, setValue, type Prayer } from './user/store';
  import { saving } from './user/status.svelte';
  import { findRefs, versesOf, newId, type Found } from './sermons';

  let { books, go }: { books: Book[]; go: (p: Place) => void } = $props();
  const KEY = 'prayers';
  let all: Prayer[] = $state([]);
  let text = $state('');
  let tab: 'waiting' | 'answered' = $state('waiting');
  let verses: Record<string, { label: string; text: string; f: Found }[]> = $state({});

  async function load() {
    all = ((await getValue<Prayer[]>(KEY)) ?? []).slice().sort((a, b) => b.date.localeCompare(a.date) || b.at - a.at);
    const v: typeof verses = {};
    for (const p of all) {
      v[p.id] = [];
      const seen = new Set<string>();
      for (const f of [...findRefs(p.text, books), ...findRefs(p.note, books)]) {
        const k = `${f.book}.${f.chapter}.${f.first}.${f.last}`;
        if (seen.has(k)) continue;
        seen.add(k);
        const vs = await versesOf(f);
        v[p.id].push({ label: placeName({ book: f.book, chapter: f.chapter, verse: f.first || undefined }, books) + (f.last > f.first ? `–${f.last}` : ''), text: vs.map((x) => x.text).join(' '), f });
      }
    }
    verses = v;
  }
  untrack(() => void load());

  const today = () => new Date().toISOString().slice(0, 10);
  async function write(next: Prayer[]) {
    await saving(setValue(KEY, next));
    await load();
  }
  async function add(e: Event) {
    e.preventDefault();
    if (!text.trim()) return;
    const mine = (await getValue<Prayer[]>(KEY)) ?? [];
    await write([...mine, { id: newId(), text: text.trim(), date: today(), answered: '', note: '', at: Date.now() }]);
    text = '';
  }
  async function change(id: string, patch: Partial<Prayer>) {
    const mine = (await getValue<Prayer[]>(KEY)) ?? [];
    await write(mine.map((p) => (p.id === id ? { ...p, ...patch, at: Date.now() } : p)));
  }
  async function remove(id: string) {
    if (!confirm(tr('Delete this prayer?'))) return;
    await write(((await getValue<Prayer[]>(KEY)) ?? []).filter((p) => p.id !== id));
  }
  const shown = $derived(all.filter((p) => (tab === 'answered') === !!p.answered));
  const place = (f: Found): Place => ({ book: f.book, chapter: f.chapter, verse: f.first || undefined });
  let noting: string | null = $state(null);
  let noteText = $state('');
</script>

<div class="pg">
  <h1>{tr('Prayer journal')}</h1>
  <p class="intro">{tr('Write down what you are praying for. Type a verse, such as Philippians 4:6, and it opens out under the prayer. When a prayer is answered, mark the day. Everything stays on this device and goes into your backup.')}</p>
  <form onsubmit={add}>
    <label class="lab" for="pj">{tr('A prayer')}</label>
    <textarea id="pj" bind:value={text} rows="3" placeholder={tr('Lord, I ask…')}></textarea>
    <button class="go" disabled={!text.trim()}>{tr('Add to the journal')}</button>
  </form>
  <div class="chips" role="group" aria-label={tr('Show')}>
    <button aria-pressed={tab === 'waiting'} onclick={() => (tab = 'waiting')}>{tr('Waiting ({n})', { n: all.filter((p) => !p.answered).length })}</button>
    <button aria-pressed={tab === 'answered'} onclick={() => (tab = 'answered')}>{tr('Answered ({n})', { n: all.filter((p) => p.answered).length })}</button>
  </div>
  {#each shown as p (p.id)}
    <article>
      <p class="when">{p.date}{p.answered ? ` · ${tr('answered {date}', { date: p.answered })}` : ''}</p>
      <p class="said">{p.text}</p>
      {#if p.note}<p class="note">{p.note}</p>{/if}
      {#each verses[p.id] ?? [] as v}
        <blockquote><strong>{v.label}</strong> {v.text} <button class="link" onclick={() => go(place(v.f))}>{tr('Open')}</button></blockquote>
      {/each}
      {#if noting === p.id}
        <label class="lab" for="n{p.id}">{tr('How it was answered')}</label>
        <textarea id="n{p.id}" bind:value={noteText} rows="2"></textarea>
        <div class="chips">
          <button class="on" onclick={() => { void change(p.id, { answered: today(), note: noteText.trim() }); noting = null; }}>{tr('Mark answered')}</button>
          <button onclick={() => (noting = null)}>{tr('Cancel')}</button>
        </div>
      {:else}
        <div class="chips">
          {#if p.answered}
            <button onclick={() => change(p.id, { answered: '' })}>{tr('Back to waiting')}</button>
          {:else}
            <button onclick={() => { noting = p.id; noteText = p.note; }}>{tr('Answered')}</button>
          {/if}
          <button onclick={() => remove(p.id)}>{tr('Delete')}</button>
        </div>
      {/if}
    </article>
  {/each}
  {#if !shown.length}<p class="quiet">{tab === 'waiting' ? tr('Nothing waiting. Add a prayer above.') : tr('No answered prayers yet.')}</p>{/if}
</div>

<style>
  .lab { display: block; margin-top: var(--space-3); font-weight: 600; color: var(--accent); }
  textarea { width: 100%; padding: var(--space-3); border-radius: var(--radius); border: 1px solid var(--line); background: var(--surface); color: var(--text); font: inherit; resize: vertical; }
  .go { min-height: 48px; padding: 0 var(--space-5); margin-top: var(--space-2); border-radius: 999px; border: none; background: var(--accent); color: var(--base); font: inherit; font-weight: 600; cursor: pointer; }
  .go:disabled { opacity: 0.5; }
  article { margin-top: var(--space-4); padding: var(--space-3) var(--space-4); border: 1px solid var(--line); border-radius: var(--radius); background: var(--surface); }
  .when { margin: 0; color: var(--muted); font-size: 0.85rem; }
  .said { font-family: var(--reading-font); font-size: 1.1rem; margin: var(--space-1) 0; white-space: pre-wrap; }
  .note { color: var(--accent); margin: 0 0 var(--space-1); }
  blockquote { margin: var(--space-1) 0; padding-left: var(--space-3); border-left: 2px solid var(--accent); font-family: var(--reading-font); }
</style>
