<script lang="ts">
  // Under any plan: share it with a group by link, and see how many have read each day.
  import { getValue, type OwnPlan } from './user/store';
  import type { Book } from './data';
  import { planDays, type Plan } from './plans';
  import { share, counts, groupLink, groupIdOf, type Counts } from './groups';

  let { plan, books, day }: { plan: Plan; books: Book[]; day: number } = $props();
  const planKey = $derived(plan.key);
  let id: string | null = $state(null);
  let tally: Counts | null = $state(null);
  let busy = $state(false);
  let problem = $state('');
  let copied = $state(false);

  $effect(() => {
    const key = planKey;
    id = groupIdOf(key);
    tally = null;
    void getValue<string>(`groupOf.${key}`).then((g) => {
      id = g ?? id;
      if (id) void counts(id).then((c) => (tally = c));
    });
  });

  /** A ready-made plan, set out as the chapters to read in order, as a plan of one's own is. */
  async function asOwn(p: Plan): Promise<OwnPlan> {
    const chapters: [number, number][] = [];
    for (const day of await planDays(p, books)) {
      for (const c of day) {
        const last = chapters.at(-1);
        if (!last || last[0] !== c.book || last[1] !== c.chapter) chapters.push([c.book, c.chapter]);
      }
    }
    if (!chapters.length) throw new Error('This plan could not be shared.');
    return { key: p.key, title: p.title, days: p.days, chapters };
  }
  async function make() {
    busy = true;
    problem = '';
    try {
      id = await share((await getValue<OwnPlan[]>('ownPlans'))?.find((p) => p.key === planKey) ?? (await asOwn(plan)));
      tally = await counts(id);
    } catch (e) {
      problem = e instanceof Error ? e.message : 'Could not share this plan.';
    } finally {
      busy = false;
    }
  }
  async function send() {
    if (!id) return;
    const url = groupLink(id);
    if (navigator.share) {
      try {
        await navigator.share({ title: 'Reading plan', url });
        return;
      } catch {
        /* closed */
      }
    }
    await navigator.clipboard?.writeText(url);
    copied = true;
    setTimeout(() => (copied = false), 2000);
  }
  const today = $derived((tally as Counts | null)?.days[String(day + 1)] ?? 0);
</script>

<section class="group" aria-label="Group">
  <h2>Read with a group</h2>
  {#if id}
    <p class="quiet">Anyone with the link can follow this plan. Each person ticks days on their own device, and the group sees only how many have read, never who.</p>
    <div class="line">
      <button class="primary" onclick={send}>{copied ? 'Link copied' : 'Send the link'}</button>
    </div>
    {#if tally}
      {@const t = tally as Counts}
      <p class="count"><strong>{t.readers}</strong> {t.readers === 1 ? 'person has' : 'people have'} ticked a day. Day {day + 1}: <strong>{today}</strong> read.</p>
    {/if}
  {:else}
    <p class="quiet">Share this plan by link so a church or a small group reads the same passages together. There are no accounts.</p>
    <button class="primary" disabled={busy} onclick={make}>{busy ? 'Making the link…' : 'Share with a group'}</button>
  {/if}
  {#if problem}<p class="problem" role="alert">{problem}</p>{/if}
</section>

<style>
  .group { margin-top: var(--space-6); }
  h2 { font-family: var(--heading-font), serif; font-size: 1.3rem; color: var(--accent); margin: 0 0 var(--space-2); }
  .quiet { color: var(--muted); }
  .primary { min-height: 44px; padding: 0 var(--space-4); border-radius: 999px; border: none; background: var(--accent); color: var(--base); font: inherit; font-weight: 600; cursor: pointer; }
  .count { margin: var(--space-3) 0 0; }
  .problem { color: var(--danger, #e57373); }
</style>
