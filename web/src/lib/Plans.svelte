<script lang="ts">
  import { t } from './i18n/index.svelte';
  // Reading plans, as lib/plans_screen.dart: the list, and one plan with every
  // day as a square and the chosen day below.
  import { onMount } from 'svelte';
  import type { Book } from './data';
  import type { Place } from './settings.svelte';
  import { onChange } from './user/store';
  import PlanBuilder from './PlanBuilder.svelte';
  import GroupPanel from './GroupPanel.svelte';
  import { groupIdFrom } from './groups';
  import { at } from './base';
  import { saving } from './user/status.svelte';
  import {
    allPlans,
    planDays,
    minutes,
    runs,
    daysRead,
    followed,
    setActive,
    unfollow,
    setDayRead,
    nextDay,
    deleteOwnPlan,
    type Plan,
    type Passage,
  } from './plans';

  let { books, go, opened = null, onopen }: { books: Book[]; go: (p: Place) => void; opened?: string | null; onopen: (key: string | null) => void } = $props();

  let plans: Plan[] = $state([]);
  let joining = $state(false);
  let pasted = $state('');
  let badLink = $state(false);
  function joinGroup(e: SubmitEvent) {
    e.preventDefault();
    const id = groupIdFrom(pasted);
    badLink = !id;
    if (id) location.assign(at(`group/${id}`));
  }
  let following: string[] = $state([]);
  let read: Record<string, Set<number>> = $state({});
  let perDay: Record<string, number> = $state({});
  let failed = $state(false);

  // One plan.
  let days: Passage[][] = $state([]);
  let picked: number | null = $state(null);
  let dayMinutes = $state(0);

  const plan = $derived(plans.find((p) => p.key === opened) ?? null);

  async function refresh() {
    try {
      const [all, f] = await Promise.all([allPlans(), followed()]);
      const r: Record<string, Set<number>> = {};
      for (const p of all) r[p.key] = await daysRead(p.key);
      plans = all;
      following = f;
      read = r;
      void usual(all);
    } catch {
      failed = true;
    }
  }

  /** The usual length of a day's reading, in minutes. */
  async function usual(all: Plan[]) {
    const out: Record<string, number> = {};
    for (const p of all) {
      const d = await planDays(p, books);
      out[p.key] = Math.ceil((await minutes(d.flat())) / p.days);
    }
    perDay = out;
  }

  onMount(() => {
    void refresh();
    return onChange((what) => {
      if (what === 'kv') void refresh();
    });
  });

  $effect(() => {
    const p = plan;
    picked = null;
    days = [];
    if (p) void planDays(p, books).then((d) => (days = d));
  });

  const done = $derived(plan ? (read[plan.key] ?? new Set<number>()) : new Set<number>());
  const next = $derived(plan ? nextDay(plan, done) : 0);
  const shown = $derived(plan ? (picked ?? Math.min(next, plan.days - 1)) : 0);
  const today = $derived(days[shown] ?? []);

  $effect(() => {
    const chapters = today;
    void minutes(chapters).then((m) => (dayMinutes = m));
  });

  // Long plans open near where the reader has got to.
  let grid: HTMLElement | undefined = $state();
  $effect(() => {
    if (!grid || !days.length) return;
    const cell = grid.querySelector<HTMLElement>(`[data-day="${Math.min(next, (plan?.days ?? 1) - 1)}"]`);
    if (cell && next > 28) cell.scrollIntoView({ block: 'center' });
  });

  function mark() {
    if (!plan) return;
    const was = done.has(shown);
    const key = plan.key;
    // Ticking moves on to the next day; unticking stays put.
    picked = was ? shown : null;
    void saving(setActive(key).then(() => setDayRead(key, shown, !was)));
  }

  function read_(start: Passage) {
    if (plan) void setActive(plan.key);
    go({ book: start.book, chapter: start.chapter });
  }

  async function remove() {
    if (!plan || !confirm(`Delete "${plan.title}"? Its ticks are deleted with it.`)) return;
    const key = plan.key;
    onopen(null);
    await saving(deleteOwnPlan(key));
  }

  const percent = (p: Plan) => Math.floor((100 * (read[p.key]?.size ?? 0)) / p.days);
  const others = $derived(plans.filter((p) => !following.includes(p.key)));
  const groups = $derived([...new Set(others.map((p) => p.group))]);
