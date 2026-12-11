<script lang="ts">
  import { t } from './i18n/index.svelte';
  // Choose a reading list for a book, a chapter or a verse (showAddToList in
  // lib/lists/lists_screen.dart). Chapter and verse 0 mean the whole.
  import { lists, createList, addItem } from './user/store';
  import { saving } from './user/status.svelte';

  let { book, chapter = 0, verse = 0 }: { book: number; chapter?: number; verse?: number } = $props();
  let mine: { id: number; name: string; size: number }[] = $state([]);
  let added = $state('');
  let name = $state('');
  lists().then((l) => (mine = l));
  async function add(id: number, listName: string) {
    await saving(addItem(id, book, chapter, verse));
    added = listName;
    mine = await lists();
  }
  async function addNew() {
    const n = name.trim();
    if (!n) return;
    const id = await createList(n);
    name = '';
    await add(id, n);
  }
</script>

<div class="pick">
  {#if added}<p class="done" role="status">Added to {added}.</p>{/if}
  {#each mine as l (l.id)}
    <button onclick={() => add(l.id, l.name)}>{l.name} <small>{l.size}</small></button>
  {/each}
  <form onsubmit={(e) => { e.preventDefault(); void addNew(); }}>
    <input bind:value={name} placeholder={t('New list')} aria-label={t('New list name')} />
    <button type="submit" disabled={!name.trim()}>{t('Add')}</button>
  </form>
</div>

<style>
  .pick { display: grid; gap: var(--space-2); margin: var(--space-2) 0; }
  .pick > button { display: flex; justify-content: space-between; align-items: center; min-height: 44px; padding: 0 var(--space-3); border-radius: 12px; border: 1px solid var(--line); background: none; color: var(--text); font: inherit; cursor: pointer; text-align: left; }
  small { color: var(--muted); }
  form { display: flex; gap: var(--space-2); }
  input { flex: 1; min-height: 44px; padding: 0 var(--space-3); border-radius: 12px; border: 1px solid var(--line); background: var(--surface); color: var(--text); font: inherit; }
  form button { min-height: 44px; padding: 0 var(--space-4); border-radius: 999px; border: 1px solid var(--line); background: none; color: var(--text); font: inherit; cursor: pointer; }
  .done { color: var(--accent); margin: 0; }
</style>
