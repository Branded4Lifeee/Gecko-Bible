<script lang="ts">
  // One search for everything, as lib/search_screen.dart. Nothing typed here is saved or sent.
  import { onMount } from 'svelte';
  import type { Book } from './data';
  import type { Place } from './settings.svelte';
  import { allMarks } from './user/store';
  import { reference, findVerses, verseTexts, verseId, fromId, namesLike, dictionary, entryBody, type NameUse, type Entry } from './search';
  import { meaningIndex, meaningKept, type MeaningIndex, type MeaningDocs } from './meaning';
  import { matchFeelings, needsUrgentHelp, feelings, helplineFor, helplines, helplineDirectory, type Feeling } from './feelings';

  let { books, go, country = null }: { books: Book[]; go: (p: Place) => void; country?: string | null } = $props();

  const LIMIT = 200;
  const PAGE = 25;
  const SUGGESTIONS = ['John 3:16', 'Bethlehem', 'anxious', 'living water', 'Enoch', 'baptism'];
  const MAIN = ['Old Testament', 'New Testament', 'Apocrypha'];
  const SCOPES = ['All', ...MAIN, 'Later writings'];

  let field: HTMLInputElement | undefined = $state();
  let typed = $state('');
  let query = $state('');
  let scope = $state('All');
  let expanded: string[] = $state([]);

  let goTo: Place | null = $state(null);
  let goText = $state('');
  let urgent = $state(false);
  let moods: { feeling: Feeling; rows: { ref: string; place: Place; text: string }[] }[] = $state([]);
  let foundBooks: Book[] = $state([]);
  let names: NameUse[] = $state([]);
  let entries: Entry[] = $state([]);
  let open: Record<string, string> = $state({});
  let notes: { place: Place; note: string }[] = $state([]);

  let verses: number[] | null = $state(null);
  let total = $state(0);
  let rough = $state(false);
  let shown = $state(PAGE);
  let texts: Map<number, string> = $state(new Map());
  let searching = $state(false);
  let others = $state(false);

  // Close in meaning: the file is fetched once (about 8 MB), when asked for,
  // then used for every search after.
  let meaning: 'off' | 'loading' | 'ready' | 'failed' = $state(meaningKept() ? 'ready' : 'off');
  let nearby: { place: Place; text: string }[] = $state([]);
  let nearbyBooks: Book[] = $state([]);
  let bookDocs: MeaningDocs | null = null;

  let pause: ReturnType<typeof setTimeout> | undefined;
  let asked = 0;

  const local = $derived(helplineFor(country) ?? helplineFor(navigator.language.split('-')[1]));

  onMount(() => field?.focus());

  const bookName = (id: number) => books.find((b) => b.id === id)?.name ?? '';
  const refName = (p: Place) => `${bookName(p.book)} ${p.chapter}${p.verse ? ':' + p.verse : ''}`;

  function typing() {
    clearTimeout(pause);
    look(typed);
    // Searching every verse waits until the typing stops.
    if (query.length >= 3 && !goTo) pause = setTimeout(findAll, 400);
  }

  function submit(e: SubmitEvent) {
    e.preventDefault();
    clearTimeout(pause);
    const p = reference(typed, books);
    if (p) return go(p);
    look(typed);
    if (query) void findAll();
  }

  function pick(s: string) {
    typed = s;
    typing();
  }

  /** Everything quick enough to find while typing. */
  function look(text: string) {
    const n = ++asked;
    query = text.trim();
    const lower = query.toLowerCase();
    const long = query.length >= 3;
    expanded = [];
    verses = null;
    total = 0;
    nearby = [];
    nearbyBooks = [];
    shown = PAGE;
    goTo = reference(query, books);
    goText = '';
    urgent = needsUrgentHelp(query);
    let found = matchFeelings(query);
    if (urgent && !found.length) found = [feelings.find((f) => f.name === 'Hopeless')!];
    foundBooks = query.length < 2 ? [] : books.filter((b) => b.name.toLowerCase().includes(lower));
    moods = [];
    names = [];
    entries = [];
    notes = [];
    if (!query) return;
    const still = () => n === asked;

    if (goTo) {
      const p = goTo;
      const id = verseId(p.book, p.chapter, p.verse ?? 1);
      void verseTexts([id]).then((t) => still() && (goText = t.get(id) ?? ''));
    }
    if (found.length) {
      const rows = found.map((feeling) => ({
        feeling,
        rows: feeling.references.flatMap((ref) => {
          const place = reference(ref, books);
          return place ? [{ ref, place, text: '' }] : [];
        }),
      }));
      void verseTexts(rows.flatMap((m) => m.rows.map((r) => verseId(r.place.book, r.place.chapter, r.place.verse ?? 1)))).then((t) => {
        if (!still()) return;
        for (const m of rows) for (const r of m.rows) r.text = t.get(verseId(r.place.book, r.place.chapter, r.place.verse ?? 1)) ?? '';
        moods = rows;
      });
    }
    if (long) {
      void namesLike(query).then((r) => still() && (names = r)).catch(() => {});
      void dictionary(query).then((r) => still() && (entries = r)).catch(() => {});
    }
    if (query.length >= 2) {
      void allMarks()
        .then((all) => {
          if (!still()) return;
          notes = all
            .filter((m) => m.note && m.note.toLowerCase().includes(lower))
            .sort((a, b) => a.book - b.book || a.chapter - b.chapter || a.verse - b.verse)
            .map((m) => ({ place: { book: m.book, chapter: m.chapter, verse: m.verse }, note: m.note }));
        })
        .catch(() => {});
    }
  }

  async function findAll() {
    const n = asked;
    const q = query;
    if (!q) return;
    searching = true;
    try {
      const allowed =
        scope === 'All'
          ? null
          : new Set(books.filter((b) => (scope === 'Later writings' ? !MAIN.includes(b.section) : b.section === scope)).map((b) => b.id));
      const found = await findVerses(q, allowed);
      if (n !== asked) return;
      total = found.total;
      rough = found.rough;
      verses = found.ids.slice(0, LIMIT);
      shown = PAGE;
      void findMeaning(n, allowed);
      await more(n);
    } catch {
      if (n === asked) verses = [];
    } finally {
      if (n === asked) searching = false;
    }
  }

  /**
   * The verses closest in meaning, and books whose introductions are. A
   * phrase in quotes is looked for as it is, so not by meaning.
   */
  async function findMeaning(n = asked, allowed: Set<number> | null = null) {
    const q = query;
    if (q.length < 3 || goTo || q.includes('"') || meaning === 'off' || meaning === 'failed') return;
    if (meaning !== 'ready') meaning = 'loading';
    const index: MeaningIndex | null = await meaningIndex();
    if (n !== asked) return;
    if (!index) {
      meaning = 'failed';
      return;
    }
    meaning = 'ready';
    bookDocs ??= index.embedAll(books.map((b) => `${b.name}. ${b.intro}`));
    nearbyBooks = scope !== 'All' ? [] : index.rankDocs(q, bookDocs, 4).map(([row]) => books[row]).filter((b) => !foundBooks.includes(b));
    const found = new Set(verses ?? []);
    const hits = index
      .find(q, 12, allowed ? (b) => allowed.has(b) : null)
      .map((h) => ({ id: verseId(h.book, h.chapter, h.verse), place: { book: h.book, chapter: h.chapter, verse: h.verse } }))
      // A verse that has the words is already listed with the verses.
      .filter((h) => !found.has(h.id));
    const t = await verseTexts(hits.map((h) => h.id));
    if (n !== asked) return;
    nearby = hits.map((h) => ({ place: h.place, text: t.get(h.id) ?? '' }));
  }

  function allowMeaning() {
    meaning = 'loading';
    const allowed =
      scope === 'All'
        ? null
        : new Set(books.filter((b) => (scope === 'Later writings' ? !MAIN.includes(b.section) : b.section === scope)).map((b) => b.id));
    void findMeaning(asked, allowed);
  }

  async function more(n = asked) {
    if (!verses) return;
    const need = verses.slice(0, shown).filter((id) => !texts.has(id));
    if (!need.length) return;
    const t = await verseTexts(need);
    if (n !== asked) return;
    texts = new Map([...texts, ...t]);
  }

  function setScope(s: string) {
    scope = s;
    if (query) void findAll();
  }

  async function toggle(e: Entry) {
    const k = `${e.source}|${e.term}`;
    if (open[k] !== undefined) {
      const { [k]: _, ...rest } = open;
      open = rest;
      return;
    }
    open = { ...open, [k]: '…' };
    open = { ...open, [k]: await entryBody(e).catch(() => 'This entry could not be loaded.') };
  }

  /** The verse with the searched words picked out, starting near the first of them. */
  function snippet(text: string): { text: string; hit: boolean }[] {
    const words = [...query.matchAll(/[^\s"]+/g)].map((m) => m[0].replace(/[.*+?^${}()|[\]\\/]/g, '\\$&'));
    if (!words.length) return [{ text, hit: false }];
    const re = new RegExp(`(?<![A-Za-z])(${words.join('|')})`, 'gi');
    const first = text.search(re);
    if (first > 90) text = '…' + text.slice(text.indexOf(' ', first - 50) + 1);
    const out: { text: string; hit: boolean }[] = [];
    let end = 0;
    for (const m of text.matchAll(re)) {
      out.push({ text: text.slice(end, m.index), hit: false }, { text: m[0], hit: true });
      end = m.index + m[0].length;
    }
    out.push({ text: text.slice(end), hit: false });
    return out;
  }

  const few = (title: string, length: number, n = 3) => (expanded.includes(title) || length <= n + 1 ? length : n);
  const verseCount = (n: number) => `${n} ${n === 1 ? 'verse' : 'verses'}`;
  function headingFor(list: number[] | null) {
    if (list === null) return 'Verses';
    return total > list.length ? `Best ${list.length} of ${rough ? 'about ' : ''}${total} verses` : verseCount(total);
  }
  const heading = $derived(headingFor(verses));
  const tel = (n: string) => `tel:${n.replaceAll(' ', '')}`;
  const the = (c: string) => (c.startsWith('United') ? `the ${c}` : c);
</script>

<div class="search">
  <form role="search" onsubmit={submit}>
    <input
      bind:this={field}
      bind:value={typed}
      oninput={typing}
      type="search"
      enterkeyhint="search"
      placeholder="Verse, name, word or feeling"
      aria-label="Search"
      autocomplete="off"
      spellcheck="false"
    />
    {#if typed}
      <button type="button" class="clear" aria-label="Clear" onclick={() => pick('')}>✕</button>
    {/if}
  </form>

  {#if !query}
    <section class="start">
      <h2>Try</h2>
      <div class="chips">
        {#each SUGGESTIONS as s}
          <button onclick={() => pick(s)}>{s}</button>
        {/each}
      </div>
      <p class="quiet">Type a reference, a name, a word or how you feel. Put a phrase in "quotes" to keep it together.</p>
    </section>
  {:else}
    {#if urgent}
      <section class="urgent" role="alert">
        <p>If you might hurt yourself or you are in danger, please reach a person now. Telling someone near you helps too.</p>
        {#if local}
          <p>In {the(local.country)}: {local.service}</p>
          <a class="call" href={tel(local.number)}>Call {local.number}</a>
        {/if}
        <p>
          {local ? 'If you are somewhere else, or it does not connect, call your local emergency number.' : 'Call your local emergency number.'}
        </p>
        <button class="link" onclick={() => (others = !others)} aria-expanded={others}>Lines in other countries</button>
        {#if others}
          <ul class="lines">
            <li><a href={helplineDirectory} target="_blank" rel="noopener">Another country: findahelpline.com</a></li>
            {#each helplines as line}
              <li><a href={tel(line.number)}>{line.country} · {line.number}</a> <small>{line.service}</small></li>
            {/each}
          </ul>
        {/if}
      </section>
    {/if}

    {#if goTo}
      <button class="row go" onclick={() => goTo && go(goTo)}>
        <strong>Go to {refName(goTo)}</strong>
        <span>{goText}</span>
      </button>
    {/if}

    {#if foundBooks.length}
      <h2>Books</h2>
      <div class="chips">
        {#each foundBooks.slice(0, 12) as b}
          <button onclick={() => go({ book: b.id, chapter: 1 })}>{b.name}</button>
        {/each}
      </div>
    {/if}

    {#each moods as m}
      {@const title = `If you feel ${m.feeling.name.toLowerCase()}`}
      <h2>{title}</h2>
      <div class="panel">
        {#each m.rows.slice(0, few(title, m.rows.length)) as r}
          <button class="row" onclick={() => go(r.place)}><strong>{r.ref}</strong><span>{r.text}</span></button>
        {/each}
        {#if few(title, m.rows.length) < m.rows.length}
          <button class="link more" onclick={() => (expanded = [...expanded, title])}>Show {m.rows.length - 3} more</button>
        {/if}
      </div>
    {/each}

    {#if nearby.length}
      <h2>Close in meaning</h2>
      <div class="panel">
        {#each nearby.slice(0, few('nearby', nearby.length)) as r}
          <button class="row" onclick={() => go(r.place)}><strong>{refName(r.place)}</strong><span>{r.text}</span></button>
        {/each}
        {#if few('nearby', nearby.length) < nearby.length}
          <button class="link more" onclick={() => (expanded = [...expanded, 'nearby'])}>Show {nearby.length - 3} more</button>
        {/if}
      </div>
    {/if}

    {#if nearbyBooks.length}
      <h2>Books close in meaning</h2>
      <div class="chips">
        {#each nearbyBooks as b}
          <button onclick={() => go({ book: b.id, chapter: 1 })}>{b.name}</button>
        {/each}
      </div>
    {/if}

    {#if query.length >= 3 && !goTo && !query.includes('"') && verses !== null}
      {#if meaning === 'off'}
        <div class="offer">
          <button class="link" onclick={allowMeaning}>Also find verses close in meaning</button>
          <small>Fetches about 8 MB once, then works for every search. What you type stays on this device.</small>
        </div>
      {:else if meaning === 'loading'}
        <p class="quiet">Getting verses close in meaning…</p>
      {:else if meaning === 'failed'}
        <p class="quiet">Verses close in meaning could not be loaded. Check the connection and search again.</p>
      {/if}
    {/if}

    {#if names.length}
      <h2>People and places</h2>
      <div class="panel">
        {#each names.slice(0, few('names', names.length)) as n}
          <button class="row" onclick={() => n.first && go(n.first)} disabled={!n.first}>
            <strong><span aria-hidden="true">{n.kind === 'Person' ? '☺' : n.kind === 'Place' ? '⌖' : '•'}</span> {n.name}</strong>
            <span>{verseCount(n.uses)} · {n.summary}</span>
          </button>
        {/each}
        {#if few('names', names.length) < names.length}
          <button class="link more" onclick={() => (expanded = [...expanded, 'names'])}>Show {names.length - 3} more</button>
        {/if}
      </div>
    {/if}

    {#if notes.length}
      <h2>Your notes</h2>
      <div class="panel">
        {#each notes.slice(0, few('notes', notes.length)) as n}
          <button class="row" onclick={() => go(n.place)}><strong>{refName(n.place)}</strong><span>{n.note}</span></button>
        {/each}
        {#if few('notes', notes.length) < notes.length}
          <button class="link more" onclick={() => (expanded = [...expanded, 'notes'])}>Show {notes.length - 3} more</button>
        {/if}
      </div>
    {/if}

    {#if entries.length}
      <h2>Dictionary</h2>
      <div class="panel">
        {#each entries.slice(0, few('dict', entries.length, 2)) as e (e.source + e.term)}
          {@const k = `${e.source}|${e.term}`}
          <button class="row" onclick={() => toggle(e)} aria-expanded={open[k] !== undefined}>
            <strong>{e.term} · {e.source}</strong>
          </button>
          {#if open[k] !== undefined}<p class="body">{open[k]}</p>{/if}
        {/each}
        {#if few('dict', entries.length, 2) < entries.length}
          <button class="link more" onclick={() => (expanded = [...expanded, 'dict'])}>Show {entries.length - 2} more</button>
        {/if}
      </div>
    {/if}

    {#if !goTo}
      <h2>{heading}</h2>
      <div class="chips scopes" role="radiogroup" aria-label="Where to look">
        {#each SCOPES as s}
          <button class:on={s === scope} role="radio" aria-checked={s === scope} onclick={() => setScope(s)}>{s}</button>
        {/each}
      </div>
      {#if searching && verses === null}
        <p class="quiet">Looking through the verses…</p>
      {:else if verses === null}
        <button class="link" onclick={findAll}>Search the verses</button>
      {:else if verses.length}
        <ol class="verses">
          {#each verses.slice(0, shown) as id (id)}
            {@const p = fromId(id)}
            <li>
              <button class="row" onclick={() => go(p)}>
                <strong>{refName(p)}</strong>
                <span>
                  {#if texts.has(id)}
                    {#each snippet(texts.get(id) ?? '') as part}{#if part.hit}<mark>{part.text}</mark>{:else}{part.text}{/if}{/each}
                  {:else}…{/if}
                </span>
              </button>
            </li>
          {/each}
        </ol>
        {#if shown < verses.length}
          <button
            class="link more"
            onclick={() => {
              shown += PAGE;
              void more();
            }}>Show more verses</button
          >
        {/if}
      {:else}
        <p class="quiet">No verse has all of these words.</p>
      {/if}
    {/if}
  {/if}
</div>

<style>
  .search {
    max-width: 720px;
    margin: 0 auto;
    padding: var(--space-4) var(--space-5) 120px;
  }
  form {
    position: sticky;
    top: 72px;
    z-index: 5;
    display: flex;
    align-items: center;
    margin-bottom: var(--space-4);
  }
  input {
    flex: 1;
    min-height: 52px;
    padding: 0 52px 0 var(--space-5);
    border-radius: 999px;
    border: 1px solid var(--line);
    background: color-mix(in srgb, var(--raised) 90%, transparent);
    backdrop-filter: blur(12px);
    color: var(--text);
    font: inherit;
    font-size: 1.05rem;
    box-shadow: 0 12px 30px -20px rgb(0 0 0 / 0.6);
    transition: border-color var(--dur-quick), box-shadow var(--dur-quick);
  }
  input:focus {
    outline: none;
    border-color: var(--accent);
    box-shadow: 0 0 0 3px color-mix(in srgb, var(--accent) 30%, transparent);
  }
  input::-webkit-search-cancel-button {
    display: none;
  }
  .clear {
    position: absolute;
    right: 4px;
    width: 44px;
    height: 44px;
    border: none;
    border-radius: 50%;
    background: none;
    color: var(--muted);
    font-size: 1rem;
    cursor: pointer;
  }
  h2 {
    font-family: var(--heading-font), serif;
    font-size: 1.15rem;
    margin: var(--space-5) 0 var(--space-2);
    animation: rise var(--dur-calm) var(--ease-out) both;
  }
  @keyframes rise {
    from {
      opacity: 0;
      transform: translateY(10px);
    }
  }
  .chips {
    display: flex;
    flex-wrap: wrap;
    gap: var(--space-2);
  }
  .chips button {
    min-height: 44px;
    padding: 0 var(--space-4);
    border-radius: 999px;
    border: 1px solid var(--line);
    background: var(--surface);
    color: var(--text);
    font: inherit;
    cursor: pointer;
    transition: border-color var(--dur-quick), color var(--dur-quick);
  }
  .chips button.on {
    border-color: var(--accent);
    color: var(--accent);
    font-weight: 600;
  }
  .scopes {
    flex-wrap: nowrap;
    overflow-x: auto;
    padding-bottom: var(--space-2);
    scrollbar-width: none;
  }
  .scopes button {
    white-space: nowrap;
  }
  .panel,
  .verses {
    display: grid;
    background: color-mix(in srgb, var(--raised) 80%, transparent);
    border: 1px solid var(--line);
    border-radius: var(--radius);
    overflow: hidden;
    animation: rise var(--dur-calm) var(--ease-out) both;
  }
  .verses {
    list-style: none;
    margin: var(--space-2) 0 0;
    padding: 0;
  }
  .verses li + li,
  .panel > * + * {
    border-top: 1px solid color-mix(in srgb, var(--line) 60%, transparent);
  }
  .row {
    display: grid;
    gap: 2px;
    width: 100%;
    min-height: 52px;
    padding: var(--space-3) var(--space-4);
    border: none;
    background: none;
    color: var(--text);
    font: inherit;
    text-align: left;
    cursor: pointer;
    transition: background-color var(--dur-quick);
  }
  .row:hover {
    background: color-mix(in srgb, var(--accent) 8%, transparent);
  }
  .row:disabled {
    cursor: default;
  }
  .row strong {
    font-weight: 600;
  }
  .row span {
    color: var(--muted);
    display: -webkit-box;
    -webkit-line-clamp: 3;
    line-clamp: 3;
    -webkit-box-orient: vertical;
    overflow: hidden;
  }
  .go {
    margin-top: var(--space-2);
    border: 1px solid var(--accent);
    border-radius: var(--radius);
    background: color-mix(in srgb, var(--accent) 10%, transparent);
  }
  .go strong::after {
    content: ' →';
    color: var(--accent);
  }
  mark {
    background: none;
    color: var(--accent);
    font-weight: 700;
  }
  .body {
    margin: 0;
    padding: 0 var(--space-4) var(--space-4);
    white-space: pre-line;
    line-height: 1.6;
  }
  .link {
    min-height: 44px;
    padding: 0 var(--space-4);
    border: none;
    background: none;
    color: var(--accent);
    font: inherit;
    font-weight: 600;
    cursor: pointer;
    text-align: left;
  }
  .quiet {
    color: var(--muted);
  }
  .offer {
    display: grid;
    margin-top: var(--space-4);
  }
  .offer .link {
    padding: 0;
  }
  .offer small {
    color: var(--muted);
  }
  .start p {
    margin-top: var(--space-5);
    line-height: 1.6;
  }
  .urgent {
    margin-top: var(--space-2);
    padding: var(--space-4) var(--space-5);
    border-radius: var(--radius);
    border: 1px solid var(--accent);
    background: color-mix(in srgb, var(--accent) 14%, var(--raised));
    line-height: 1.5;
  }
  .urgent p {
    margin: 0 0 var(--space-3);
  }
  .call {
    display: inline-flex;
    align-items: center;
    min-height: 48px;
    padding: 0 var(--space-5);
    margin-bottom: var(--space-3);
    border-radius: 999px;
    background: var(--accent);
    color: var(--base);
    font-weight: 700;
    text-decoration: none;
  }
  .lines {
    list-style: none;
    padding: 0;
    margin: 0;
    display: grid;
    gap: var(--space-2);
  }
  .lines a {
    color: var(--text);
  }
  .lines small {
    color: var(--muted);
  }
  @media (prefers-reduced-motion: reduce) {
    h2,
    .panel,
    .verses {
      animation: none;
    }
  }
</style>
