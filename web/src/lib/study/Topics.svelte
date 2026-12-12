<script lang="ts">
  import { t as tr } from '../i18n/index.svelte';
  // Topics (lib/study/topics_screen.dart): Nave's Topical Bible.
  import { load, chapter, type Book } from '../data';
  import { themeSteps, stepVerses, type ThemeStep } from '../theme';
  import type { Place } from '../settings.svelte';

  import { fromTheme, saveStudy } from '../studies';
  let { books, go, opened = null, onopen, openStudy }: { books: Book[]; go: (p: Place) => void; opened?: string | null; onopen: (k: string | null) => void; openStudy?: (id: string) => void } = $props();
  async function makeStudy() {
    if (!topic || !openStudy) return;
    const s = await saveStudy(fromTheme(topic[1], steps));
    openStudy(s.id);
  }
  let all: [number, string][] = $state([]);
  load<[number, string][]>('topics/index.json').then((t) => (all = t));
  let query = $state('');
  let limit = $state(80);

  const found = $derived.by(() => {
    const q = query.trim().toLowerCase();
    if (!q) return all;
    const first: [number, string][] = [], word: [number, string][] = [], inside: [number, string][] = [];
    for (const t of all) {
      const term = t[1].toLowerCase();
      if (term.startsWith(q)) first.push(t);
      else if (term.includes(` ${q}`) || term.includes(`-${q}`)) word.push(t);
      else if (term.includes(q)) inside.push(t);
    }
    return [...first, ...word, ...inside];
  });

  const topic = $derived(opened ? (all.find(([id]) => String(id) === opened) ?? null) : null);
  type Part = [number, string, string, string];
  let parts: Part[] | null = $state(null);
  $effect(() => {
    const t = topic;
    parts = null;
    if (t) load<Record<string, Part[]>>(`topics/${Math.floor(t[0] / 100)}.json`).then((s) => (parts = s[String(t[0])] ?? []));
  });

  type Passage = { book: number; chapter: number; verse: number; endChapter: number; endVerse: number };
  function passages(refs: string): Passage[] {
    return refs
      .split(' ')
      .filter(Boolean)
      .map((text) => {
        const ends = text.split('-');
        const [book, chapter, verse] = ends[0].split('.').map(Number);
        const [endChapter, endVerse] = ends.length > 1 ? ends[1].split('.').map(Number) : [chapter, verse];
        return { book, chapter, verse, endChapter, endVerse };
      });
  }
  function label(p: Passage) {
    const name = books.find((b) => b.id === p.book)?.name ?? '';
    if (p.verse === 0) return p.endChapter === p.chapter ? `${name} ${p.chapter}` : `${name} ${p.chapter}-${p.endChapter}`;
    if (p.endChapter !== p.chapter) return p.endVerse === 0 ? `${name} ${p.chapter}:${p.verse}-${p.endChapter}` : `${name} ${p.chapter}:${p.verse}-${p.endChapter}:${p.endVerse}`;
    return p.endVerse === p.verse || p.endVerse === 0 ? `${name} ${p.chapter}:${p.verse}` : `${name} ${p.chapter}:${p.verse}-${p.endVerse}`;
  }
  // Follow a theme: step through every passage of the topic in Bible order.
  let following = $state(false);
  let step = $state(0);
  const steps = $derived(parts ? themeSteps(parts, books.map((b) => b.id)) : []);
  let shown: { n: string; text: string }[] | null = $state(null);
  const keyOf = (id: number) => `b4l.theme.${id}`;
  function follow() {
    const saved = Number(localStorage.getItem(keyOf(topic![0])) ?? 0);
    step = Number.isFinite(saved) && saved < steps.length ? saved : 0;
    following = true;
  }
  function move(by: number) {
    step = Math.min(steps.length - 1, Math.max(0, step + by));
    localStorage.setItem(keyOf(topic![0]), String(step));
  }
  $effect(() => {
    const s: ThemeStep | undefined = following ? steps[step] : undefined;
    shown = null;
    if (!s) return;
    chapter(s.book, Math.max(1, s.chapter)).then((verses) => {
      if (steps[step] !== s) return;
      const numbered = verses.filter((v) => v.label !== '0');
      const last = Number(numbered.at(-1)?.label ?? 1);
      const wanted = new Set(stepVerses(s, last).map(String));
      shown = numbered.filter((v) => wanted.has(v.label)).map((v) => ({ n: v.label, text: v.english }));
    });
  });
  $effect(() => {
    if (!topic) following = false;
  });
  function onkey(e: KeyboardEvent) {
    if (!following || (e.target as HTMLElement)?.closest('input, textarea')) return;
    if (e.key === 'ArrowRight') move(1);
    if (e.key === 'ArrowLeft') move(-1);
  }

  const named = (term: string) => all.find(([, t]) => t.toLowerCase() === term.trim().toLowerCase());
</script>

<svelte:window onkeydown={onkey} />

