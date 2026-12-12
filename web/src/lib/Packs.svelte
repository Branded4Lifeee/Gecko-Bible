<script lang="ts">
  // Study packs (packs.ts): a plan, a theme and verses to learn, taken up in one tap.
  import { t as tr } from './i18n/index.svelte';
  import type { Book } from './data';
  import type { Place } from './settings.svelte';
  import { PACKS, findPack, planKey, startPack, started, themePlace, type Pack } from './packs';
  import { daysRead } from './plans';
  import { isLearning, onChange } from './user/store';
  import { saving } from './user/status.svelte';

  let {
    books,
    go,
    opened = null,
    onopen,
    openPlan,
    openTheme,
    openMemory,
  }: {
    books: Book[];
    go: (p: Place) => void;
    opened?: string | null;
    onopen: (id: string | null) => void;
    openPlan: (key: string) => void;
    openTheme: (topic: number) => void;
    openMemory: () => void;
  } = $props();

  const pack = $derived(findPack(opened));
  type State = { started: boolean; done: Set<number>; learning: boolean[] };
  let states: Record<string, State> = $state({});

  async function look(p: Pack): Promise<State> {
    const [s, done, learning] = await Promise.all([started(p), daysRead(planKey(p)), Promise.all(p.verses.map(([b, c, v]) => isLearning(b, c, v)))]);
    return { started: s, done, learning };
  }
  async function refresh() {
    const out: Record<string, State> = {};
    for (const p of PACKS) out[p.id] = await look(p);
    states = out;
  }
  void refresh();
  $effect(() => onChange(() => void refresh()));

  const name = (id: number) => books.find((b) => b.id === id)?.name ?? '';
  const chapterName = ([b, c]: [number, number]) => `${name(b)} ${c}`;
  const verseName = ([b, c, v]: [number, number, number]) => `${name(b)} ${c}:${v}`;
  const nextOf = (p: Pack, s: State | undefined) => {
    let n = 0;
    while (n < p.chapters.length && s?.done.has(n)) n++;
    return n;
  };

  let busy = $state(false);
  async function start(p: Pack) {
    busy = true;
    try {
      await saving(startPack(p, tr(p.title)));
      states = { ...states, [p.id]: await look(p) };
    } finally {
      busy = false;
    }
  }
</script>

<div class="packs">
  {#if pack}
    {@const s = states[pack.id]}
    {@const next = nextOf(pack, s)}
    {@const days = pack.chapters.length}
    <button class="back" onclick={() => onopen(null)}>‹ {tr('Study packs')}</button>
    <h1>{tr(pack.title)}</h1>
    <p class="note">{tr(pack.about)}</p>
    <ul class="has">
      <li><span aria-hidden="true">❧</span> {tr('A reading plan of {n} days', { n: days })}</li>
      <li><span aria-hidden="true">❧</span> {tr('The theme of {theme}, followed through the whole Bible', { theme: tr(pack.topicName) })}</li>
      <li><span aria-hidden="true">❧</span> {tr('{n} verses to learn by heart', { n: pack.verses.length })}</li>
    </ul>
    {#if !s?.started}
      <button class="primary" disabled={busy || !s} onclick={() => start(pack)}>{tr('Start this pack')}</button>
      <p class="quiet">{tr('Adds the plan to Today and the verses to Learn by heart. Nothing is dated, so you cannot fall behind.')}</p>
    {:else}
      <h2>{tr('Reading')}</h2>
      {#if next >= days}
        <p class="on">{tr('Finished')} ✓</p>
      {:else}
        <button class="row" onclick={() => go({ book: pack.chapters[next][0], chapter: pack.chapters[next][1] })}>
          <strong>{chapterName(pack.chapters[next])}</strong>
          <span>{tr('Day {n} of {all}', { n: next + 1, all: days })}</span>
        </button>
      {/if}
      <button class="link" onclick={() => openPlan(planKey(pack))}>{tr('See every day')}</button>
      <h2>{tr('Theme')}</h2>
      <button class="row" onclick={() => openTheme(pack.topic)}>
        <strong>{tr(pack.topicName)}</strong>
        <span>{themePlace(pack.topic) ? tr('Passage {n}, carry on', { n: themePlace(pack.topic) + 1 }) : tr('Follow it one passage at a time')}</span>
      </button>
      <h2>{tr('Learn by heart')}</h2>
      {#each pack.verses as v, i}
        <p class="verse"><span class:on={s.learning[i]} aria-hidden="true">{s.learning[i] ? '✓' : '○'}</span> {verseName(v)}</p>
      {/each}
      <button class="link" onclick={openMemory}>{tr('Practise them')}</button>
    {/if}
  {:else}
    <h1>{tr('Study packs')}</h1>
    <p class="note">{tr('A ready-made course: a reading plan, a theme to follow and verses to learn, all started with one tap.')}</p>
    {#each PACKS as p (p.id)}
      {@const s = states[p.id]}
      {@const next = nextOf(p, s)}
      <button class="row" onclick={() => onopen(p.id)}>
        <strong>{tr(p.title)}</strong>
        <span class:on={s?.started}>
          {#if s?.started}{next >= p.chapters.length ? tr('Finished') : tr('Day {n} of {all}', { n: next + 1, all: p.chapters.length })}{:else}{tr('{n} days', { n: p.chapters.length })} · {tr(p.topicName)} · {tr('{n} verses', { n: p.verses.length })}{/if}
        </span>
      </button>
    {/each}
  {/if}
</div>

<style>
  .packs { max-width: 720px; margin: 0 auto; padding: var(--space-4) var(--space-5) 140px; }
  h1 { font-family: var(--heading-font), serif; font-size: clamp(2rem, 8vw, 3rem); margin: var(--space-2) 0 var(--space-3); line-height: 1.12; }
  h2 { font-size: 0.85rem; letter-spacing: 0.06em; text-transform: uppercase; color: var(--muted); margin: var(--space-6) 0 var(--space-1); }
  .note { line-height: 1.55; }
  .quiet { color: var(--muted); font-size: 0.88rem; }
  .on { color: var(--accent); }
  .has { list-style: none; padding: 0; margin: var(--space-4) 0; display: grid; gap: var(--space-2); }
  .has span { color: var(--accent); margin-right: var(--space-1); }
  .row { display: grid; gap: 2px; width: 100%; padding: var(--space-3) 0; border: none; border-bottom: 1px solid color-mix(in srgb, var(--line) 60%, transparent); background: none; color: var(--text); font: inherit; text-align: left; cursor: pointer; }
  .row strong { font-family: Spectral, serif; font-size: 1.12rem; }
  .row span { color: var(--muted); }
  .row span.on { color: var(--accent); }
  .verse { margin: var(--space-1) 0; }
  .verse span { display: inline-block; width: 1.4em; color: var(--muted); }
  .back, .link { background: none; border: none; color: var(--accent); font: inherit; padding: var(--space-2) 0; min-height: 44px; cursor: pointer; }
  .primary { width: 100%; min-height: 52px; margin-top: var(--space-3); border-radius: 999px; border: 1px solid var(--accent); background: var(--accent); color: var(--base); font: inherit; font-weight: 600; cursor: pointer; }
  .primary:disabled { opacity: 0.5; cursor: default; }
</style>
