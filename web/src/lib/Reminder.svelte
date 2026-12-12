<script lang="ts">
  import { t } from './i18n/index.svelte';
  // A daily reminder to read, as a calendar event that repeats every day. The
  // phone's own calendar does the reminding, so nothing is sent from here and
  // no one needs an account.
  import { at } from './base';
  let time = $state('08:00');
  let said = $state('');

  function download() {
    const [h, m] = time.split(':').map(Number);
    const d = new Date();
    const stamp = (n: number) => String(n).padStart(2, '0');
    const day = `${d.getFullYear()}${stamp(d.getMonth() + 1)}${stamp(d.getDate())}`;
    const start = `${day}T${stamp(h)}${stamp(m)}00`;
    const end = `${day}T${stamp(h)}${stamp(Math.min(59, m + 15))}00`;
    const ics = [
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//Branded 4 Life//Reading reminder//EN',
      'BEGIN:VEVENT',
      `UID:reading-${Date.now()}@branded4life.net`,
      `DTSTAMP:${day}T000000Z`,
      `DTSTART:${start}`,
      `DTEND:${end}`,
      'RRULE:FREQ=DAILY',
      `SUMMARY:${t('Read a little of the Bible')}`,
      `DESCRIPTION:${t('Today\'s reading is waiting:')} ${location.origin}${at('')}`,
      `URL:${location.origin}${at('')}`,
      'BEGIN:VALARM',
      'ACTION:DISPLAY',
      `DESCRIPTION:${t('Read a little of the Bible')}`,
      'TRIGGER:PT0M',
      'END:VALARM',
      'END:VEVENT',
      'END:VCALENDAR',
    ].join('\r\n');
    const url = URL.createObjectURL(new Blob([ics], { type: 'text/calendar' }));
    const a = document.createElement('a');
    a.href = url;
    a.download = 'daily-reading.ics';
    a.click();
    setTimeout(() => URL.revokeObjectURL(url), 2000);
    said = t('Open the file to add it to your calendar. It repeats every day, and you can change or remove it there.');
  }
</script>

<section aria-labelledby="remind-title">
  <h2 id="remind-title">{t('Daily reminder')}</h2>
  <p>{t('Add a daily event to your phone\'s calendar so it reminds you to read. Nothing is sent from this site, and there is no account.')}</p>
  <div class="line">
    <label for="remind-time">{t('Time')}</label>
    <input id="remind-time" type="time" bind:value={time} />
    <button onclick={download}>{t('Add to my calendar')}</button>
  </div>
  {#if said}<p class="note" role="status">{said}</p>{/if}
</section>

<style>
  h2 { font-family: var(--ui-font); font-size: 0.74rem; font-weight: 600; letter-spacing: 0.16em; text-transform: uppercase; color: var(--accent); margin: 0 0 var(--space-3); }
  .line { display: flex; flex-wrap: wrap; align-items: center; gap: var(--space-2); }
  input { min-height: 44px; padding: 0 var(--space-3); border-radius: 12px; border: 1px solid var(--line); background: var(--surface); color: var(--text); font: inherit; }
  button { min-height: 44px; padding: 0 var(--space-4); border-radius: 999px; border: none; background: var(--accent); color: var(--base); font: inherit; font-weight: 600; cursor: pointer; }
  .note { color: var(--muted); }
</style>
