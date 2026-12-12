<script lang="ts">
  import { t as tr } from './i18n/index.svelte';
  // The page a shared plan's link opens: what it is, who has read, and a button to follow it.
  import { getValue } from './user/store';
  import { fetchGroup, counts, join, groupKey, type GroupPlan, type Counts } from './groups';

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
    fetchGroup(g).then((p) => (plan = p), (e) => (problem = e instanceof Error ? e.message : 'Could not load this plan.'));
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
    <h1>{tr('Reading plan')}</h1>
    <p class="quiet" role="alert">{problem}</p>
  {:else if plan}
    <h1>{plan.title}</h1>
    {#if plan.note}<p class="intro">{plan.note}</p>{/if}
    <p class="quiet">{plan.days} days, {plan.chapters.length} chapters. Plans have no dates, so there is nothing to fall behind.</p>
    {#if tally}<p class="quiet">{tally.readers} {tally.readers === 1 ? 'person has' : 'people have'} ticked a day so far.</p>{/if}
    {#if joined}
      <button class="go" onclick={() => openPlan(groupKey(id))}>{tr('Open the plan')}</button>
    {:else}
      <button class="go" disabled={busy} onclick={take}>{tr('Follow this plan')}</button>
    {/if}
    <p class="credit">{tr('This plan is kept on this device once followed. The group only learns how many people have ticked each day, never who.')}</p>
  {:else}
    <p class="quiet">{tr('Opening…')}</p>
  {/if}
</div>

<style>
  .go { min-height: 48px; padding: 0 var(--space-5); border-radius: 999px; border: none; background: var(--accent); color: var(--base); font: inherit; font-weight: 600; cursor: pointer; margin-top: var(--space-3); }
</style>
