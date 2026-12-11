<script lang="ts">
  import { t } from './i18n/index.svelte';
  // A quiet reminder on Today when notes have not been backed up for a week: one tap saves a copy.
  import { allMarks, chaptersRead, getValue, setValue, makeBackup } from './user/store';
  import { dayNumber } from './user/backup';
  import { saving } from './user/status.svelte';

  let { openYours }: { openYours: () => void } = $props();
  let days: number | null = $state(null);
  let done = $state(false);

  async function check() {
    const [marks, read, backed, snooze] = await Promise.all([allMarks(), chaptersRead(), getValue<number>('backedUp'), getValue<number>('nudgeUntil')]);
    if (marks.length + read.size < 3) return;
    const today = dayNumber();
    if (snooze !== undefined && snooze > today) return;
    const since = backed === undefined ? 999 : today - backed;
    if (since >= 7) days = since;
  }
  void check();

  async function now() {
    const text = await makeBackup();
    const url = URL.createObjectURL(new Blob([text], { type: 'application/json' }));
    const a = document.createElement('a');
    a.href = url;
    a.download = `branded-4-life-backup-${new Date().toISOString().slice(0, 10)}.json`;
    a.click();
    setTimeout(() => URL.revokeObjectURL(url), 2000);
    await saving(setValue('backedUp', dayNumber()));
    done = true;
  }
  async function later() {
    await setValue('nudgeUntil', dayNumber() + 3);
    days = null;
  }
</script>

{#if done}
  <p class="nudge" role="status">{t('Backup saved. Keep the file somewhere safe, such as your email or cloud storage.')}</p>
{:else if days !== null}
  <section class="nudge" aria-label={t('Backup')}>
    <p>{days >= 999 ? t('Your notes have not been backed up yet.') : t('Your last backup was {n} days ago.', { n: days })} {t('Your work is kept on this device, so a copy keeps it safe if the device is lost.')}</p>
    <div>
      <button class="go" onclick={now}>{t('Back up now')}</button>
      <button onclick={openYours}>{t('Your copies')}</button>
      <button onclick={later}>{t('Later')}</button>
    </div>
  </section>
{/if}

<style>
  .nudge { margin: var(--space-3) 0; padding: var(--space-3) var(--space-4); border: 1px solid var(--line); border-radius: var(--radius); background: var(--surface); }
  p { margin: 0 0 var(--space-2); }
  div { display: flex; flex-wrap: wrap; gap: var(--space-2); }
  button { min-height: 44px; padding: 0 var(--space-4); border-radius: 999px; border: 1px solid var(--line); background: none; color: var(--text); font: inherit; cursor: pointer; }
  .go { background: var(--accent); border-color: var(--accent); color: var(--base); font-weight: 600; }
</style>
