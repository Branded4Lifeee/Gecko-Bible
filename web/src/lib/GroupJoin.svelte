<script lang="ts">
  // The page a shared plan's link opens: what it is, who has read, and a button to follow it.
  import { t } from './i18n/index.svelte';
  import { getValue } from './user/store';
  import { fetchGroup, counts, join, groupKey, groupDay, startOf, type GroupPlan, type Counts } from './groups';

  let { id, openPlan }: { id: string; openPlan: (key: string) => void } = $props();
  let plan: GroupPlan | null = $state(null);
  let tally: Counts | null = $state(null);
  let problem = $state('');
  let joined = $state(false);
  let busy = $state(false);

  $effect(() => {
    const g = id;
    plan = null;
    problem = '';
    fetchGroup(g).then((p) => (plan = p), (e) => (problem = e instanceof Error ? t(e.message) : t('Could not load this plan.')));
    void counts(g).then((c) => (tally = c));
    void getValue<unknown[]>('ownPlans').then((own) => (joined = !!(own as { key: string }[] | undefined)?.some((p) => p.key === groupKey(g))));
  });

  async function take() {
    if (!plan) return;
    busy = true;
    await join(id, plan);
    busy = false;
    joined = true;
    openPlan(groupKey(id));
  }
</script>

<div class="pg">
  {#if problem}
    <h1>{t('Reading plan')}</h1>
    <p class="quiet" role="alert">{problem}</p>
  {:else if plan}
    {@const today = groupDay(plan)}
    {@const start = startOf(plan)}
    <h1>{plan.title}</h1>
    {#if plan.note}<p class="intro">{plan.note}</p>{/if}
    <p class="quiet">{t('{days} days, {n} chapters.', { days: plan.days, n: plan.chapters.length })}
      {#if today !== null && start}
        {#if today < 0}{t('The group starts on {date}.', { date: new Date(`${start}T12:00:00`).toLocaleDateString(undefined, { day: 'numeric', month: 'long' }) })}
        {:else if today < plan.days}{t('The group is on day {n} today. You can catch up on the days before.', { n: today + 1 })}
        {/if}
      {/if}
    </p>
    {#if tally}<p class="quiet">{tally.readers === 1 ? t('1 person is reading along.') : t('{n} people are reading along.', { n: tally.readers })}</p>{/if}
    {#if joined}
      <button class="go" onclick={() => openPlan(groupKey(id))}>{t('Open the plan')}</button>
    {:else}
      <button class="go" disabled={busy} onclick={take}>{t('Follow this plan')}</button>
    {/if}
    <p class="credit">{t('This plan is kept on this device once followed. The group sees how many have read each day, and the first names of those who choose to show one.')}</p>
  {:else}
    <p class="quiet">{t('Opening…')}</p>
  {/if}
</div>

<style>
  .go { min-height: 48px; padding: 0 var(--space-5); border-radius: 999px; border: none; background: var(--accent); color: var(--base); font: inherit; font-weight: 600; cursor: pointer; margin-top: var(--space-3); }
</style>
