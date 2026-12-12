<script lang="ts">
  import { t as tr } from './i18n/index.svelte';
  // Learn by heart, as lib/memory/memory_screen.dart: the verses being learned,
  // and practice one at a time: read it, fill the gaps, then say it from memory.
  import { verseText, type Book } from './data';
  import type { Place } from './settings.svelte';
  import { reference } from './search';
  import { dayNumber } from './user/backup';
  import { forget, learn, memories, onChange, practised, type MemoryRow } from './user/store';
  import { saving } from './user/status.svelte';
  import { STARTER_VERSES, gapsIn, initials, shuffled, wordsOf, type Gap } from './memory';

  let { books, go }: { books: Book[]; go: (p: Place) => void } = $props();

  let all: MemoryRow[] = $state([]);
  let texts: Map<string, string> = $state(new Map());
  let ready = $state(false);
  const key = (m: { book: number; chapter: number; verse: number }) => `${m.book}.${m.chapter}.${m.verse}`;

  async function refresh() {
    const rows = await memories();
    const t = new Map(texts);
    await Promise.all(rows.filter((r) => !t.has(key(r))).map(async (r) => t.set(key(r), await verseText(r.book, r.chapter, r.verse).catch(() => ''))));
    texts = t;
    all = rows;
    ready = true;
  }
  void refresh();
  $effect(() => onChange((what) => what === 'memory' && void refresh()));

  const today = dayNumber();
  const due = $derived(all.filter((m) => m.due <= today));
  const refOf = (m: MemoryRow) => `${books.find((b) => b.id === m.book)?.name ?? ''} ${m.chapter}:${m.verse}`;

  function startWith(ref: string) {
    const p = reference(ref, books);
    if (p?.verse) void saving(learn(p.book, p.chapter, p.verse));
  }

  // Practice.
  type Stage = 'read' | 'order' | 'gaps' | 'recall';
  let queue: MemoryRow[] | null = $state(null);
  let index = $state(0);
  let known = $state(0);
  let stage: Stage = $state('read');
  let gaps: Gap[] = $state([]);
  let offered: number[] = $state([]);
  let filled = $state(0);
  let wrong = $state(false);
  let letters = $state(false);
  // Word order: the verse's words shuffled, tapped back in order.
  let jumbled: number[] = $state([]);
  let placed = $state(0);
  let slip = $state(false);
  function startOrder() {
    const m = (queue as MemoryRow[] | null)?.[index];
    if (!m) return;
    jumbled = shuffled(words.length, m.book * 7000000 + m.chapter * 7000 + m.verse + 1);
    // A shuffle that leaves the verse as it was is no game.
    if (jumbled.every((n, i) => n === i)) jumbled = [...jumbled].reverse();
    placed = 0;
    slip = false;
    stage = 'order';
  }
  function tap(n: number) {
    // Words that are the same may be taken in either place.
    slip = words[n] !== words[placed];
    if (!slip) {
      jumbled = jumbled.filter((x) => x !== n);
      placed++;
    }
  }
  let checked = $state(false);
  const current = (): MemoryRow[] | null => queue;
  const text = $derived.by(() => {
    const m = current()?.[index];
    return m ? (texts.get(key(m)) ?? '') : '';
  });
  const words = $derived(wordsOf(text));
  const finished = $derived.by(() => {
    const q = current();
    return !!q && index >= q.length;
  });

  function load() {
    const q = queue as MemoryRow[] | null;
    if (!q || index >= q.length) return;
    const m = q[index];
    const t = texts.get(key(m)) ?? '';
    gaps = gapsIn(t);
    offered = shuffled(gaps.length, m.book * 1000000 + m.chapter * 1000 + m.verse);
    stage = m.box === 0 ? 'read' : m.box < 3 && gaps.length ? 'gaps' : 'recall';
    filled = 0;
    wrong = false;
    letters = false;
    checked = false;
  }

  function practise(q: MemoryRow[]) {
    // A copy: the list changes as verses are graded.
    queue = q.map((m) => ({ ...m }));
    index = 0;
    known = 0;
    load();
    scrollTo({ top: 0, behavior: 'instant' });
  }

  function choose(word: string) {
    wrong = word.toLowerCase() !== gaps[filled].word.toLowerCase();
    if (!wrong) filled++;
  }

  async function grade(knew: boolean) {
    if (!queue) return;
    await saving(practised(queue[index], knew));
    if (knew) known++;
    index++;
    load();
  }

  /** The verse with its gaps: [text, gap number or -1]. */
  const pieces = $derived.by(() => {
    const out: [string, number][] = [];
    let at = 0;
    gaps.forEach((g, n) => {
      out.push([text.slice(at, g.start), -1], [g.word, n]);
      at = g.end;
    });
    out.push([text.slice(at), -1]);
    return out;
  });

  let menu: string | null = $state(null);
</script>

