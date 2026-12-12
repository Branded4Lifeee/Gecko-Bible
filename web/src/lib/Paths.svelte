<script lang="ts">
  import { t as tr } from './i18n/index.svelte';
  // Study paths, as lib/study/paths_screen.dart: every path, one path and its
  // steps, and one step with its readings, note, things to look into and a
  // question to write about. Answers are kept with the reader's notes.
  import { allEngravings, lexicon, type Book, type Engraving, type LexiconEntry, type Verse } from './data';
  import type { Place } from './settings.svelte';
  import { namesLike, type NameUse } from './search';
  import { onChange, saveStep, startedPaths, type StepRow } from './user/store';
  import { saving } from './user/status.svelte';
  import { studyPaths, bookPath, findPath, readingRange, readingVerses, progress, pathSteps, activePath, setActivePath, type StudyPath, type Look } from './paths';
  import ArtBlock from './ArtBlock.svelte';
  import { at } from './base';
  import Sheet from './Sheet.svelte';

  let {
    books,
    go,
    opened = null,
    step = null,
    onopen,
  }: {
    books: Book[];
    go: (p: Place) => void;
    opened?: string | null;
    step?: number | null;
    onopen: (id: string | null, step?: number | null) => void;
  } = $props();

  let paths: StudyPath[] = $state([]);
  let failed = $state(false);
  let saved: Map<string, Map<number, StepRow>> = $state(new Map());
  let yourBooks: StudyPath[] = $state([]);
  let art: Engraving[] = $state([]);

  async function refresh() {
    const all = await studyPaths();
    paths = all;
    const ids = new Set([...(await startedPaths()), (await activePath()) ?? '']);
    const own = [...ids].filter((id) => id.startsWith('book.')).map((id) => findPath(all, books, id)).filter((p): p is StudyPath => !!p);
    yourBooks = own;
    const next = new Map<string, Map<number, StepRow>>();
    for (const p of [...all, ...own, ...(opened?.startsWith('book.') ? [findPath(all, books, opened)!].filter(Boolean) : [])]) next.set(p.id, await pathSteps(p.id));
    saved = next;
  }
  $effect(() => {
    void opened;
    refresh().catch(() => (failed = true));
  });
  $effect(() => onChange((what) => what === 'steps' && void refresh()));
  allEngravings().then((a) => (art = a), () => {});

  const path = $derived(opened ? findPath(paths, books, opened) : null);
  const groups = $derived([...new Set(paths.map((p) => p.group))]);
  const stepsOf = (p: StudyPath) => saved.get(p.id) ?? new Map<number, StepRow>();

  function openStep(p: StudyPath, i: number) {
    void setActivePath(p.id);
    onopen(p.id, i);
  }

  // Choosing a book to take a chapter at a time.
  let choosing = $state(false);
  function chooseBook(b: Book) {
    choosing = false;
    const p = bookPath(b);
    void setActivePath(p.id);
    onopen(p.id, 0);
  }

  // One step.
  let readings: { reading: string; verses: Verse[]; place: Place | null; art: Engraving[] }[] = $state([]);
  let answer = $state('');
  let answerFor = '';
  $effect(() => {
    const p = path;
    const i = step;
    if (!p || i == null || !p.steps[i]) return;
    const s = p.steps[i];
    const key = `${p.id}|${i}`;
    if (answerFor !== key) {
      answerFor = key;
      answer = stepsOf(p).get(i)?.answer ?? '';
      void pathSteps(p.id).then((m) => answerFor === key && (answer = m.get(i)?.answer ?? ''));
    }
    void Promise.all(
      s.read.map(async (reading) => {
        const r = readingRange(books, reading);
        const pics = r ? art.filter((a) => a.book === r.place.book && a.chapter === r.place.chapter && a.from <= r.to && a.to >= r.from) : [];
        return { reading, verses: await readingVerses(books, reading).catch(() => []), place: r?.place ?? null, art: pics };
      }),
    ).then((rs) => (readings = rs));
  });

  let typing: ReturnType<typeof setTimeout> | undefined;
  function write(p: StudyPath, i: number) {
    clearTimeout(typing);
    const text = answer;
    typing = setTimeout(() => saving(saveStep(p.id, i, { answer: text })), 400);
  }

  async function done(p: StudyPath, i: number) {
    clearTimeout(typing);
    await saving(saveStep(p.id, i, { done: true, answer }));
    if (i + 1 >= p.steps.length) onopen(p.id, null);
    else onopen(p.id, i + 1);
  }

  // Looking closer, in a sheet that keeps the step where it is.
  let sheet = $state(false);
  let look: Look | null = $state(null);
  let lookVerses: { title: string; verses: Verse[]; place: Place | null }[] = $state([]);
  let lookWord: LexiconEntry | null = $state(null);
  let lookPlace: NameUse | null = $state(null);
  async function openLook(l: Look) {
    look = l;
    lookVerses = [];
    lookWord = null;
    lookPlace = null;
    sheet = true;
    if (l[0] === 'word') lookWord = await lexicon(l[2]);
    else if (l[0] === 'place') lookPlace = (await namesLike(l[1])).find((n) => n.kind === 'Place' && n.name === l[1]) ?? null;
    else {
      const refs = l[0] === 'compare' ? [l[2], l[3]] : [l[1]];
      lookVerses = await Promise.all(
        refs.map(async (ref) => ({ title: ref, verses: await readingVerses(books, ref).catch(() => []), place: readingRange(books, ref)?.place ?? null })),
      );
    }
  }
  const lookLabel = (l: Look) => (l[0] === 'place' ? `${l[1]} on the map` : l[1]);
  const ICONS: Record<Look[0], string> = { word: 'α', place: '⌖', compare: '⇆', verse: '↗' };
