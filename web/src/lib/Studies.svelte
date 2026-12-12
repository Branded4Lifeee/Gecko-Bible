<script lang="ts">
  // Your studies: make a study from your notes, a theme or by hand, write a note
  // on each passage, share it by link, and follow studies shared with you step by step.
  import { onMount } from 'svelte';
  import { t } from './i18n/index.svelte';
  import { chapter, type Book } from './data';
  import type { Place } from './settings.svelte';
  import { onChange } from './user/store';
  import { stepVerses } from './theme';
  import { resolveRef } from './refs';
  import { saving } from './user/status.svelte';
  import {
    studies,
    saveStudy,
    deleteStudy,
    setStep,
    blank,
    fromNotes,
    noteFolders,
    stepName,
    publish,
    typedStep,
    type MyStudy,
    type Step,
  } from './studies';
  import { deleteShare } from './shares';

  let { books, go, opened = null, onopen }: { books: Book[]; go: (p: Place) => void; opened?: string | null; onopen: (id: string | null) => void } = $props();

  let all: MyStudy[] = $state([]);
  let loaded = $state(false);
  async function refresh() {
    all = await studies();
    loaded = true;
  }
  onMount(() => {
    void refresh();
    return onChange((what) => what === 'kv' && void refresh());
  });

  const study = $derived(all.find((s) => s.id === opened) ?? null);
  const mine = $derived(all.filter((s) => !s.from));
  const followed = $derived(all.filter((s) => s.from));

  // Making a study ---------------------------------------------------------------
  let folders: { folder: string; count: number }[] = $state([]);
  let choosing = $state(false);
  async function startFromNotes() {
    folders = await noteFolders();
    choosing = true;
  }
  async function make(s: MyStudy) {
    await saving(saveStudy(s));
    await refresh();
    choosing = false;
    onopen(s.id);
  }

  // Editing ----------------------------------------------------------------------
  let reading = $state(false);
  let typed = $state('');
  let badRef = $state(false);
  let link = $state('');
  let busy = $state(false);
  let problem = $state('');
  let copied = $state(false);
  $effect(() => {
    void opened;
    reading = !!study?.from;
    link = study?.share ? `${location.origin}/s/${study.share}` : '';
    problem = '';
  });

  let timer: ReturnType<typeof setTimeout> | undefined;
  function changed(s: MyStudy) {
    all = all.map((x) => (x.id === s.id ? s : x));
    clearTimeout(timer);
    timer = setTimeout(() => void saving(saveStudy(s)), 500);
  }
  function setField(key: 'title' | 'intro', value: string) {
    if (study) changed({ ...study, [key]: value });
  }
  function setNote(i: number, note: string) {
    if (!study) return;
    const steps = study.steps.map((x, j) => (j === i ? ([...x.slice(0, 5), note] as Step) : x));
    changed({ ...study, steps });
  }
  function moveStep(i: number, by: -1 | 1) {
    if (!study) return;
    const steps = [...study.steps];
    const j = i + by;
    if (j < 0 || j >= steps.length) return;
    [steps[i], steps[j]] = [steps[j], steps[i]];
    changed({ ...study, steps });
  }
  function removeStep(i: number) {
    if (study) changed({ ...study, steps: study.steps.filter((_, j) => j !== i) });
  }
  function addStep(e: SubmitEvent) {
    e.preventDefault();
    if (!study) return;
    const s = typedStep(typed, books, resolveRef);
    badRef = !s;
    if (!s) return;
    changed({ ...study, steps: [...study.steps, s] });
    typed = '';
  }
  async function share() {
    if (!study) return;
    busy = true;
    problem = '';
    clearTimeout(timer);
    try {
      await saveStudy(study);
      link = await publish(books, study);
      await refresh();
    } catch (e) {
      problem = e instanceof Error ? t(e.message) : t('Could not make the link. Check the connection and try again.');
    } finally {
      busy = false;
    }
  }
  async function send() {
    if (!link || !study) return;
    if (navigator.share) {
      try {
        await navigator.share({ title: study.title, url: link });
        return;
      } catch {
        /* closed */
      }
    }
    await navigator.clipboard?.writeText(link);
    copied = true;
    setTimeout(() => (copied = false), 2000);
  }
  async function remove() {
    if (!study || !confirm(t('Delete “{title}”? Its link stops working too.', { title: study.title }))) return;
    const s = study;
    onopen(null);
    if (s.share) await deleteShare(s.share).catch(() => {});
    await saving(deleteStudy(s.id));
    await refresh();
  }
  async function unfollow() {
    if (!study) return;
    const s = study;
    onopen(null);
    await saving(deleteStudy(s.id));
    await refresh();
  }

  // Reading step by step ---------------------------------------------------------
  const at = $derived(study ? Math.min(study.step, Math.max(0, study.steps.length - 1)) : 0);
  let shown: { n: string; text: string }[] | null = $state(null);
  $effect(() => {
    const s = reading && study ? study.steps[at] : undefined;
    shown = null;
    if (!s) return;
    chapter(s[0], Math.max(1, s[1])).then((verses) => {
      if (!study || study.steps[at] !== s) return;
      const numbered = verses.filter((v) => v.label !== '0');
      const last = Number(numbered.at(-1)?.label ?? 1);
      const wanted = new Set(stepVerses({ book: s[0], chapter: s[1], verse: s[2], endChapter: s[3], endVerse: s[4] }, last, 12).map(String));
      shown = numbered.filter((v) => wanted.has(v.label)).map((v) => ({ n: v.label, text: v.english }));
    });
  });
  function stepBy(by: number) {
    if (!study) return;
    const next = Math.min(study.steps.length - 1, Math.max(0, at + by));
    all = all.map((x) => (x.id === study!.id ? { ...x, step: next } : x));
    void setStep(study.id, next);
  }
  function onkey(e: KeyboardEvent) {
    if (!reading || (e.target as HTMLElement)?.closest('input, textarea')) return;
    if (e.key === 'ArrowRight') stepBy(1);
    if (e.key === 'ArrowLeft') stepBy(-1);
  }
