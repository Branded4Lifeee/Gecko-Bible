<script lang="ts">
  import { t as tr } from './i18n/index.svelte';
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
  import { manifest, translated, TRANSLATIONS, load } from './data';
  import { dictionary, entryBody, type Entry } from './search';
  import { getMark, onChange } from './user/store';
  import { notesAt, intro, introFacts, isRange, noteLabel, TYNDALE_CREDIT, type StudyNote, type BookIntro } from './tyndale';
  import { differences } from './diff';
  import { SECTION_NOTES, DATE_NOTE, EDITOR_LINK_NOTE, acceptance } from './sections';
  import TyndaleText from './TyndaleText.svelte';
  import type { Place } from './settings.svelte';
  import { at } from './base';
  import { stripBooks, chapterCounts, byBook, bars, wordPlaces } from './spread';

  let {
    open = $bindable(false),
    books,
    book,
    chapter,
    verse,
    label,
    lang,
    text = '',
    held = [],
    go,
  }: {
    open: boolean;
    books: Book[];
    book: number;
    chapter: number;
    verse: number;
    label: string;
    lang: Lang;
    text?: string;
    held?: string[];
    go: (p: Place) => void;
  } = $props();

  let ws: Word[] = $state([]);
  let refs: CrossRef[] = $state([]);
  let mh: string | null = $state(null);
  let jfb: string | null = $state(null);
  let names: { named: Name[]; guessed: Name[] } = $state({ named: [], guessed: [] });
  let loaded = $state(false);
  let note = $state('');
  let others: { code: string; title: string; text: string }[] = $state([]);
  let marked = $state(true);
  let studyNotes: StudyNote[] = $state([]);
  let bookIntro: BookIntro | null = $state(null);
  let showIntro = $state(false);
  let cited: { book: number; chapter: number; verse: number; whole: boolean; text: string }[] = $state([]);
  let definable: string[] = $state([]);
  let defined: { word: string; entries: { e: Entry; body: string }[] } | null = $state(null);
  const bookInfo = $derived(books.find((b) => b.id === book));

  let word: Word | null = $state(null);
  let entry: LexiconEntry | null = $state(null);
  let uses: { book: number; chapter: number; verse: number }[] = $state([]);
  let showUses = $state(40);
  // The same word across the whole Bible: a strip of every chapter, the books, and the places named.
  let only: number | null = $state(null);
  let places: { name: Name; n: number }[] = $state([]);
  const strip = $derived(uses.length ? bars(stripBooks(books, uses), chapterCounts(uses), 1000) : []);
  const usedBooks = $derived(byBook(uses, books));
  const listed = $derived(only == null ? uses : uses.filter((u) => u.book === only));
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
    showIntro = false;
    defined = null;
    Promise.all([
      loadWords(...at),
      crossRefs(...at),
      commentary('mh', ...at),
      commentary('jfb', ...at),
      namesIn(...at),
      otherTranslations(...at),
      notesAt(...at).catch(() => []),
      intro(book).catch(() => null),
      citedBy(...at).catch(() => []),
      getMark(...at),
    ]).then(([w, r, m, j, n, o, sn, bi, c, mk]) => {
      ws = w;
      refs = r;
      mh = m;
      jfb = j;
      names = n;
      others = o;
      studyNotes = sn;
      bookIntro = bi;
      cited = c;
      note = mk.note;
      loaded = true;
    });
    findDefinable(text).then((d) => (definable = d));
    return onChange((what) => {
      if (what === 'marks') getMark(...at).then((mk) => (note = mk.note));
    });
  });

  async function otherTranslations(b: number, c: number, v: number) {
    const m = await manifest();
    const found = await Promise.all(
      Object.keys(TRANSLATIONS)
        .filter((code) => m.translations[code] && !held.includes(code))
        .map(async (code) => ({ code, title: TRANSLATIONS[code].title, text: (await translated(code, b, c).catch(() => new Map<number, string>())).get(v) ?? '' })),
    );
    return found.filter((t) => t.text);
  }

  // Where the ancient writings point at this verse (citedBy in the app).
  async function citedBy(b: number, c: number, v: number) {
    const all = await load<Record<string, [number, number, number, number, number][]>>(`cited/${b}.json`).catch(() => ({}) as Record<string, never>);
    const seen = new Set<string>();
    const found: { book: number; chapter: number; verse: number; whole: boolean }[] = [];
    for (const [from, to, fb, fc, fv] of all[String(c)] ?? []) {
      if (v < from || v > to) continue;
      const k = `${fb}.${fc}.${fv < 0 ? 'w' : fv}`;
      if (seen.has(k)) continue;
      seen.add(k);
      found.push({ book: fb, chapter: fc, verse: Math.max(fv, 0), whole: fv < 0 });
    }
    found.sort((x, y) => x.book - y.book || x.chapter - y.chapter || x.verse - y.verse);
    return Promise.all(found.map(async (f) => ({ ...f, text: await verseText(f.book, f.chapter, f.whole ? 1 : f.verse).catch(() => '') })));
  }

  // Words of the verse that the dictionaries explain (definable in the app).
  const COMMON = new Set(['the', 'and', 'for', 'but', 'not', 'you', 'all', 'was', 'his', 'her', 'him', 'she', 'they', 'them', 'that', 'this', 'with', 'from', 'have', 'who', 'are', 'one', 'when', 'then', 'will', 'shall', 'say', 'said']);
  async function findDefinable(t: string): Promise<string[]> {
    const found = new Map<string, string>();
    for (const word of t.match(/[A-Za-z]+/g) ?? []) {
      const k = word.toLowerCase();
      if (k.length < 3 || COMMON.has(k) || found.has(k)) continue;
      const entries = await dictionary(k, 6).catch(() => []);
      if (entries.some((e) => e.term.toLowerCase() === k)) found.set(k, word);
    }
    return [...found.values()];
  }

  async function define(word: string) {
    if (defined?.word === word) {
      defined = null;
      return;
    }
    const entries = (await dictionary(word.toLowerCase(), 6)).filter((e) => e.term.toLowerCase() === word.toLowerCase());
    defined = { word, entries: await Promise.all(entries.map(async (e) => ({ e, body: await entryBody(e) }))) };
  }

  // Where the word is used again in this chapter, lit in the text behind the panel.
  const here = $derived(uses.filter((u) => u.book === book && u.chapter === chapter && u.verse !== verse).map((u) => u.verse));
  $effect(() => {
    const marked = here.map((n) => document.querySelector<HTMLElement>(`.verse[data-v="${n}"]`)).filter((e): e is HTMLElement => !!e);
    marked.forEach((e) => e.setAttribute('data-hit', ''));
    return () => marked.forEach((e) => e.removeAttribute('data-hit'));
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
      only = null;
      places = [];
      const found = await wordPlaces(u, namesIn).catch(() => []);
      if (word === w) places = found;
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

<Sheet bind:open docked label={tr('Study {place}', { place: `${bookName(book)} ${chapter}:${label}` })}>
  <h2>{bookName(book)} {chapter}:{label}</h2>
  {#if !loaded}
    <p class="quiet">{tr('Opening…')}</p>
  {:else}
    {#if note}
      <section>
        <h3>{tr('Your note')}</h3>
        <p class="note">{note}</p>
      </section>
    {/if}

    {#if others.length}
      <section>
        <h3>{tr('Other translations')}</h3>
        <label class="toggle"><input type="checkbox" bind:checked={marked} /> {tr('Mark where they differ')}</label>
        {#each others as t (t.code)}
          <p class="other">
            <small>{t.title}</small>
            {#if marked && text}{#each differences(text, t.text) as [w, differs]}<span class:differs>{w}</span>{' '}{/each}{:else}{t.text}{/if}
          </p>
        {/each}
      </section>
    {/if}

    {#if studyNotes.length}
      <section>
        <h3>{tr('Study notes')}</h3>
        {#each studyNotes as n (noteLabel(n))}
          {#if !isRange(n)}
            <TyndaleText body={n.body} go={open_} />
          {:else}
            <details class="range">
              <summary>{tr('On {place}', { place: `${bookName(book)} ${noteLabel(n)}` })}</summary>
              <TyndaleText body={n.body} go={open_} />
            </details>
          {/if}
        {/each}
        <p class="credit">{TYNDALE_CREDIT}</p>
      </section>
    {/if}

    {#if bookInfo}
      <section>
        <h3>{tr('About {book}', { book: bookInfo.name })}</h3>
        {#if bookInfo.date}<p>{tr('Written: {date}', { date: bookInfo.date })}</p><p class="small">{DATE_NOTE}</p>{/if}
        {#if bookInfo.intro}<p>{bookInfo.intro}</p>{/if}
        <p>{bookInfo.section}. {SECTION_NOTES[bookInfo.section] ?? ''}</p>
        <p class="small">{acceptance(bookInfo)}</p>
        {#if bookIntro}
          <button class="more" aria-expanded={showIntro} onclick={() => (showIntro = !showIntro)}>{showIntro ? tr('Hide the full introduction') : tr('Read the full introduction')}</button>
          {#if showIntro}
            <dl class="facts">
              {#each introFacts(bookIntro) as [k, v]}<dt>{k}</dt><dd>{v}</dd>{/each}
            </dl>
            <TyndaleText body={bookIntro.body} go={open_} />
            <p class="credit">{TYNDALE_CREDIT}</p>
          {/if}
        {/if}
      </section>
    {/if}

    {#if ws.length}
      <section>
        <h3>{tr('The words')}</h3>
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
            {#if here.length}<p class="here">{tr('Also in this chapter, lit in the text: {verses}.', { verses: here.map((n) => tr('verse {n}', { n })).join(', ') })}</p>{/if}
            {#if uses.length}
              <h4>{uses.length === 1 ? tr('Used in 1 verse') : tr('Used in {n} verses', { n: uses.length })}</h4>
              <p class="quiet small">{tr('Across the whole Bible, from Genesis to Revelation:')}</p>
              <svg class="strip" viewBox="0 0 1000 44" preserveAspectRatio="none" role="img" aria-label={tr('Where this word is used, from Genesis to Revelation')}>
                {#each strip as b (`${b.book}.${b.chapter}`)}
                  {#if b.n}
                    <rect x={b.x} y="0" width={Math.max(b.w, 1.2)} height="44" fill="var(--accent)" opacity={b.level} onclick={() => open_({ book: b.book, chapter: b.chapter })} role="presentation"><title>{bookName(b.book)} {b.chapter}: {b.n}</title></rect>
                  {:else}
                    <rect x={b.x} y="18" width={b.w} height="8" fill="var(--line)" opacity="0.5" />
                  {/if}
                {/each}
              </svg>
              <div class="ends quiet small" aria-hidden="true"><span>{bookName(strip[0]?.book ?? 1)}</span><span>{bookName(strip.at(-1)?.book ?? 1)}</span></div>
              <div class="chips books" role="group" aria-label={tr('Books that use it')}>
                <button aria-pressed={only == null} onclick={() => { only = null; showUses = 40; }}>{tr('All')}</button>
                {#each usedBooks as ub (ub.book.id)}
                  <button aria-pressed={only === ub.book.id} onclick={() => { only = ub.book.id; showUses = 400; }}>{ub.book.name} {ub.n}</button>
                {/each}
              </div>
              {#if places.length}
                <p class="quiet small">{tr('Places named in these verses')}</p>
                <div class="chips">
                  {#each places.slice(0, 8) as p (p.name.id)}<a class="chip" href={at(`maps/${p.name.id}`)}>⌖ {p.name.name.replaceAll('_', ' ')} {p.n}</a>{/each}
                </div>
              {/if}
              <ul class="refs compact">
                {#each listed.slice(0, showUses) as u}
                  <li><button class="link" onclick={() => open_(u)}>{refName(u)}</button></li>
                {/each}
              </ul>
              {#if listed.length > showUses}<button class="more" onclick={() => (showUses += 120)}>{tr('Show more')}</button>{/if}
            {/if}
            <p class="code">{word.strong}</p>
          </div>
        {/if}
      </section>
    {/if}

    {#if definable.length}
      <section>
        <h3>{tr('Dictionary')}</h3>
        <div class="chips">
          {#each definable as w}
            <button class:on={defined?.word === w} aria-expanded={defined?.word === w} onclick={() => define(w)}>{w}</button>
          {/each}
        </div>
        {#if defined}
          {#each defined.entries as { e, body }}
            <h4>{e.term} · {e.source}</h4>
            <p class="comment">{body}</p>
          {/each}
        {/if}
      </section>
    {/if}

    {#if refs.length}
      <section>
        <h3>{tr('Cross-references')} <small>{refs.length}</small></h3>
        <ul class="refs">
          {#each refs.slice(0, showRefs) as r}
            {@const k = `${r.book}.${r.chapter}.${r.verse}.${r.end}`}
            <li>
              <div class="ref">
                <button class="link" onclick={() => preview(r)} aria-expanded={previews[k] !== undefined}>{refName(r)}</button>
                <button class="go" onclick={() => open_(r)} aria-label={tr('Open {place}', { place: refName(r) })}>›</button>
              </div>
              {#if previews[k] !== undefined}<p class="preview">{previews[k]}</p>{/if}
            </li>
          {/each}
        </ul>
        {#if refs.length > showRefs}<button class="more" onclick={() => (showRefs = refs.length)}>{tr('Show all {n}', { n: refs.length })}</button>{/if}
      </section>
    {/if}

    {#if cited.length}
      <section>
        <h3>{tr('In other ancient writings')} <small>{cited.length}</small></h3>
        <p class="small">{EDITOR_LINK_NOTE}</p>
        <ul class="refs">
          {#each cited as c}
            <li>
              <button class="cite" onclick={() => open_({ book: c.book, chapter: c.chapter, verse: c.whole ? undefined : c.verse })}>
                <b>{bookName(c.book)} {c.chapter}{c.whole ? ` (${tr('whole chapter')})` : `:${c.verse}`}</b>
                {#if books.find((x) => x.id === c.book)?.date}<small> · {books.find((x) => x.id === c.book)?.date}</small>{/if}
                {#if c.text}<span>{c.text}</span>{/if}
              </button>
            </li>
          {/each}
        </ul>
      </section>
    {/if}

    {#if names.named.length || names.guessed.length}
      <section>
        <h3>{tr('People and places')}</h3>
        <div class="chips">
          {#each [...names.named, ...names.guessed] as n (n.id)}
            <button class:on={person === n} class:guess={names.guessed.includes(n)} onclick={() => (person = person === n ? null : n)}>
              {n.name}<small>{n.kind}</small>
            </button>
          {/each}
        </div>
        {#if person}<p class="summary">{person.summary}{#if names.guessed.includes(person)} <i>({tr('probably meant here')})</i>{/if}</p>{/if}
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

    {#if !ws.length && !refs.length && !mh && !jfb && !names.named.length && !studyNotes.length && !others.length}
      <p class="quiet">{tr('There is no study material for this verse yet.')}</p>
    {/if}
  {/if}
</Sheet>

<style>
  .note { white-space: pre-wrap; }
  .toggle { display: flex; align-items: center; gap: var(--space-2); min-height: 44px; color: var(--muted); }
  .toggle input { width: 20px; height: 20px; accent-color: var(--accent); }
  .other { font-family: var(--reading-font); font-size: 1.05rem; line-height: 1.55; margin: 0 0 var(--space-3); }
  .other small { display: block; font-family: var(--ui-font); font-size: 0.8rem; color: var(--accent); }
  .differs { background: color-mix(in srgb, var(--accent) 24%, transparent); border-radius: 3px; }
  .range summary { cursor: pointer; color: var(--accent); font-weight: 600; min-height: 44px; display: flex; align-items: center; }
  .credit, .small { font-size: 0.8rem; color: var(--muted); }
  .facts { display: grid; grid-template-columns: auto 1fr; gap: var(--space-1) var(--space-3); margin: var(--space-3) 0; }
  .facts dt { font-weight: 600; }
  .facts dd { margin: 0; }
  .cite { display: grid; gap: 2px; text-align: left; width: 100%; padding: var(--space-2) 0; background: none; border: none; color: var(--text); font: inherit; cursor: pointer; }
  .cite b { color: var(--accent); font-weight: 600; }
  .cite span { color: var(--muted); display: -webkit-box; -webkit-line-clamp: 3; line-clamp: 3; -webkit-box-orient: vertical; overflow: hidden; }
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
  .here { color: var(--accent); margin: var(--space-2) 0; }
  .strip { display: block; width: 100%; height: 44px; margin-top: var(--space-1); cursor: pointer; }
  .ends { display: flex; justify-content: space-between; margin: 2px 0 var(--space-2); }
  .small { font-size: 0.82rem; }
  .books { max-height: 7.5em; overflow-y: auto; }
  .chip { display: inline-flex; align-items: center; min-height: 34px; padding: 0 var(--space-3); border-radius: 999px; border: 1px solid var(--line); color: var(--accent); text-decoration: none; font-size: 0.88rem; }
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
  .chips button[aria-pressed='true'],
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
