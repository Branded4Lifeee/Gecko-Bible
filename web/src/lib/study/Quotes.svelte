<script lang="ts">
  import { t as tr } from '../i18n/index.svelte';
  // The Old Testament in the New (lib/study/quotes_screen.dart).
  import { load, verseText, type Book } from '../data';
  import type { Place } from '../settings.svelte';
  import { placeName } from '../refs';

  let { books, go }: { books: Book[]; go: (p: Place) => void } = $props();
  type Row = [number, number, number, number, number, number, number | null, number, string];
  let rows: Row[] = $state([]);
  load<Row[]>('quotes.json').then((r) => (rows = r));
  let view: 'new' | 'old' | 'outside' = $state('new');
  let openOne: Row | null = $state(null);
  let texts: [string, string] = $state(['', '']);

  const KIND = ['Echo', 'Quotation', 'Quoted', 'Echo'];
  const outside = (q: Row) => q[7] >= 2;
  const groups = $derived.by(() => {
    const byNew = view === 'new';
    const g = new Map<number, Row[]>();
    for (const q of rows.filter((q) => (view === 'outside') === outside(q))) {
      const k = byNew ? q[0] : q[3];
      g.set(k, [...(g.get(k) ?? []), q]);
    }
    for (const list of g.values())
      list.sort((a, b) => (byNew ? a[1] - b[1] || a[2] - b[2] || a[3] - b[3] : a[4] - b[4] || a[5] - b[5] || a[0] - b[0]));
    return [...g].sort((a, b) => a[0] - b[0]);
  });
  const here = (q: Row) => placeName({ book: q[0], chapter: q[1], verse: q[2] }, books);
  const there = (q: Row) => placeName({ book: q[3], chapter: q[4], verse: q[5] }, books) + (q[6] ? `–${q[6]}` : '');

  async function toggle(q: Row) {
    if (openOne === q) {
      openOne = null;
      return;
    }
    openOne = q;
    texts = ['', ''];
    texts = await Promise.all([verseText(q[0], q[1], q[2]).catch(() => ''), verseText(q[3], q[4], q[5]).catch(() => '')]);
  }

  // The shared run of words, in bold (sharedWords in the app).
  function marked(text: string, run: string): [string, string, string] {
    const words = run.match(/[A-Za-z']+/g) ?? [];
    if (words.length < 2) return [text, '', ''];
    const m = new RegExp(words.map((w) => w.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')).join("[^A-Za-z']+"), 'i').exec(text.replaceAll('’', "'"));
    return m ? [text.slice(0, m.index), text.slice(m.index, m.index + m[0].length), text.slice(m.index + m[0].length)] : [text, '', ''];
  }
</script>

<div class="pg">
  <h1>{tr('The Old Testament in the New')}</h1>
  <div class="chips" role="radiogroup" aria-label={tr('Look by')}>
    {#each [['new', tr('By New Testament book')], ['old', tr('By Old Testament book')], ['outside', tr('Beyond the Old Testament')]] as [v, label]}
      <button role="radio" aria-checked={view === v} class:on={view === v} onclick={() => ((view = v as typeof view), (openOne = null))}>{label}</button>
    {/each}
  </div>
  <p class="intro">
    {view === 'outside'
      ? tr('A few places where a New Testament writer seems to draw on a book outside the Old Testament. Scholars read some of these as quotations and others as shared ideas.')
      : tr('Places where a New Testament verse uses the words of an Old Testament verse. They were found by comparing the two texts. Tap one to see the shared words in bold.')}
  </p>
  {#each groups as [book, list] (book)}
    <h2>{books.find((b) => b.id === book)?.name}</h2>
    {#each list as q}
      <button class="row" aria-expanded={openOne === q} onclick={() => toggle(q)}>
        <strong>{view === 'new' ? here(q) : there(q)}</strong>
        <span>{view === 'new' ? `${outside(q) ? KIND[q[7]] : 'from'} ${there(q)}` : `${KIND[q[7]]} in ${here(q)}`}</span>
      </button>
      {#if openOne === q}
        <div class="open">
          {#each [[here(q), texts[0]], [there(q), texts[1]]] as [name, text]}
            {@const [a, b, c] = marked(text, outside(q) ? '' : q[8])}
            <p class="name">{name}</p>
            <p class="text">{a}<b>{b}</b>{c}</p>
          {/each}
          {#if outside(q)}<p class="quiet">{q[8]}</p>{/if}
          <div class="chips">
            <button onclick={() => go({ book: q[0], chapter: q[1], verse: q[2] })}>{tr('Read {place}', { place: here(q) })}</button>
            <button onclick={() => go({ book: q[3], chapter: q[4], verse: q[5] })}>{tr('Read {place}', { place: there(q) })}</button>
          </div>
        </div>
      {/if}
    {/each}
  {/each}
</div>

<style>
  .open { padding: var(--space-2) 0 var(--space-4); animation: pg-rise var(--dur-calm) var(--ease-out) both; }
  .name { color: var(--accent); margin: var(--space-2) 0 0; }
  .text { margin: 0 0 var(--space-2); }
</style>