</script>

{#snippet ring(value: number, size: number, label: string)}
  <svg class="ring" width={size} height={size} viewBox="0 0 36 36" aria-hidden="true">
    <circle cx="18" cy="18" r="15.5" class="track" />
    <circle cx="18" cy="18" r="15.5" class="fill" stroke-dasharray="{value * 97.4} 97.4" />
    <text x="18" y="18" dominant-baseline="central" text-anchor="middle">{label}</text>
  </svg>
{/snippet}

{#snippet card(p: Plan)}
  <button class="card" onclick={() => onopen(p.key)}>
    {@render ring((read[p.key]?.size ?? 0) / p.days, 52, `${percent(p)}%`)}
    <span class="what">
      <strong class:on={following.includes(p.key)}>{p.title}</strong>
      <small>{t('{n} of {all} days', { n: read[p.key]?.size ?? 0, all: p.days })}{perDay[p.key] ? ` · ${t('about {n} min a day', { n: perDay[p.key] })}` : ''}</small>
    </span>
    <span class="chev" aria-hidden="true">›</span>
  </button>
{/snippet}

<div class="plans">
  {#if opened === 'new'}
    <PlanBuilder {books} done={(key) => onopen(key)} />
  {:else if failed}
    <p class="quiet">{t('The plans could not be loaded. Check the connection and try again.')}</p>
  {:else if plan}
    <button class="back" onclick={() => onopen(null)}>{t('‹ Reading plans')}</button>
    <h1>{plan.title}</h1>
    <div class="summary">
      {@render ring(done.size / plan.days, 96, `${done.size}`)}
      <div>
        <p class="big">{t('{n} of {all} days read', { n: done.size, all: plan.days })}</p>
        <p>{next === plan.days ? t('Finished. Every day is ticked.') : t('Next is day {n}.', { n: next + 1 })}</p>
        <div class="actions">
          {#if following.includes(plan.key)}
            <button onclick={() => saving(unfollow(plan.key))}>{t('Take off Today')}</button>
          {:else}
            <button class="primary" onclick={() => saving(setActive(plan.key))}>{t('Show on Today')}</button>
          {/if}
          {#if plan.key.startsWith('own.')}
            <button onclick={remove}>{t('Delete plan')}</button>
          {/if}
        </div>
      </div>
    </div>

    <h2>{t('Days')}</h2>
    <div class="days" bind:this={grid} role="group" aria-label={t('Days')}>
      {#each { length: plan.days } as _, day}
        <button
          data-day={day}
          class:read={done.has(day)}
          class:next={day === next}
          class:shown={day === shown}
          aria-label={done.has(day) ? t('Day {n}, read', { n: day + 1 }) : t('Day {n}, not read', { n: day + 1 })}
          aria-pressed={day === shown}
          onclick={() => (picked = day)}>{day + 1}</button
        >
      {/each}
    </div>

    <section class="dock" aria-label={t('Day {n}', { n: shown + 1 })}>
      <h3>{t('Day {n}', { n: shown + 1 })}{dayMinutes ? ` · ${t('{n} min', { n: dayMinutes })}` : ''}{done.has(shown) ? ` · ${t('read')}` : ''}</h3>
      {#if today.length}
        <div class="chips">
          {#each runs(today, books) as r}
            <button onclick={() => read_(r.start)}><span aria-hidden="true">→</span> {r.label}</button>
          {/each}
        </div>
      {:else}
        <p class="quiet">{t('Nothing new on this day.')}</p>
      {/if}
      <button class="tick" class:primary={!done.has(shown)} onclick={mark}>
        {done.has(shown) ? t('Mark unread') : t('✓ Mark read')}
      </button>
    </section>
    <GroupPanel
      {plan}
      {books}
      day={shown}
      {done}
      pick={(d) => {
        picked = d;
        requestAnimationFrame(() => document.querySelector('.dock')?.scrollIntoView({ block: 'center', behavior: 'smooth' }));
      }}
    />
  {:else}
    <h1>{t('Reading plans')}</h1>
    <p class="quiet">{t('Plans have no dates, so there is nothing to fall behind. Follow as many as you like. Reading a chapter ticks it off.')}</p>
    <button class="make" onclick={() => onopen('new')}><span aria-hidden="true">＋</span> {t('Make your own plan')}</button>
    <section class="together" aria-label={t('Read with a group')}>
      <h2>{t('Read with a group')}</h2>
      <p class="quiet">{t('Open any plan and tap Share with a group at the bottom of its page. Anyone with the link can follow along.')}</p>
      {#if joining}
        <form onsubmit={joinGroup}>
          <input bind:value={pasted} placeholder={t('Paste the group link')} aria-label={t('Paste the group link')} />
          <button class="primary" type="submit">{t('Join')}</button>
        </form>
        {#if badLink}<p class="quiet" role="alert">{t('That does not look like a group link.')}</p>{/if}
      {:else}
        <button onclick={() => (joining = true)}>{t('Join a group plan')}</button>
      {/if}
    </section>
    {#if following.length}
      <h2>{t('On Today')}</h2>
      <div class="list">
        {#each following as key (key)}
          {@const p = plans.find((x) => x.key === key)}
          {#if p}{@render card(p)}{/if}
        {/each}
      </div>
    {/if}
    {#each groups as g (g)}
      <h2>{g || t('Your plans')}</h2>
      <div class="list">
        {#each others.filter((p) => p.group === g) as p (p.key)}{@render card(p)}{/each}
      </div>
    {/each}
  {/if}
</div>

<style>
  .together form {
    display: flex;
    gap: 8px;
  }
  .together input {
    flex: 1;
    min-width: 0;
    min-height: 44px;
    padding: 0 12px;
    border: 1px solid var(--line);
    border-radius: 10px;
    background: none;
    color: inherit;
    font: inherit;
  }
  .make {
    display: flex;
    gap: 10px;
    align-items: center;
    justify-content: center;
    width: 100%;
    min-height: 50px;
    margin-top: var(--space-3);
    border: 1px dashed var(--accent);
    border-radius: 999px;
    background: none;
    color: var(--accent);
    font: inherit;
    font-weight: 700;
    cursor: pointer;
  }
  .plans {
    max-width: 720px;
    margin: 0 auto;
    padding: var(--space-4) var(--space-5) 140px;
  }
  h1 {
    font-family: var(--heading-font), serif;
    font-size: clamp(2rem, 8vw, 3rem);
    margin: var(--space-3) 0 var(--space-3);
    line-height: 1.1;
  }
  h2 {
    font-family: var(--heading-font), serif;
    font-size: 1.15rem;
    margin: var(--space-6) 0 var(--space-2);
  }
  .quiet {
    color: var(--muted);
    line-height: 1.5;
  }
  .list {
    display: grid;
    background: color-mix(in srgb, var(--raised) 80%, transparent);
    border: 1px solid var(--line);
    border-radius: var(--radius);
    overflow: hidden;
    animation: rise var(--dur-calm) var(--ease-out) both;
  }
  @keyframes rise {
    from {
      opacity: 0;
      transform: translateY(10px);
    }
  }
  .card {
    display: grid;
    grid-template-columns: 52px 1fr auto;
    align-items: center;
    gap: var(--space-4);
    padding: var(--space-3) var(--space-4);
    border: none;
    background: none;
    color: var(--text);
    font: inherit;
    text-align: left;
    cursor: pointer;
  }
  .card + .card {
    border-top: 1px solid color-mix(in srgb, var(--line) 60%, transparent);
  }
  .card:hover {
    background: color-mix(in srgb, var(--accent) 8%, transparent);
  }
  .what {
    display: grid;
    gap: 2px;
  }
  .what strong {
    font-family: Spectral, serif;
    font-size: 1.12rem;
    font-weight: 600;
  }
  .what strong.on {
    color: var(--accent);
  }
  .what small {
    color: var(--muted);
  }
  .chev {
    color: var(--muted);
    font-size: 1.4rem;
  }
  .ring .track {
    fill: none;
    stroke: color-mix(in srgb, var(--line) 70%, transparent);
    stroke-width: 3;
  }
  .ring .fill {
    fill: none;
    stroke: var(--accent);
    stroke-width: 3;
    stroke-linecap: round;
    transform: rotate(-90deg);
    transform-origin: 18px 18px;
    transition: stroke-dasharray var(--dur-calm) var(--ease-out);
  }
  .ring text {
    fill: var(--text);
    font-size: 8px;
  }
  .summary {
    display: flex;
    gap: var(--space-5);
    align-items: center;
  }
  .summary .ring text {
    font-family: Spectral, serif;
    font-size: 12px;
    fill: var(--accent);
  }
  .summary p {
    margin: 0 0 var(--space-1);
  }
  .big {
    font-weight: 600;
    font-size: 1.1rem;
  }
  .back {
    min-height: 44px;
    padding: 0;
    border: none;
    background: none;
    color: var(--accent);
    font: inherit;
    font-weight: 600;
    cursor: pointer;
  }
  .actions,
  .chips {
    display: flex;
    flex-wrap: wrap;
    gap: var(--space-2);
    margin-top: var(--space-3);
  }
  .actions button,
  .chips button,
  .together button,
  .tick {
    min-height: 44px;
    padding: 0 var(--space-4);
    border-radius: 999px;
    border: 1px solid var(--line);
    background: var(--surface);
    color: var(--text);
    font: inherit;
    cursor: pointer;
  }
  .primary {
    background: var(--accent) !important;
    border-color: var(--accent) !important;
    color: var(--base) !important;
    font-weight: 600;
  }
  .days {
    display: grid;
    grid-template-columns: repeat(auto-fill, minmax(44px, 1fr));
    gap: 8px;
  }
  .days button {
    height: 44px;
    border-radius: 12px;
    border: 1px solid color-mix(in srgb, var(--line) 60%, transparent);
    background: var(--surface);
    color: var(--text);
    font: inherit;
    font-size: 0.82rem;
    cursor: pointer;
    transition: background-color var(--dur-quick), transform var(--dur-quick) var(--ease-spring);
  }
  .days button:active {
    transform: scale(0.92);
  }
  .days button.read {
    background: var(--accent);
    color: var(--base);
    border-color: var(--accent);
  }
  .days button.next {
    border-color: var(--accent);
  }
  .days button.shown {
    outline: 2.5px solid var(--text);
    outline-offset: 1px;
  }
  .dock {
    position: sticky;
    bottom: 84px;
    margin-top: var(--space-5);
    padding: var(--space-4);
    border-radius: 24px;
    border: 1px solid color-mix(in srgb, var(--accent) 40%, transparent);
    background: color-mix(in srgb, var(--raised) 94%, transparent);
    backdrop-filter: blur(16px);
    -webkit-backdrop-filter: blur(16px);
    box-shadow: 0 20px 50px -24px rgb(0 0 0 / 0.7);
    display: grid;
    gap: var(--space-2);
  }
  .dock h3 {
    margin: 0;
    font-size: 1.05rem;
  }
  .dock .chips {
    margin-top: 0;
  }
  .tick {
    justify-self: start;
  }
  @media (prefers-reduced-motion: reduce) {
    .list {
      animation: none;
    }
  }
</style>