<div class="pg">
  {#if topic && following && steps.length}
    {@const s = steps[step]}
    <button class="back" onclick={() => (following = false)}>‹ {topic[1]}</button>
    <h1>{topic[1]}</h1>
    <p class="quiet">{tr('Passage {n} of {all}, in the order of the books', { n: step + 1, all: steps.length })}</p>
    <div class="bar" aria-hidden="true"><span style="width: {((step + 1) / steps.length) * 100}%"></span></div>
    <article class="step" aria-live="polite">
      <h2>{label(s)}</h2>
      {#if shown}
        {#each shown as v (v.n)}<p class="vs"><sup>{v.n}</sup> {v.text}</p>{/each}
        {#if s.verse === 0 || s.endChapter !== s.chapter}<p class="quiet">…</p>{/if}
      {:else}
        <p class="quiet">{tr('Loading…')}</p>
      {/if}
    </article>
    <div class="steps">
      <button onclick={() => move(-1)} disabled={step === 0} aria-label={tr('Previous passage')}>‹ {tr('Back')}</button>
      <button class="open" onclick={() => go({ book: s.book, chapter: Math.max(1, s.chapter), verse: s.verse || undefined })}>{tr('Read it in place')}</button>
      <button onclick={() => move(1)} disabled={step === steps.length - 1} aria-label={tr('Next passage')}>{tr('Next')} ›</button>
    </div>
  {:else if topic}
    <button class="back" onclick={() => onopen(null)}>‹ {tr('Topics')}</button>
    <h1>{topic[1]}</h1>
    {#if parts && !parts.length}<p class="quiet">{tr('Nothing is listed under this subject.')}</p>{/if}
    {#if steps.length > 1}
      <button class="follow" onclick={follow}>{tr('Follow this theme through the Bible')} <small>{tr('{n} passages, one at a time', { n: steps.length })}</small></button>
      {#if openStudy}<button class="follow quieter" onclick={makeStudy}>{tr('Make it a study')} <small>{tr('Write your own note on each passage and share it')}</small></button>{/if}
    {/if}
    {#each parts ?? [] as [depth, text, see, refs], i}
      {@const heading = text === 'See' && see ? tr('See') : text}
      <div class="part" class:sub={depth > 0} style="--i: {Math.min(i, 12)}">
        {#if heading}<p class="head">{heading}</p>{/if}
        {#if see}
          <div class="chips">
            {#each see.split('; ') as name}
              {@const t = named(name)}
              {#if t}<button onclick={() => onopen(String(t[0]))}>↳ {name}</button>{:else}<span>{name}</span>{/if}
            {/each}
          </div>
        {/if}
        {#if refs}
          <div class="refs">
            {#each passages(refs) as p}
              <button onclick={() => go({ book: p.book, chapter: Math.max(1, p.chapter), verse: p.verse || undefined })}>{label(p)}</button>
            {/each}
          </div>
        {/if}
      </div>
    {/each}
    <p class="credit">{tr('Tap a passage to read it. Nave’s Topical Bible, 1896, is in the public domain.')}</p>
  {:else}
    <h1>{tr('Topics')}</h1>
    <input class="search" type="search" placeholder={tr('Search a subject')} aria-label={tr('Search a subject')} bind:value={query} oninput={() => (limit = 80)} />
    {#if query.trim() && !found.length}<p class="quiet">{tr('No subject matches “{q}”.', { q: query.trim() })}</p>{/if}
    {#each found.slice(0, limit) as [id, term] (id)}
      <button class="row" onclick={() => onopen(String(id))}><strong>{term}</strong></button>
    {/each}
    {#if found.length > limit}<div class="chips"><button onclick={() => (limit += 200)}>{tr('Show more')}</button></div>{/if}
  {/if}
</div>

<style>
  .part { padding-top: var(--space-4); animation: pg-rise var(--dur-calm) var(--ease-out) both; animation-delay: calc(var(--i) * 25ms); }
  .part.sub { padding: var(--space-2) 0 0 var(--space-4); }
  .head { margin: 0; font-weight: 600; }
  .sub .head { font-weight: 400; }
  .follow.quieter { border-color: var(--line); color: var(--text); }
  .follow { display: flex; flex-direction: column; align-items: flex-start; gap: 2px; width: 100%; margin-top: var(--space-3); min-height: 56px; padding: var(--space-3) var(--space-4); border-radius: var(--radius, 14px); border: 1px solid var(--accent); background: var(--surface); color: var(--accent); font: inherit; font-weight: 600; text-align: left; cursor: pointer; }
  .follow small { color: var(--muted); font-weight: 400; }
  .bar { height: 3px; border-radius: 3px; background: var(--line); overflow: hidden; margin: var(--space-2) 0 var(--space-4); }
  .bar span { display: block; height: 100%; background: var(--accent); transition: width var(--dur-calm) var(--ease-out); }
  .step { min-height: 9em; animation: pg-rise var(--dur-calm) var(--ease-out) both; }
  .step h2 { margin: 0 0 var(--space-2); font-weight: 400; }
  .vs { margin: 0 0 var(--space-2); font-family: var(--reading-font); font-size: 1.08rem; line-height: 1.6; }
  .vs sup { color: var(--muted); font-size: 0.7em; }
  .steps { display: flex; gap: var(--space-2); justify-content: space-between; margin-top: var(--space-4); position: sticky; bottom: calc(var(--space-3) + env(safe-area-inset-bottom)); }
  .steps button { flex: 1; min-height: 48px; border-radius: 999px; border: 1px solid var(--line); background: var(--surface); color: var(--text); font: inherit; cursor: pointer; }
  .steps button:disabled { opacity: 0.4; cursor: default; }
  .steps .open { flex: 1.4; border-color: var(--accent); color: var(--accent); }
  .refs { display: flex; flex-wrap: wrap; gap: var(--space-1); margin-top: var(--space-1); }
  .refs button { min-height: 36px; padding: 0 var(--space-3); border-radius: 999px; border: 1px solid var(--line); background: var(--surface); color: var(--accent); font: inherit; font-size: 0.88rem; cursor: pointer; }
</style>