</script>

{#snippet verses(vs: Verse[])}
  <p class="verses">
    {#each vs as v}
      {#if v.label === '0'}<em class="title">{v.english}</em><br />{:else}<sup>{v.label}</sup> {v.english}{' '}{/if}
    {/each}
  </p>
{/snippet}

<div class="paths">
  {#if failed}
    <p class="quiet">{tr('The study paths could not be loaded. Check the connection and try again.')}</p>
  {:else if path && step != null && path.steps[step]}
    {@const s = path.steps[step]}
    {@const last = step + 1 === path.steps.length}
    <button class="back" onclick={() => onopen(path.id, null)}>‹ {path.title}</button>
    <p class="count">{tr('Step {n} of {all}', { n: step + 1, all: path.steps.length })}</p>
    {#key `${path.id}|${step}`}
      <article class="step">
        <h1>{s.title}</h1>
        {#if s.note}<p class="note">{s.note}</p>{/if}
        {#each readings as r}
          <div class="reading">
            <h2>{r.reading}</h2>
            {#if r.place}<button class="link" onclick={() => r.place && go(r.place)}>{tr('Open in the reader')}</button>{/if}
          </div>
          {@render verses(r.verses)}
          {#each r.art as a (a.n)}<ArtBlock art={a} />{/each}
        {/each}
        {#if s.looks.length}
          <h3>{tr('Look closer')}</h3>
          <div class="chips">
            {#each s.looks as l}<button onclick={() => openLook(l)}><span aria-hidden="true">{ICONS[l[0]]}</span>{lookLabel(l)}</button>{/each}
          </div>
        {/if}
        {#if s.question}
          <h3>{tr('To think about')}</h3>
          <p class="question">{s.question}</p>
          <label class="answer">
            <span class="sr">{tr('Your answer')}</span>
            <textarea rows="3" placeholder={tr('Write if you like')} bind:value={answer} oninput={() => write(path, step!)}></textarea>
            <small>{tr('Saved on this device with your notes.')}</small>
          </label>
        {/if}
        <button class="primary" onclick={() => done(path, step!)}>✓ {last ? tr('Done, finish') : tr('Done, next step')}</button>
      </article>
    {/key}
  {:else if path}
    {@const saved = stepsOf(path)}
    {@const p = progress(saved, path)}
    {@const all = path.steps.length}
    <button class="back" onclick={() => onopen(null)}>‹ {tr('Study paths')}</button>
    <h1>{path.title}</h1>
    {#if path.opening}<p class="note">{path.opening}</p>{/if}
    <div class="bar" role="progressbar" aria-valuemin="0" aria-valuemax={all} aria-valuenow={p.done}><span style="width: {(p.done / all) * 100}%"></span></div>
    <p class="small">{tr('{n} of {all} done', { n: p.done, all })}</p>
    <button class="primary" onclick={() => openStep(path, p.next === all ? 0 : p.next)}>
      {p.done === 0 ? tr('Start') : p.next === all ? tr('Go through it again') : tr('Continue')}
    </button>
    <ol class="steps">
      {#each path.steps as st, i}
        <li>
          <button onclick={() => openStep(path, i)}>
            <span class="dot" class:done={saved.get(i)?.done}>{saved.get(i)?.done ? '✓' : i + 1}</span>
            <span><strong>{st.title}</strong>{#if st.read.length}<small>{st.read.join(', ')}</small>{/if}</span>
          </button>
        </li>
      {/each}
    </ol>
  {:else}
    <h1>{tr('Study paths')}</h1>
    <p class="note">{tr('Short readings in order, each with something to think about. Go at your own pace.')}</p>
    {#if yourBooks.length}
      <h2>{tr('Your books')}</h2>
      {@render list(yourBooks)}
    {/if}
    {#each groups as g}
      <h2>{g}</h2>
      {@render list(paths.filter((p) => p.group === g))}
    {/each}
    <h2>{tr('Any book')}</h2>
    <button class="row" onclick={() => (choosing = true)}>
      <strong>{tr('Study a book chapter by chapter')}</strong>
      <span>{tr('Choose a book and where to start')}</span>
    </button>
  {/if}
</div>

{#snippet list(ps: StudyPath[])}
  {#each ps as p (p.id)}
    {@const pr = progress(stepsOf(p), p)}
    {@const all = p.steps.length}
    <button class="row" onclick={() => onopen(p.id, null)}>
      <strong>{p.title}</strong>
      <span class:on={pr.done > 0}>{pr.done === 0 ? tr('{n} steps', { n: all }) : pr.done === all ? tr('Finished') : tr('{n} of {all} done', { n: pr.done, all })}</span>
    </button>
  {/each}
{/snippet}

<Sheet bind:open={choosing} label={tr('Choose a book')}>
  <h2 class="sheet-title">{tr('Choose a book')}</h2>
  <div class="books">
    {#each books as b (b.id)}<button onclick={() => chooseBook(b)}>{b.name}</button>{/each}
  </div>
</Sheet>

<Sheet bind:open={sheet} label={look ? lookLabel(look) : tr('Look closer')}>
  {#if look}
    <h2 class="sheet-title">{lookLabel(look)}</h2>
    {#if look[0] === 'word'}
      {#if lookWord}
        <p class="lemma">{lookWord.lemma} <span>{lookWord.translit}</span></p>
        <p class="gloss">{lookWord.gloss}</p>
        {#if lookWord.definition}<p class="def">{lookWord.definition.replace(/^__/gm, '   ')}</p>{/if}
      {:else}
        <p class="quiet">…</p>
      {/if}
    {:else if look[0] === 'place'}
      {#if lookPlace}
        {@const lp = lookPlace}
        <p>{lp.summary}</p>
        {#if lp.lat != null && lp.lon != null}
          <a class="link" href={at(`maps/${lp.id}`)}>{tr('See it on the map')}</a>
        {/if}
        {#if lp.first}<button class="link" onclick={() => { sheet = false; lp.first && go(lp.first); }}>{tr('Where it is first named')}</button>{/if}
      {:else}
        <p class="quiet">…</p>
      {/if}
    {:else}
      {#each lookVerses as lv}
        {#if look[0] === 'compare'}<h3>{lv.title}</h3>{/if}
        {#if lv.verses.length}{@render verses(lv.verses)}{:else}<p class="quiet">{tr('This passage is not in the reader.')}</p>{/if}
        {#if lv.place}<button class="link" onclick={() => { sheet = false; lv.place && go(lv.place); }}>{tr('Open in the reader')}</button>{/if}
      {/each}
    {/if}
  {/if}
</Sheet>

<style>
  .paths {
    max-width: 720px;
    margin: 0 auto;
    padding: var(--space-4) var(--space-5) 140px;
  }
  h1 {
    font-family: var(--heading-font), serif;
    font-size: clamp(2rem, 8vw, 3rem);
    margin: var(--space-2) 0 var(--space-3);
    line-height: 1.12;
  }
  h2 {
    font-size: 0.85rem;
    letter-spacing: 0.06em;
    text-transform: uppercase;
    color: var(--muted);
    margin: var(--space-6) 0 var(--space-1);
  }
  h3 {
    font-size: 1rem;
    margin: var(--space-6) 0 var(--space-2);
  }
  .note {
    line-height: 1.55;
  }
  .small,
  .quiet,
  .count {
    color: var(--muted);
    font-size: 0.88rem;
  }
  .count {
    margin: 0;
  }
  .row {
    display: grid;
    gap: 2px;
    width: 100%;
    padding: var(--space-3) 0;
    border: none;
    border-bottom: 1px solid color-mix(in srgb, var(--line) 60%, transparent);
    background: none;
    color: var(--text);
    font: inherit;
    text-align: left;
    cursor: pointer;
  }
  .row strong {
    font-family: Spectral, serif;
    font-size: 1.12rem;
  }
  .row span {
    color: var(--muted);
  }
  .row span.on {
    color: var(--accent);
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
    text-decoration: none;
    display: inline-flex;
    align-items: center;
    margin-right: var(--space-4);
  }
  .bar {
    height: 4px;
    border-radius: 2px;
    background: color-mix(in srgb, var(--line) 70%, transparent);
    overflow: hidden;
    margin-top: var(--space-4);
  }
  .bar span {
    display: block;
    height: 100%;
    background: var(--accent);
    transition: width 0.5s ease;
  }
  .primary {
    width: 100%;
    min-height: 50px;
    margin: var(--space-4) 0;
    border: none;
    border-radius: 999px;
    background: var(--accent);
    color: var(--base);
    font: inherit;
    font-weight: 700;
    cursor: pointer;
  }
  .steps {
    list-style: none;
    padding: 0;
    margin: 0;
  }
  .steps button {
    display: flex;
    gap: var(--space-3);
    align-items: center;
    width: 100%;
    padding: var(--space-3) 0;
    border: none;
    border-bottom: 1px solid color-mix(in srgb, var(--line) 50%, transparent);
    background: none;
    color: var(--text);
    font: inherit;
    text-align: left;
    cursor: pointer;
  }
  .steps strong {
    display: block;
  }
  .steps small {
    color: var(--muted);
  }
  .dot {
    flex: none;
    display: grid;
    place-items: center;
    width: 28px;
    height: 28px;
    border-radius: 50%;
    border: 1px solid var(--line);
    font-size: 0.78rem;
  }
  .dot.done {
    background: var(--accent);
    border-color: var(--accent);
    color: var(--base);
    font-weight: 700;
  }
  .step {
    animation: rise 0.35s ease-out;
  }
  .reading {
    display: flex;
    justify-content: space-between;
    align-items: center;
    gap: var(--space-3);
    margin-top: var(--space-5);
  }
  .reading h2 {
    margin: 0;
  }
  .verses {
    font-family: Spectral, serif;
    font-size: 1.1rem;
    line-height: 1.65;
  }
  .verses sup {
    color: var(--accent);
    font-weight: 700;
    font-size: 0.7rem;
  }
  .verses .title {
    color: var(--muted);
  }
  .chips {
    display: flex;
    flex-wrap: wrap;
    gap: 8px;
  }
  .chips button {
    display: inline-flex;
    gap: 8px;
    align-items: center;
    min-height: 40px;
    padding: 0 14px;
    border: 1px solid var(--line);
    border-radius: 999px;
    background: none;
    color: var(--text);
    font: inherit;
    font-size: 0.92rem;
    cursor: pointer;
  }
  .chips span {
    color: var(--accent);
  }
  .question {
    font-family: Spectral, serif;
    font-size: 1.2rem;
    margin: 0 0 var(--space-3);
  }
  .answer textarea {
    width: 100%;
    box-sizing: border-box;
    padding: var(--space-3);
    border: 1px solid var(--line);
    border-radius: 16px;
    background: color-mix(in srgb, var(--base) 70%, transparent);
    color: var(--text);
    font: inherit;
    line-height: 1.5;
    resize: vertical;
  }
  .answer small {
    display: block;
    color: var(--muted);
    margin-top: 4px;
  }
  .sr {
    position: absolute;
    width: 1px;
    height: 1px;
    overflow: hidden;
    clip-path: inset(50%);
  }
  .sheet-title {
    font-family: var(--heading-font), serif;
    font-size: 1.4rem;
    text-transform: none;
    letter-spacing: 0;
    color: var(--text);
    margin: 0 0 var(--space-3);
  }
  .books {
    display: grid;
    grid-template-columns: repeat(auto-fill, minmax(140px, 1fr));
    gap: 6px;
    max-height: 60vh;
    overflow: auto;
  }
  .books button {
    min-height: 44px;
    padding: 0 10px;
    border: 1px solid color-mix(in srgb, var(--line) 60%, transparent);
    border-radius: 12px;
    background: none;
    color: var(--text);
    font: inherit;
    text-align: left;
    cursor: pointer;
  }
  .lemma {
    font-size: 1.6rem;
    margin: 0;
  }
  .lemma span {
    font-size: 1rem;
    color: var(--muted);
  }
  .gloss {
    color: var(--accent);
    font-weight: 600;
  }
  .def {
    white-space: pre-line;
    line-height: 1.5;
    max-height: 45vh;
    overflow: auto;
  }
  @keyframes rise {
    from {
      opacity: 0;
      transform: translateY(8px);
    }
  }
  @media (prefers-reduced-motion: reduce) {
    .step {
      animation: none;
    }
  }
</style>