<div class="memory">
  {#if queue}
    <button class="back" onclick={() => (queue = null)}>‹ {tr('Learn by heart')}</button>
    {#if finished}
      <div class="end">
        <h1>{tr('Done for now')}</h1>
        <p>{tr('You knew {n} of {all}.', { n: known, all: queue.length })}</p>
        <button class="primary" onclick={() => (queue = null)}>{tr('Back')}</button>
      </div>
    {:else}
      {#if queue.length > 1}<p class="count">{tr('{n} of {all}', { n: index + 1, all: queue.length })}</p>{/if}
      {#key index}
        <div class="practice">
          <h1 class="ref">{refOf(queue[index])}</h1>
          {#if stage === 'read'}
            <p class="verse">{text}</p>
            <p>{tr('Read it aloud a couple of times.')}</p>
            <button class="primary" onclick={() => (stage = gaps.length ? 'gaps' : 'recall')}>{tr('Test me')}</button>
            {#if words.length}<button class="secondary" onclick={startOrder}>{tr('Put the words in order')}</button>{/if}
          {:else if stage === 'order'}
            <p class="verse">{words.slice(0, placed).join(' ')}{#if placed < words.length} <span class="gap now">_____</span>{/if}</p>
            <p class:wrong={slip} aria-live="polite">{placed === words.length ? tr('In order.') : slip ? tr('Not that one. Try another.') : tr('Tap the word that comes next.')}</p>
            {#if placed < words.length}
              <div class="chips">{#each jumbled as n (n)}<button onclick={() => tap(n)}>{words[n]}</button>{/each}</div>
            {:else}
              <button class="primary" onclick={() => (stage = gaps.length ? 'gaps' : 'recall')}>{tr('Test me')}</button>
            {/if}
          {:else if stage === 'gaps'}
            <p class="verse">
              {#each pieces as [t, n]}{#if n < 0}{t}{:else}<span class="gap" class:now={n === filled} class:filled={n < filled}>{n < filled ? t : '_____'}</span>{/if}{/each}
            </p>
            <p class:wrong aria-live="polite">{filled === gaps.length ? tr('All filled.') : wrong ? tr('Not that one. Try another.') : tr('Tap the word that comes next.')}</p>
            {#if filled < gaps.length}
              <div class="chips">
                {#each offered as n (n)}{#if n >= filled}<button onclick={() => choose(gaps[n].word)}>{gaps[n].word}</button>{/if}{/each}
              </div>
            {:else}
              <button class="primary" onclick={() => (stage = 'recall')}>{tr('Say it from memory')}</button>
            {/if}
          {:else}
            {#if checked}
              <p class="verse">{text}</p>
              <button class="primary" onclick={() => grade(true)}>{tr('Got it')}</button>
              <button class="secondary" onclick={() => grade(false)}>{tr('Not yet')}</button>
            {:else}
              <p>{tr('Say the verse aloud, then check.')}</p>
              {#if letters}<p class="verse initials">{initials(text)}</p>{/if}
              <button class="primary" onclick={() => (checked = true)}>{tr('Check')}</button>
              <button class="link" onclick={() => (letters = !letters)}>{letters ? tr('Hide first letters') : tr('Show first letters')}</button>
            {/if}
          {/if}
        </div>
      {/key}
    {/if}
  {:else}
    <h1>{tr('Learn by heart')}</h1>
    {#if ready && !all.length}
      <p>{tr('Tap a verse while reading and choose Learn by heart, or start with one of these.')}</p>
      <div class="chips">
        {#each STARTER_VERSES as ref}<button onclick={() => startWith(ref)}>+ {ref}</button>{/each}
      </div>
    {:else if ready}
      <div class="panel">
        <strong>{due.length === 0 ? tr('Nothing is due today') : due.length === 1 ? tr('1 verse to practice') : tr('{n} verses to practice', { n: due.length })}</strong>
        <p>{tr('A verse comes round less often the better you know it.')}</p>
        {#if due.length}
          <button class="primary" onclick={() => practise(due)}>{tr('Practice')}</button>
        {:else}
          <button class="secondary" onclick={() => practise(all)}>{tr('Practice anyway')}</button>
        {/if}
      </div>
      <h2>{tr('Your verses')}</h2>
      {#each all as m (key(m))}
        {@const days = m.due - today}
        <div class="row">
          <button class="main" onclick={() => practise([m])}>
            <strong>{refOf(m)}</strong>
            <span>{days <= 0 ? tr('Due now') : days === 1 ? tr('Tomorrow') : tr('In {n} days', { n: days })} · {texts.get(key(m))}</span>
          </button>
          <button class="more" aria-label={tr('More for {place}', { place: refOf(m) })} aria-expanded={menu === key(m)} onclick={() => (menu = menu === key(m) ? null : key(m))}>⋯</button>
          {#if menu === key(m)}
            <div class="menu">
              <button onclick={() => go({ book: m.book, chapter: m.chapter, verse: m.verse })}>{tr('Open in the reader')}</button>
              <button onclick={() => { menu = null; void saving(forget(m.book, m.chapter, m.verse)); }}>{tr('Stop learning')}</button>
            </div>
          {/if}
        </div>
      {/each}
      <p class="quiet">{tr('To add one, tap a verse while reading and choose Learn by heart.')}</p>
    {/if}
  {/if}
</div>

<style>
  .memory {
    max-width: 720px;
    margin: 0 auto;
    padding: var(--space-4) var(--space-5) 140px;
  }
  h1 {
    font-family: var(--heading-font), serif;
    font-size: clamp(2.2rem, 9vw, 3.2rem);
    margin: var(--space-3) 0;
    line-height: 1.1;
  }
  h1.ref {
    color: var(--accent);
    font-size: 1.8rem;
  }
  h2 {
    font-size: 0.85rem;
    letter-spacing: 0.06em;
    text-transform: uppercase;
    color: var(--muted);
    margin: var(--space-6) 0 var(--space-1);
  }
  .panel {
    padding: var(--space-4);
    border: 1px solid var(--line);
    border-radius: 20px;
    background: color-mix(in srgb, var(--base) 60%, transparent);
  }
  .panel strong {
    font-size: 1.15rem;
  }
  .panel p {
    color: var(--muted);
    margin: 4px 0 var(--space-3);
  }
  .primary,
  .secondary {
    display: block;
    width: 100%;
    min-height: 50px;
    margin: var(--space-2) 0;
    border-radius: 999px;
    font: inherit;
    font-weight: 700;
    cursor: pointer;
  }
  .primary {
    border: none;
    background: var(--accent);
    color: var(--base);
  }
  .secondary {
    border: 1px solid var(--line);
    background: none;
    color: var(--text);
  }
  .back,
  .link {
    min-height: 44px;
    padding: 0;
    border: none;
    background: none;
    color: var(--accent);
    font: inherit;
    font-weight: 600;
    cursor: pointer;
  }
  .link {
    display: block;
    margin: 0 auto;
  }
  .row {
    position: relative;
    display: flex;
    align-items: center;
    border-bottom: 1px solid color-mix(in srgb, var(--line) 60%, transparent);
  }
  .main {
    flex: 1;
    display: grid;
    gap: 2px;
    min-width: 0;
    padding: var(--space-3) 0;
    border: none;
    background: none;
    color: var(--text);
    font: inherit;
    text-align: left;
    cursor: pointer;
  }
  .main span {
    color: var(--muted);
    overflow: hidden;
    display: -webkit-box;
    -webkit-line-clamp: 2;
    line-clamp: 2;
    -webkit-box-orient: vertical;
  }
  .more {
    width: 44px;
    height: 44px;
    border: none;
    background: none;
    color: var(--text);
    font-size: 1.3rem;
    cursor: pointer;
  }
  .menu {
    position: absolute;
    right: 0;
    top: calc(100% - 8px);
    z-index: 5;
    display: grid;
    min-width: 200px;
    padding: 6px;
    border: 1px solid var(--line);
    border-radius: 14px;
    background: var(--base);
    box-shadow: 0 12px 30px rgb(0 0 0 / 0.3);
  }
  .menu button {
    min-height: 44px;
    padding: 0 12px;
    border: none;
    background: none;
    color: var(--text);
    font: inherit;
    text-align: left;
    cursor: pointer;
  }
  .count,
  .quiet {
    color: var(--muted);
    font-size: 0.88rem;
  }
  .verse {
    font-family: Spectral, serif;
    font-size: 1.45rem;
    line-height: 1.6;
  }
  .initials {
    letter-spacing: 0.04em;
  }
  .gap {
    font-weight: 600;
    color: var(--muted);
  }
  .gap.now,
  .gap.filled {
    color: var(--accent);
  }
  .gap.filled {
    animation: pop 0.3s ease-out;
  }
  .wrong {
    color: var(--accent);
  }
  .chips {
    display: flex;
    flex-wrap: wrap;
    gap: 8px;
    margin: var(--space-3) 0;
  }
  .chips button {
    min-height: 44px;
    padding: 0 16px;
    border: 1px solid var(--line);
    border-radius: 999px;
    background: none;
    color: var(--text);
    font: inherit;
    cursor: pointer;
  }
  .practice {
    animation: rise 0.35s ease-out;
  }
  .end {
    text-align: center;
    padding-top: var(--space-6);
  }
  @keyframes rise {
    from {
      opacity: 0;
      transform: translateY(8px);
    }
  }
  @keyframes pop {
    50% {
      transform: scale(1.12);
    }
  }
  @media (prefers-reduced-motion: reduce) {
    .practice,
    .gap.filled {
      animation: none;
    }
  }
</style>
