<script lang="ts">
  import { t, lang, locale } from './i18n/index.svelte';
  // Where the site opens, as lib/today/today_screen.dart: today's reading over
  // its picture, and under it only what is waiting for the reader.
  import { onMount } from 'svelte';
  import { at } from './base';
  import { allEngravings, chapter as loadChapter, type Book, type Engraving } from './data';
  import type { Place } from './settings.svelte';
  import { onChange, memories } from './user/store';
  import { saving } from './user/status.svelte';
  import BackupNudge from './BackupNudge.svelte';
  import { allFeasts, upcomingFeasts, feastDate, daysUntil, todayCount, type FeastDay } from './feasts';
  import { studyPaths, findPath, progress, activePath, pathSteps } from './paths';
  import { lectionary, churchDay, appointment, officeSummary, eveningAt } from './prayer';
  import { allPlans, planDays, minutes, runs, daysRead, followed, activePlan, nextDay, setDayRead, setActive, unfollow, type Plan, type Passage } from './plans';

  let {
    books,
    last,
    go,
    resume,
    openPlans,
    openGuide,
    openPrayer,
    openFeasts,
    openLight,
    openPath,
    openMemory,
    openYours,
    held = [],
  }: {
    books: Book[];
    last: Place;
    go: (p: Place) => void;
    resume: () => void;
    openPlans: (key?: string) => void;
    openGuide: () => void;
    openPrayer: () => void;
    openFeasts: () => void;
    openLight: () => void;
    openPath: (id: string | null, step?: number | null) => void;
    openMemory: () => void;
    openYours: () => void;
    held?: string[];
  } = $props();

  /** Engravings that head Today on days whose reading has none of its own. */
  const TURNS = [57, 68, 78, 36, 91, 92, 63];

  interface Row {
    plan: Plan;
    day: number;
    chapters: Passage[];
  }

  let today: Row | null = $state(null);
  let others: Row[] = $state([]);
  let following: string[] = $state([]);
  let firstVerse = $state('');
  let art: Engraving | null = $state(null);
  let pictured = $state(false);
  let todayMinutes = $state(0);
  let ready = $state(false);
  let prayer = $state('');
  let feast: FeastDay | null = $state(null);
  let practise = $state(0);
  let study: { id: string; next: number; under: string } | null = $state(null);

  const now = new Date();
  const greeting = $derived(now.getHours() < 12 ? t('Good morning') : now.getHours() < 18 ? t('Good afternoon') : t('Good evening'));
  /** A feast's date and how far off it is, in the chosen language. */
  const when = (day: number) => {
    if (lang.code === 'en') return `${feastDate(day)}, ${daysUntil(day, now)}`;
    const n = day - todayCount(now);
    const date = new Date(day * 86400000).toLocaleDateString(locale(), { weekday: 'long', month: 'long', day: 'numeric', year: 'numeric', timeZone: 'UTC' });
    return `${date}, ${n === 0 ? t('today') : n === 1 ? t('tomorrow') : t('in {n} days', { n })}`;
  };
  const dayNumber = Math.floor((Date.UTC(now.getFullYear(), now.getMonth(), now.getDate()) - Date.UTC(1970, 0, 1)) / 86400000);
  const bookName = (id: number) => books.find((b) => b.id === id)?.name ?? '';

  async function refresh() {
    const [plans, keys, active] = await Promise.all([allPlans().catch(() => [] as Plan[]), followed(), activePlan()]);
    following = keys;
    const rows: Row[] = [];
    for (const key of keys) {
      const plan = plans.find((p) => p.key === key);
      if (!plan) continue;
      const day = nextDay(plan, await daysRead(key));
      rows.push({ plan, day, chapters: day < plan.days ? ((await planDays(plan, books))[day] ?? []) : [] });
    }
    // The plan last worked on, or else any being followed.
    const current = rows.find((r) => r.plan.key === active) ?? rows[0];
    const head = current && current.day < current.plan.days && current.chapters.length ? current : null;
    today = head;
    others = rows.filter((r) => r !== head);
    todayMinutes = head ? await minutes(head.chapters) : 0;
    await pickArt();
    ready = true;
  }

  /** The art for the reading, else for where the reader is, else the day's turn. */
  async function pickArt() {
    const all = await allEngravings().catch(() => [] as Engraving[]);
    const t = today as Row | null;
    const chapters = t ? t.chapters : [last];
    for (const c of chapters) {
      const found = all.find((a) => a.book === c.book && a.chapter === c.chapter);
      if (found) {
        art = found;
        pictured = true;
        return;
      }
    }
    art = all.find((a) => a.n === TURNS[dayNumber % TURNS.length]) ?? null;
    pictured = false;
  }

  onMount(() => {
    lectionary()
      .then((lect) => {
        const a = appointment(lect, churchDay(lect, now.getFullYear(), now.getMonth() + 1, now.getDate()));
        const evening = eveningAt(now);
        prayer = `${a.title}. ${evening ? t('Evening Prayer') : t('Morning Prayer')}: ${officeSummary(evening ? a.evening : a.morning)}`;
      })
      .catch(() => {});
    // Verses due for practice.
    const countDue = () => memories().then((m) => (practise = m.filter((x) => x.due <= dayNumber).length)).catch(() => {});
    void countDue();
    const stopMemory = onChange((what) => what === 'memory' && void countDue());
    // The study path being followed, unless it is finished.
    void Promise.all([studyPaths(), activePath()])
      .then(async ([all, id]) => {
        const p = findPath(all, books, id);
        if (!p) return;
        const next = progress(await pathSteps(p.id), p).next;
        if (next < p.steps.length) study = { id: p.id, next, under: `${p.title}: ${t('step {n} of {all}', { n: next + 1, all: p.steps.length })}` };
      })
      .catch(() => {});
    // The next feast within a fortnight, church or Jewish.
    allFeasts()
      .then((f) => {
        const next = upcomingFeasts(f, now, 1)[0];
        if (next && next.day - todayCount(now) <= 14) feast = next;
      })
      .catch(() => {});
    void refresh();
    if (!today) {
      void loadChapter(last.book, last.chapter)
        .then((v) => (firstVerse = v.find((x) => x.label !== '0')?.english ?? ''))
        .catch(() => {});
    }
    const stop = onChange((what) => {
      if (what === 'kv' || what === 'read') void refresh();
    });
    return () => {
      stop();
      stopMemory();
    };
  });

  const todayRuns = $derived.by(() => {
    const t = today as Row | null;
    return t ? runs(t.chapters, books) : [];
  });

  function readToday() {
    if (!today || !todayRuns[0]) return resume();
    void setActive(today.plan.key);
    go(todayRuns[0].start);
  }

  function markDay() {
    if (!today) return;
    const { plan, day } = today;
    void saving(setActive(plan.key).then(() => setDayRead(plan.key, day, true)));
  }

  async function startJohn() {
    const first = (await allPlans())[0];
    if (first) await saving(setActive(first.key));
  }
