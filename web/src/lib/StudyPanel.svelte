<script lang="ts">
  // Everything about one verse: its words with grammar and meaning, where
  // else it points, what the commentaries say, and who and where it names.
  import Sheet from './Sheet.svelte';
  import {
    words as loadWords,
    crossRefs,
    commentary,
    namesIn,
    lexicon,
    occurrences,
    verseText,
    direction,
    type Book,
    type Word,
    type CrossRef,
    type Name,
    type LexiconEntry,
    type Lang,
  } from './data';
  import { describeGrammar } from './grammar';
  import type { Place } from './settings.svelte';

  let {
    open = $bindable(false),
    books,
    book,
    chapter,
    verse,
    label,
    lang,
    go,
  }: {
    open: boolean;
    books: Book[];
    book: number;
    chapter: number;
    verse: number;
    label: string;
    lang: Lang;
    go: (p: Place) => void;
  } = $props();

  let ws: Word[] = $state([]);
  let refs: CrossRef[] = $state([]);
  let mh: string | null = $state(null);
  let jfb: string | null = $state(null);
  let names: { named: Name[]; guessed: Name[] } = $state({ named: [], guessed: [] });
  let loaded = $state(false);

  let word: Word | null = $state(null);
  let entry: LexiconEntry | null = $state(null);
  let uses: { book: number; chapter: number; verse: number }[] = $state([]);
  let showUses = $state(40);
  let person: Name | null = $state(null);
  let previews: Record<string, string> = $state({});
  let showRefs = $state(12);

  const bookName = (id: number) => books.find((b) => b.id === id)?.name ?? '';
  const refName = (r: { book: number; chapter: number; verse: number; end?: number | null }) =>
    `${bookName(r.book)} ${r.chapter}${r.verse > 0 ? `:${r.verse}` : ''}${r.end ? `–${r.end}` : ''}`;
  const greek = $derived(lang === 'el' || book >= 55);

  $effect(() => {
    if (!open) return;
    const at = [book, chapter, verse] as const;
    loaded = false;
    word = null;
    person = null;
    previews = {};
    showRefs = 12;
    Promise.all([loadWords(...at), crossRefs(...at), commentary('mh', ...at), commentary('jfb', ...at), namesIn(...at)]).then(
      ([w, r, m, j, n]) => {
        ws = w;
        refs = r;
        mh = m;
        jfb = j;
        names = n;
        loaded = true;
      },
    );
  });

  async function pickWord(w: Word) {
    if (word === w) {
      word = null;
      return;
    }
    word = w;
    entry = null;
    uses = [];
    showUses = 40;
    const [e, u] = await Promise.all([lexicon(w.strong), occurrences(w.strong)]);
    if (word === w) {
      entry = e;
      uses = u;
    }
  }

  async function preview(r: CrossRef) {
    const k = `${r.book}.${r.chapter}.${r.verse}.${r.end}`;
    if (previews[k] !== undefined) {
      const { [k]: _, ...rest } = previews;
      previews = rest;
      return;
    }
    previews = { ...previews, [k]: '…' };
    let text = await verseText(r.book, r.chapter, r.verse).catch(() => '');
    if (r.end && r.end > r.verse) text += ' …';
    previews = { ...previews, [k]: text || 'Open the chapter to read it.' };
  }

  function open_(p: { book: number; chapter: number; verse?: number }) {
    open = false;
    go({ book: p.book, chapter: Math.max(1, p.chapter), verse: p.verse || undefined });
  }
</script>