</script>

<svelte:window onkeydown={onkey} />

<div class="pg">
  {#if study && reading}
    {@const s = study.steps[at]}
    <button class="back" onclick={() => (study!.from ? onopen(null) : (reading = false))}>‹ {study.from ? t('Your studies') : t('Edit')}</button>
    <h1>{study.title}</h1>
    {#if at === 0 && study.intro}<p class="intro">{study.intro}</p>{/if}
    {#if s}
      <p class="quiet">{t('Passage {n} of {all}', { n: at + 1, all: study.steps.length })}</p>
      <div class="bar" aria-hidden="true"><span style="width: {((at + 1) / study.steps.length) * 100}%"></span></div>
      <article class="step" aria-live="polite">
        <h2>{stepName(books, s)}</h2>
        {#if shown}
          {#each shown as v (v.n)}<p class="vs"><sup>{v.n}</sup> {v.text}</p>{/each}
          {#if s[2] === 0 || s[3] !== s[1]}<p class="quiet">…</p>{/if}
        {:else}
          <p class="quiet">{t('Loading…')}</p>
        {/if}
        {#if s[5].trim()}<blockquote class="note">{s[5]}</blockquote>{/if}
      </article>
      <div class="steps">
        <button onclick={() => stepBy(-1)} disabled={at === 0} aria-label={t('Previous passage')}>‹ {t('Back')}</button>
        <button class="open" onclick={() => go({ book: s[0], chapter: Math.max(1, s[1]), verse: s[2] || undefined })}>{t('Read it in place')}</button>
        <button onclick={() => stepBy(1)} disabled={at === study.steps.length - 1} aria-label={t('Next passage')}>{t('Next')} ›</button>
      </div>
    {:else}
      <p class="quiet">{t('This study has no passages yet.')}</p>
    {/if}
    {#if study.from}
      <button class="plain" onclick={unfollow}>{t('Stop following this study')}</button>
    {/if}
  {:else if study}
    <button class="back" onclick={() => onopen(null)}>‹ {t('Your studies')}</button>
    <label class="field">
      <span>{t('Title')}</span>
      <input class="title" value={study.title} oninput={(e) => setField('title', e.currentTarget.value)} maxlength="120" />
    </label>
    <label class="field">
      <span>{t('A few words to start (optional)')}</span>
      <textarea rows="3" value={study.intro} oninput={(e) => setField('intro', e.currentTarget.value)}></textarea>
    </label>

    <h2>{t('Passages')}</h2>
    {#if !study.steps.length}<p class="quiet">{t('Add the passages of your study, then write a note on each.')}</p>{/if}
    <ol class="list">
      {#each study.steps as s, i (i + ':' + s.slice(0, 5).join('.'))}
        <li>
          <div class="row">
            <button class="ref" onclick={() => go({ book: s[0], chapter: Math.max(1, s[1]), verse: s[2] || undefined })}>{stepName(books, s)}</button>
            <span class="tools">
              <button onclick={() => moveStep(i, -1)} disabled={i === 0} aria-label={t('Move up')}>↑</button>
              <button onclick={() => moveStep(i, 1)} disabled={i === study.steps.length - 1} aria-label={t('Move down')}>↓</button>
              <button onclick={() => removeStep(i)} aria-label={t('Remove')}>✕</button>
            </span>
          </div>
          <textarea rows="2" placeholder={t('Your note on this passage')} value={s[5]} oninput={(e) => setNote(i, e.currentTarget.value)}></textarea>
        </li>
      {/each}
    </ol>
    <form class="add" onsubmit={addStep}>
      <input bind:value={typed} placeholder={t('Add a passage, such as John 3:16-18')} aria-label={t('Add a passage')} oninput={() => (badRef = false)} />
      <button class="plain" disabled={!typed.trim()}>{t('Add')}</button>
    </form>
    {#if badRef}<p class="problem" role="alert">{t('That passage was not found.')}</p>{/if}

    <div class="line">
      <button class="plain" disabled={!study.steps.length} onclick={() => (reading = true)}>{t('Read it step by step')}</button>
    </div>

    <h2>{t('Share')}</h2>
    {#if link}
      <p class="quiet">{t('Anyone with the link can open this study and follow it. Changes you make here reach them when you update the link.')}</p>
      <p class="link">{link.replace(/^https?:\/\//, '')}</p>
      <div class="line">
        <button class="primary" onclick={send}>{copied ? t('Link copied') : t('Send the link')}</button>
        <button class="plain" disabled={busy} onclick={share}>{busy ? t('Updating…') : t('Update the link')}</button>
      </div>
    {:else}
      <p class="quiet">{t('Share this study by a branded4life.net link. Others can follow it step by step, with your notes. Your other notes stay private.')}</p>
      <button class="primary" disabled={busy || !study.steps.length || !study.title.trim()} onclick={share}>{busy ? t('Making the link…') : t('Make a link')}</button>
    {/if}
    {#if problem}<p class="problem" role="alert">{problem}</p>{/if}
    <button class="danger" onclick={remove}>{t('Delete study')}</button>
  {:else}
    <h1>{t('Your studies')}</h1>
    <p class="quiet">{t('Turn your notes or a theme into a study others can follow, passage by passage, with your notes beside each one.')}</p>
    {#if choosing}
      <div class="choose">
        <p>{t('Which notes?')}</p>
        {#if !folders.length}<p class="quiet">{t('You have no notes yet. Tap a verse while reading to write one.')}</p>{/if}
        {#if folders.length > 1}
          <button onclick={() => fromNotes(books, null, t('My notes')).then(make)}>{t('All my notes')}</button>
        {/if}
        {#each folders as f}
          <button onclick={() => fromNotes(books, f.folder, f.folder || t('My notes')).then(make)}>{f.folder || t('Notes without a folder')} <small>{f.count}</small></button>
        {/each}
        <button class="plain" onclick={() => (choosing = false)}>{t('Cancel')}</button>
      </div>
    {:else}
      <div class="makes">
        <button onclick={startFromNotes}><strong>{t('From my notes')}</strong><span>{t('Your notes in a folder, in Bible order')}</span></button>
        <button onclick={() => make(blank(t('A new study')))}><strong>{t('Start empty')}</strong><span>{t('Add passages one by one')}</span></button>
      </div>
      <p class="quiet small">{t('To make a study of a theme, open Topics, pick a subject and choose Make it a study.')}</p>
    {/if}

    {#if mine.length}
      <h2>{t('Made by you')}</h2>
      <ul class="cards">
        {#each mine as s (s.id)}
          <li><button onclick={() => onopen(s.id)}><strong>{s.title}</strong><span>{t('{n} passages', { n: s.steps.length })}{s.share ? ` · ${t('shared')}` : ''}</span></button></li>
        {/each}
      </ul>
    {/if}
    {#if followed.length}
      <h2>{t('Shared with you')}</h2>
      <ul class="cards">
        {#each followed as s (s.id)}
          <li><button onclick={() => onopen(s.id)}><strong>{s.title}</strong><span>{t('Passage {n} of {all}', { n: Math.min(s.step + 1, s.steps.length), all: s.steps.length })}</span></button></li>
        {/each}
      </ul>
    {/if}
    {#if loaded && !all.length}<p class="quiet">{t('Studies you make or follow will be listed here.')}</p>{/if}
  {/if}
</div>

<style>
  .quiet { color: var(--muted); }
  .small { font-size: 0.88rem; }
  .back { background: none; border: none; color: var(--accent); font: inherit; padding: var(--space-2) 0; cursor: pointer; }
  .intro { font-style: italic; color: var(--muted); }
  h2 { font-family: var(--heading-font), serif; color: var(--accent); margin: var(--space-6) 0 var(--space-2); font-size: 1.25rem; }
  .field { display: grid; gap: var(--space-1); margin: var(--space-3) 0; }
  .field span { font-size: 0.9rem; color: var(--muted); }
  input, textarea { padding: var(--space-2) var(--space-3); border-radius: 12px; border: 1px solid var(--line); background: transparent; color: var(--text); font: inherit; min-height: 44px; }
  textarea { width: 100%; box-sizing: border-box; resize: vertical; }
  input.title { font-size: 1.3rem; }
  .list { padding: 0; margin: 0; list-style: none; display: grid; gap: var(--space-3); }
  .list li { display: grid; gap: var(--space-1); }
  .row { display: flex; align-items: center; gap: var(--space-2); }
  .ref { background: none; border: none; color: var(--accent); font: inherit; font-weight: 600; cursor: pointer; padding: 0; text-align: left; }
  .tools { margin-left: auto; display: flex; gap: var(--space-1); }
  .tools button { min-width: 36px; min-height: 36px; border-radius: 10px; border: 1px solid var(--line); background: transparent; color: var(--muted); cursor: pointer; }
  .add { display: flex; gap: var(--space-2); margin-top: var(--space-3); }
  .add input { flex: 1; }
  .line { display: flex; gap: var(--space-2); flex-wrap: wrap; margin: var(--space-3) 0; }
  .primary { min-height: 44px; padding: 0 var(--space-4); border-radius: 999px; border: none; background: var(--accent); color: var(--base); font: inherit; font-weight: 600; cursor: pointer; }
  .plain { min-height: 44px; padding: 0 var(--space-4); border-radius: 999px; border: 1px solid var(--line); background: transparent; color: var(--text); font: inherit; cursor: pointer; }
  .danger { margin-top: var(--space-6); min-height: 44px; padding: 0 var(--space-4); border-radius: 999px; border: 1px solid color-mix(in srgb, var(--danger, #e57373) 60%, transparent); background: none; color: var(--danger, #e57373); font: inherit; cursor: pointer; }
  .link { font-family: ui-monospace, monospace; color: var(--accent); word-break: break-all; }
  .problem { color: var(--danger, #e57373); }
  .makes, .cards { display: grid; gap: var(--space-2); padding: 0; list-style: none; margin: var(--space-3) 0; }
  .makes button, .cards button, .choose button:not(.plain) { display: flex; flex-direction: column; align-items: flex-start; gap: 2px; width: 100%; min-height: 56px; padding: var(--space-3) var(--space-4); border-radius: var(--radius, 14px); border: 1px solid var(--line); background: var(--surface); color: var(--text); font: inherit; text-align: left; cursor: pointer; }
  .makes span, .cards span, .choose small { color: var(--muted); font-size: 0.88rem; }
  .choose { display: grid; gap: var(--space-2); margin: var(--space-3) 0; }
  .bar { height: 3px; background: var(--line); border-radius: 3px; overflow: hidden; margin: var(--space-2) 0 var(--space-4); }
  .bar span { display: block; height: 100%; background: var(--accent); }
  .step h2 { margin-top: 0; }
  .vs { font-family: var(--reading-font, 'Spectral'), Georgia, serif; font-size: 1.1rem; line-height: 1.7; margin: 0 0 var(--space-2); }
  .vs sup { color: var(--accent); margin-right: 2px; }
  .note { margin: var(--space-4) 0; padding: var(--space-3) var(--space-4); border-left: 3px solid var(--accent); background: color-mix(in srgb, var(--accent) 6%, transparent); border-radius: 0 12px 12px 0; white-space: pre-wrap; }
  .steps { display: flex; gap: var(--space-2); justify-content: space-between; margin: var(--space-4) 0; }
  .steps button { min-height: 44px; padding: 0 var(--space-4); border-radius: 999px; border: 1px solid var(--line); background: transparent; color: var(--text); font: inherit; cursor: pointer; }
  .steps .open { border-color: var(--accent); color: var(--accent); }
</style>