</script>

<div class="today">
  <section class="hero" class:ready>
    {#if art}
      <img class="art" src={at(`data/${art.image}`)} alt="" decoding="async" />
    {/if}
    <div class="fade" aria-hidden="true"></div>
    <p class="hello">{greeting}</p>
    <div class="words">
      {#if today}
        <h1>{t('Today:')}<br />{todayRuns.map((r) => r.label).join(', ')}</h1>
        <p class="lede">{t('Day {n} of {all}', { n: today.day + 1, all: today.plan.days })}{todayMinutes ? `, ${t('about {n} min', { n: todayMinutes })}` : ''}. {today.plan.title}.</p>
      {:else}
        <h1>{t('Continue in')}<br />{bookName(last.book)} {last.chapter}</h1>
        <p class="lede">{firstVerse}</p>
      {/if}
      {#if pictured && art}<p class="pictured">{t('Pictured: {title}', { title: art.title })}</p>{/if}
      <div class="buttons">
        <button class="primary" onclick={readToday}>{t('Read')}</button>
        {#if today}<button class="plain" onclick={markDay}>{t('✓ Mark day read')}</button>{/if}
      </div>
    </div>
  </section>

  <div class="rows">
    {#if today}
      <button class="row" onclick={resume}>
        <strong>Continue in {bookName(last.book)} {last.chapter}</strong>
        <span>{t('Where you left off')}</span>
      </button>
    {/if}
    {#each others as r (r.plan.key)}
      {#if r.day >= r.plan.days}
        <div class="row">
          <strong>{r.plan.title}</strong>
          <span>{t('Finished. Every day is ticked.')}</span>
          <button class="link" onclick={() => saving(unfollow(r.plan.key))}>{t('Take off Today')}</button>
        </div>
      {:else}
        {@const rs = runs(r.chapters, books)}
        <button class="row" onclick={() => rs[0] && go(rs[0].start)} disabled={!rs.length}>
          <strong>{r.plan.title}</strong>
          <span>{t('Day {n} of {all}', { n: r.day + 1, all: r.plan.days })}: {rs.map((x) => x.label).join(', ')}</span>
        </button>
      {/if}
    {/each}
    {#if practise}
      <button class="row" onclick={openMemory}>
        <strong>{practise === 1 ? t('1 verse to practice') : t('{n} verses to practice', { n: practise })}</strong>
        <span>{t('Learn by heart')}</span>
      </button>
    {/if}
    {#if study}
      {@const st = study as { id: string; next: number; under: string }}
      <button class="row" onclick={() => openPath(st.id, st.next)}>
        <strong>{t('Continue your study')}</strong>
        <span>{st.under}</span>
      </button>
    {/if}
    <BackupNudge {openYours} />
    {#if ready && !following.length}
      <div class="row">
        <button class="bare" onclick={() => openPlans()}>
          <strong>{t('Read a little each day')}</strong>
          <span>{t('Plans have no dates, so you cannot fall behind.')}</span>
        </button>
        <button class="link" onclick={startJohn}>{t('Start John')}</button>
      </div>
    {/if}
  </div>

  <section class="for" aria-labelledby="for-title">
    <h2 id="for-title">{t('For today')}</h2>
    <div class="cards">
      <button class="card" onclick={openPrayer}>
        <small>{eveningAt(now) ? t('Evening prayer') : t('Morning prayer')}</small>
        <strong>{t('Daily prayer')}</strong>
        <span>{prayer || t('Morning and Evening Prayer for the day')}</span>
      </button>
      {#if feast}
        {@const f = feast as FeastDay}
        <button class="card" onclick={openFeasts}>
          <small>{t('Coming up')}</small>
          <strong>{f.feast.name}</strong>
          <span>{when(f.day)}</span>
        </button>
      {/if}
      {#if !held.includes('kjv')}
        <button class="card" onclick={openLight}>
          <small>{eveningAt(now) ? t('Evening') : t('Morning')}</small>
          <strong>{t('Daily Light')}</strong>
          <span>{t('A short reading made of verses')}</span>
        </button>
      {/if}
      <button class="card" onclick={openGuide}>
        <small>{t('When you need it')}</small>
        <strong>{t('How are you?')}</strong>
        <span>{t('Passages for how you feel')}</span>
      </button>
    </div>
  </section>
</div>

<style>
  .today {
    padding-bottom: 120px;
  }
  .hero {
    position: relative;
    min-height: clamp(380px, 66vh, 680px);
    display: flex;
    flex-direction: column;
    justify-content: flex-end;
    overflow: hidden;
  }
  .art {
    position: absolute;
    inset: 0;
    width: 100%;
    height: 100%;
    object-fit: cover;
    object-position: 50% 22%;
    opacity: 0;
    transform: scale(1.06);
    transition: opacity 900ms var(--ease-out), transform 2400ms var(--ease-out);
  }
  .ready .art {
    opacity: 1;
    transform: none;
  }
  .fade {
    position: absolute;
    inset: 0;
    background:
      linear-gradient(to bottom, color-mix(in srgb, var(--base) 75%, transparent), transparent 22%),
      linear-gradient(to top, var(--base) 8%, color-mix(in srgb, var(--base) 80%, transparent) 40%, transparent 75%);
  }
  .hello {
    position: absolute;
    top: var(--space-4);
    left: var(--space-5);
    margin: 0;
    font-family: var(--ui-font);
    font-size: 0.74rem;
    font-weight: 600;
    letter-spacing: 0.22em;
    text-transform: uppercase;
    color: color-mix(in srgb, var(--text) 80%, transparent);
  }
  .words {
    position: relative;
    max-width: 720px;
    width: 100%;
    margin: 0 auto;
    padding: 0 var(--space-5) var(--space-4);
    box-sizing: border-box;
    animation: rise var(--dur-calm) var(--ease-out) both;
  }
  @keyframes rise {
    from {
      opacity: 0;
      transform: translateY(16px);
    }
  }
  h1 {
    font-family: var(--heading-font), serif;
    font-weight: 400;
    font-size: clamp(2.2rem, 9vw, 3.2rem);
    letter-spacing: -0.01em;
    line-height: 1.05;
    margin: 0 0 var(--space-3);
  }
  .lede {
    font-family: Spectral, serif;
    font-size: 1.05rem;
    line-height: 1.45;
    margin: 0;
    display: -webkit-box;
    -webkit-line-clamp: 3;
    line-clamp: 3;
    -webkit-box-orient: vertical;
    overflow: hidden;
  }
  .pictured {
    font-size: 0.8rem;
    color: var(--muted);
    margin: var(--space-1) 0 0;
  }
  .buttons {
    display: flex;
    flex-wrap: wrap;
    gap: var(--space-3);
    align-items: center;
    margin-top: var(--space-4);
  }
  .primary {
    min-height: 50px;
    padding: 0 var(--space-6);
    border-radius: 999px;
    border: none;
    background: var(--accent);
    color: var(--base);
    font: inherit;
    font-weight: 600;
    letter-spacing: 0.02em;
    cursor: pointer;
    box-shadow: 0 8px 28px -14px color-mix(in srgb, var(--accent) 80%, transparent);
    transition: transform var(--dur-quick) var(--ease-out), filter var(--dur-quick);
  }
  .primary:hover { filter: brightness(1.06); }
  .primary:active { transform: scale(0.97); }
  .plain,
  .link {
    min-height: 44px;
    padding: 0 var(--space-3);
    border: none;
    background: none;
    color: var(--text);
    font: inherit;
    cursor: pointer;
  }
  .link {
    color: var(--accent);
    font-weight: 600;
    justify-self: start;
    padding: 0;
  }
  .rows {
    max-width: 680px;
    margin: 0 auto;
    padding: 0 var(--space-5);
    display: grid;
  }
  .row,
  .bare {
    display: grid;
    gap: 2px;
    width: 100%;
    padding: var(--space-4) 0;
    border: none;
    border-bottom: 1px solid color-mix(in srgb, var(--line) 55%, transparent);
    background: none;
    color: var(--text);
    font: inherit;
    text-align: left;
    cursor: pointer;
  }
  button.row {
    position: relative;
    padding-right: 28px;
  }
  button.row::after {
    content: '';
    position: absolute;
    right: 6px;
    top: 50%;
    width: 7px;
    height: 7px;
    border: solid var(--muted);
    border-width: 1.5px 1.5px 0 0;
    transform: translateY(-50%) rotate(45deg);
    opacity: 0.6;
  }
  .bare {
    border: none;
    padding: 0;
  }
  div.row {
    cursor: default;
  }
  .row strong {
    font-family: var(--reading-font);
    font-size: 1.16rem;
    font-weight: 500;
  }
  .row span {
    color: var(--muted);
    font-size: 0.95rem;
  }
  .for {
    max-width: 680px;
    margin: var(--space-6) auto 0;
  }
  .for h2 {
    margin: 0 var(--space-5) var(--space-3);
    font-family: var(--ui-font);
    font-size: 0.74rem;
    font-weight: 600;
    letter-spacing: 0.16em;
    text-transform: uppercase;
    color: var(--accent);
  }
  .cards {
    display: flex;
    gap: var(--space-3);
    overflow-x: auto;
    scroll-snap-type: x mandatory;
    scroll-padding-inline: var(--space-5);
    padding: 2px var(--space-5) var(--space-2);
    scrollbar-width: none;
  }
  .cards::-webkit-scrollbar {
    display: none;
  }
  .card {
    flex: 0 0 min(210px, 62vw);
    scroll-snap-align: start;
    display: grid;
    align-content: start;
    gap: 4px;
    padding: var(--space-4);
    border-radius: 18px;
    border: 1px solid color-mix(in srgb, var(--line) 80%, transparent);
    background: color-mix(in srgb, var(--surface) 85%, transparent);
    color: var(--text);
    font: inherit;
    text-align: left;
    cursor: pointer;
    transition: border-color var(--dur-quick), transform var(--dur-quick) var(--ease-out);
  }
  .card:hover {
    border-color: color-mix(in srgb, var(--accent) 45%, var(--line));
  }
  .card:active {
    transform: scale(0.98);
  }
  .card small {
    font-size: 0.68rem;
    font-weight: 600;
    letter-spacing: 0.16em;
    text-transform: uppercase;
    color: var(--muted);
    margin-bottom: var(--space-1);
  }
  .card strong {
    font-family: var(--reading-font);
    font-weight: 400;
    font-size: 1.18rem;
    line-height: 1.2;
  }
  .card span {
    font-size: 0.86rem;
    line-height: 1.4;
    color: var(--muted);
  }
  @media (prefers-reduced-motion: reduce) {
    .art {
      transition: none;
      transform: none;
    }
    .words {
      animation: none;
    }
  }
</style>