<Sheet bind:open label="Study {bookName(book)} {chapter}:{label}">
  <h2>{bookName(book)} {chapter}:{label}</h2>
  {#if !loaded}
    <p class="quiet">Opening…</p>
  {:else}
    {#if ws.length}
      <section>
        <h3>The words</h3>
        <div class="words" dir={direction(lang) === 'rtl' && !greek ? 'rtl' : 'ltr'}>
          {#each ws as w}
            <button class="word" class:on={word === w} onclick={() => pickWord(w)} aria-expanded={word === w}>
              <span class="orig" lang={greek ? 'el' : 'he'}>{w.text}</span>
              <span class="tr" dir="ltr">{w.translit}</span>
              <span class="gl" dir="ltr">{w.gloss}</span>
            </button>
          {/each}
        </div>
        {#if word}
          <div class="detail">
            <p class="lemma">
              <span lang={greek ? 'el' : 'he'}>{entry?.lemma ?? word.text}</span>
              {#if entry?.translit}<i>{entry.translit}</i>{/if}
              <b>{entry?.gloss ?? word.gloss}</b>
            </p>
            <p class="gram">{describeGrammar(word.morph, greek)}</p>
            {#if entry?.definition}<p class="def">{entry.definition.replace(/^__/gm, "   ")}</p>{/if}
            {#if uses.length}
              <h4>Used in {uses.length} {uses.length === 1 ? 'verse' : 'verses'}</h4>
              <ul class="refs compact">
                {#each uses.slice(0, showUses) as u}
                  <li><button class="link" onclick={() => open_(u)}>{refName(u)}</button></li>
                {/each}
              </ul>
              {#if uses.length > showUses}<button class="more" onclick={() => (showUses += 120)}>Show more</button>{/if}
            {/if}
            <p class="code">{word.strong}</p>
          </div>
        {/if}
      </section>
    {/if}

    {#if refs.length}
      <section>
        <h3>Cross-references <small>{refs.length}</small></h3>
        <ul class="refs">
          {#each refs.slice(0, showRefs) as r}
            {@const k = `${r.book}.${r.chapter}.${r.verse}.${r.end}`}
            <li>
              <div class="ref">
                <button class="link" onclick={() => preview(r)} aria-expanded={previews[k] !== undefined}>{refName(r)}</button>
                <button class="go" onclick={() => open_(r)} aria-label="Open {refName(r)}">›</button>
              </div>
              {#if previews[k] !== undefined}<p class="preview">{previews[k]}</p>{/if}
            </li>
          {/each}
        </ul>
        {#if refs.length > showRefs}<button class="more" onclick={() => (showRefs = refs.length)}>Show all {refs.length}</button>{/if}
      </section>
    {/if}

    {#if names.named.length || names.guessed.length}
      <section>
        <h3>People and places</h3>
        <div class="chips">
          {#each [...names.named, ...names.guessed] as n (n.id)}
            <button class:on={person === n} class:guess={names.guessed.includes(n)} onclick={() => (person = person === n ? null : n)}>
              {n.name}<small>{n.kind}</small>
            </button>
          {/each}
        </div>
        {#if person}<p class="summary">{person.summary}{#if names.guessed.includes(person)} <i>(probably meant here)</i>{/if}</p>{/if}
      </section>
    {/if}

    {#if mh}
      <section>
        <details>
          <summary><h3>Matthew Henry</h3></summary>
          <p class="comment">{mh}</p>
        </details>
      </section>
    {/if}
    {#if jfb}
      <section>
        <details>
          <summary><h3>Jamieson, Fausset and Brown</h3></summary>
          <p class="comment">{jfb}</p>
        </details>
      </section>
    {/if}

    {#if !ws.length && !refs.length && !mh && !jfb && !names.named.length}
      <p class="quiet">There is no study material for this verse yet.</p>
    {/if}
  {/if}
</Sheet>

<style>
  h2 {
    font-family: var(--heading-font), serif;
    margin: 0 0 var(--space-3);
  }
  h3 {
    font-size: 0.8rem;
    letter-spacing: 0.08em;
    text-transform: uppercase;
    color: var(--accent);
    margin: 0 0 var(--space-3);
    display: inline;
  }
  h3 small {
    color: var(--muted);
    letter-spacing: 0;
  }
  h4 {
    font-size: 0.9rem;
    margin: var(--space-4) 0 var(--space-2);
  }
  section {
    padding: var(--space-4) 0;
    border-top: 1px solid var(--line);
    animation: rise var(--dur-calm) var(--ease-out) both;
  }
  section > h3 {
    display: block;
  }
  @keyframes rise {
    from {
      opacity: 0;
      transform: translateY(10px);
    }
  }
  .quiet {
    color: var(--muted);
  }
  .words {
    display: flex;
    flex-wrap: wrap;
    gap: var(--space-2);
  }
  .word {
    display: grid;
    justify-items: center;
    gap: 2px;
    min-width: 64px;
    min-height: 44px;
    padding: var(--space-2) var(--space-3);
    border-radius: 12px;
    border: 1px solid var(--line);
    background: var(--surface);
    color: var(--text);
    font: inherit;
    cursor: pointer;
    transition: transform var(--dur-quick) var(--ease-spring), border-color var(--dur-quick);
  }
  .word:active {
    transform: scale(0.94);
  }
  .word.on {
    border-color: var(--accent);
  }
  .orig {
    font-family: 'Noto Serif Hebrew', 'Times New Roman', serif;
    font-size: 1.35rem;
  }
  .tr {
    font-size: 0.75rem;
    color: var(--muted);
    font-style: italic;
  }
  .gl {
    font-size: 0.8rem;
    color: var(--accent);
  }
  .detail {
    margin-top: var(--space-4);
    padding: var(--space-4);
    border-radius: 14px;
    background: var(--surface);
    animation: rise var(--dur-calm) var(--ease-spring);
  }
  .lemma {
    margin: 0;
    display: flex;
    flex-wrap: wrap;
    align-items: baseline;
    gap: var(--space-3);
  }
  .lemma span {
    font-family: 'Noto Serif Hebrew', 'Times New Roman', serif;
    font-size: 1.7rem;
  }
  .lemma i {
    color: var(--muted);
  }
  .gram {
    color: var(--muted);
    font-size: 0.9rem;
    margin: var(--space-2) 0;
  }
  .def,
  .comment {
    white-space: pre-wrap;
    font-family: var(--reading-font);
    line-height: 1.6;
    margin: var(--space-2) 0 0;
  }
  .code {
    font-size: 0.75rem;
    color: var(--muted);
    margin: var(--space-3) 0 0;
  }
  .refs {
    list-style: none;
    margin: 0;
    padding: 0;
    display: grid;
    gap: var(--space-1);
  }
  .refs.compact {
    grid-template-columns: repeat(auto-fill, minmax(140px, 1fr));
  }
  .ref {
    display: flex;
    justify-content: space-between;
    align-items: center;
  }
  .link {
    min-height: 40px;
    border: none;
    background: none;
    padding: 0;
    color: var(--text);
    font: inherit;
    text-align: left;
    cursor: pointer;
  }
  .compact .link {
    color: var(--accent);
    font-size: 0.9rem;
  }
  .go {
    width: 40px;
    height: 40px;
    border-radius: 50%;
    border: 1px solid var(--line);
    background: none;
    color: var(--accent);
    font-size: 1.3rem;
    cursor: pointer;
  }
  .preview {
    margin: 0 0 var(--space-2);
    font-family: var(--reading-font);
    color: var(--muted);
    padding-left: var(--space-3);
    border-left: 2px solid var(--line);
  }
  .more {
    margin-top: var(--space-2);
    min-height: 40px;
    padding: 0 var(--space-4);
    border-radius: 999px;
    border: 1px solid var(--line);
    background: none;
    color: var(--text);
    font: inherit;
    cursor: pointer;
  }
  .chips {
    display: flex;
    flex-wrap: wrap;
    gap: var(--space-2);
  }
  .chips button {
    min-height: 44px;
    padding: 0 var(--space-3);
    border-radius: 999px;
    border: 1px solid var(--line);
    background: var(--surface);
    color: var(--text);
    font: inherit;
    cursor: pointer;
  }
  .chips button.guess {
    border-style: dashed;
  }
  .chips button.on {
    border-color: var(--accent);
  }
  .chips small {
    color: var(--muted);
    margin-left: var(--space-2);
    font-size: 0.75rem;
  }
  .summary {
    margin: var(--space-3) 0 0;
    font-family: var(--reading-font);
  }
  details summary {
    cursor: pointer;
    min-height: 32px;
  }
</style>
