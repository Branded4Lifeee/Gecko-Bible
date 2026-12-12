<script lang="ts">
  import { t, msg, lang, locale } from './i18n/index.svelte';
  import LanguagePicker from './i18n/LanguagePicker.svelte';
  import Reminder from './Reminder.svelte';
  import SyncPanel from './SyncPanel.svelte';
  import AccountPanel from './AccountPanel.svelte';
  import { pwa, install, packFiles, packKept, downloadPack } from './pwa.svelte';
  // What the reader has made, and keeping it safe: backups in the Android
  // app's format, automatic snapshots, and asking the browser to keep it all.
  import { onMount } from 'svelte';
  import type { Book } from './data';
  import { at } from './base';
  import type { Place } from './settings.svelte';
  import {
    allMarks,
    makeBackup,
    restoreBackup,
    snapshots as loadSnapshots,
    kept as countKept,
    chaptersRead,
    lists as loadLists,
    getValue,
    setValue,
    onChange,
  } from './user/store';
  import { BackupError, dayNumber } from './user/backup';
  import { status, askToKeep, saving } from './user/status.svelte';
  import { readStudy, studyCode, entryName, StudyError, type Study } from './user/share';
  import { addStudy, items as loadItems } from './user/store';
  import { autoFileName, autoFileSupported, chooseAutoFile, autoFileState, stopAutoFile } from './user/autofile.svelte';

  let {
    books,
    go,
    incoming = '',
    syncCode = '',
    openMemory,
    openPaths,
    openPlans,
    openView,
    part = 'yours',
  }: {
    books: Book[];
    go: (p: Place) => void;
    incoming?: string;
    syncCode?: string;
    openMemory?: () => void;
    openPaths?: () => void;
    openPlans?: () => void;
    openView?: (v: 'mine' | 'settings' | 'journal' | 'sermons' | 'recap' | 'notebook' | 'about' | 'privacy') => void;
    /** Yours shows what you have made; Settings holds saving, backups, sync and the rest. */
    part?: 'yours' | 'settings';
  } = $props();

  type Row = Awaited<ReturnType<typeof allMarks>>[number];
  let marks: Row[] = $state([]);
  let kept = $state(0);
  let read = $state(0);
  let listCount = $state(0);
  let snaps: { at: number; why: string; text: string }[] = $state([]);
  let backedUp: number | undefined = $state();
  let message = $state('');
  let pasteOpen = $state(false);
  let pasted = $state('');
  let fileInput: HTMLInputElement;
  let filter: 'all' | 'notes' | 'highlights' | 'bookmarks' = $state('all');
  let readingLists: { id: number; name: string; size: number; items: { book: number; chapter: number; verse: number }[] }[] = $state([]);
  let studyText = $state('');
  let opening: { study: Study; skipped: number } | null = $state(null);
  let studyMessage = $state('');
  let shareMessage = $state('');

  async function refresh() {
    [marks, kept, snaps, backedUp] = await Promise.all([allMarks(), countKept(), loadSnapshots(), getValue<number>('backedUp')]);
    read = (await chaptersRead()).size;
    const ls = await loadLists();
    listCount = ls.length;
    readingLists = await Promise.all(ls.map(async (l) => ({ ...l, items: await loadItems(l.id) })));
  }

  // A study sent as a link (#gecko-study:...) opens here.
  onMount(() => {
    if (incoming) {
      studyText = incoming;
      void look();
    }
  });

  async function look() {
    studyMessage = '';
    opening = null;
    try {
      opening = await readStudy(books, studyText);
    } catch (e) {
      studyMessage = e instanceof StudyError ? t('That is not a study code or file. Check it was copied whole.') : t('The study could not be read.');
    }
  }

  async function addIt() {
    if (!opening) return;
    const got = await saving(addStudy($state.snapshot(opening.study) as Study));
    const kind = opening.study.kind;
    studyMessage =
      kind === 'plan'
        ? got.added
          ? t('Now following “{name}”. It is kept and goes into backups.', { name: got.where })
          : t('You already follow “{name}”.', { name: got.where })
        : `${kind === 'list' ? t('Added {what} to “{name}”', { what: many(got.added, 'place'), name: got.where }) : t('Saved {what} to “{name}”', { what: many(got.added, 'note'), name: got.where })}${got.kept ? t(', kept {n} you already had', { n: got.kept }) : ''}.`;
    if (opening.skipped) studyMessage += ' ' + (opening.skipped === 1 ? t('1 place in books this version lacks was skipped.') : t('{n} places in books this version lacks were skipped.', { n: opening.skipped }));
    opening = null;
    studyText = '';
  }

  async function share(study: Study) {
    try {
      const code = await studyCode(books, study);
      const text = `${study.title}\n${t('Open it in the Branded 4 Life Study Bible:')} ${location.origin}${at('mine')}#${code}`;
      if (navigator.share) await navigator.share({ title: study.title, text });
      else {
        await navigator.clipboard.writeText(text);
        shareMessage = t('Copied “{name}”. Paste it in a message.', { name: study.title });
      }
    } catch {
      /* Cancelled. */
    }
  }

  function shareNotes(folder: string | null) {
    const chosen = marks.filter((m) => (m.note || m.highlight !== null) && (folder === null || m.folder === folder));
    void share({
      kind: 'notes',
      title: folder ?? t('My notes'),
      entries: chosen
        .sort((a, b) => a.book - b.book || a.chapter - b.chapter || a.verse - b.verse)
        .map((m) => ({ book: m.book, chapter: m.chapter, verse: m.verse, note: m.note, highlight: m.highlight })),
      days: 0,
      planKey: null,
    });
  }
  const folders = $derived([...new Set(marks.map((m) => m.folder).filter(Boolean))].sort((a, b) => a.localeCompare(b)));

  onMount(() => {
    void refresh();
    void askToKeep();
    return onChange(() => void refresh());
  });

  const bookName = (id: number) => books.find((b) => b.id === id)?.name ?? `Book ${id}`;
  const shown = $derived(
    marks
      .filter((m) =>
        filter === 'notes' ? m.note : filter === 'highlights' ? m.highlight !== null : filter === 'bookmarks' ? m.bookmarked : true,
      )
      .sort((a, b) => a.book - b.book || a.chapter - b.chapter || a.verse - b.verse),
  );
  const daysSince = $derived(backedUp === undefined ? null : dayNumber() - backedUp);

  function say(text: string) {
    message = text;
  }
  const NOUNS: Record<string, [string, string]> = {
    thing: [msg('1 thing'), msg('{n} things')],
    chapter: [msg('1 chapter'), msg('{n} chapters')],
    list: [msg('1 list'), msg('{n} lists')],
    day: [msg('1 day'), msg('{n} days')],
    place: [msg('1 place'), msg('{n} places')],
    note: [msg('1 note'), msg('{n} notes')],
    mark: [msg('1 mark'), msg('{n} marks')],
    'reading plan': [msg('1 reading plan'), msg('{n} reading plans')],
    'reading list': [msg('1 reading list'), msg('{n} reading lists')],
  };
  const many = (n: number, name: string) => t(NOUNS[name][n === 1 ? 0 : 1], { n });

  async function saveFile() {
    const text = await makeBackup();
    const day = new Date().toISOString().slice(0, 10);
    const url = URL.createObjectURL(new Blob([text], { type: 'application/json' }));
    const a = document.createElement('a');
    a.href = url;
    a.download = `branded-4-life-backup-${day}.json`;
    a.click();
    setTimeout(() => URL.revokeObjectURL(url), 2000);
    await saving(setValue('backedUp', dayNumber()));
    say(t('Backup saved. Keep the file somewhere safe, such as your email or cloud storage.'));
  }

  async function copyText() {
    try {
      await navigator.clipboard.writeText(await makeBackup());
      await saving(setValue('backedUp', dayNumber()));
      say(t('Backup copied. Paste it somewhere safe, such as email.'));
    } catch {
      say(t('Copying was not allowed here. Save a backup file instead.'));
    }
  }

  async function restore(text: string) {
    try {
      const got = await saving(restoreBackup(text));
      say(
        t('Restored {what}.', {
          what: [many(got.marks, 'mark'), got.plans > 0 && many(got.plans, 'reading plan'), got.lists > 0 && many(got.lists, 'reading list')].filter(Boolean).join(', '),
        }),
      );
      pasteOpen = false;
      pasted = '';
    } catch (e) {
      say(e instanceof BackupError ? `${t(e.message)}. ${t('Nothing was changed.')}` : t('The backup could not be restored. Nothing was changed.'));
    }
  }

  async function openFile(e: Event) {
    const file = (e.currentTarget as HTMLInputElement).files?.[0];
    if (!file) return;
    await restore(await file.text());
    fileInput.value = '';
  }

  const when = (at: number) =>
    new Date(at).toLocaleString(lang.code === 'en' ? undefined : locale(), { dateStyle: 'medium', timeStyle: 'short' });

  // The offline pack.
  let packed = $state(0);
  let packing = $state(false);
  let packDone = $state(0);
  let packFailed = $state(0);
  void packKept(books).then((n) => (packed = n));
  async function pack() {
    packing = true;
    packDone = 0;
    packFailed = await downloadPack(books, (d) => (packDone = d));
    packed = await packKept(books);
    packing = false;
  }
</script>

<div class="mine">
  {#if part === 'settings'}
    <button class="back" onclick={() => openView?.('mine')}>
      <svg viewBox="0 0 24 24" width="18" height="18" aria-hidden="true"><path d="M15 5l-7 7 7 7" /></svg>{t('Yours')}
    </button>
    <h1>{t('Settings')}</h1>

  <section class="safe" aria-labelledby="safe-title">
    <h2 id="safe-title">{t('Kept on this device')}</h2>
    <p class="big">
      {kept === 0 ? t('Nothing yet') : many(kept, 'thing')}
      <small>{t('{chapters} read', { chapters: many(read, 'chapter') })} · {many(listCount, 'list')}</small>
    </p>
    <p class="state" class:warn={status.state === 'failed'}>
      {#if status.state === 'failed'}
        {t('The last change could not be saved. Save a backup file now.')}
      {:else}
        <span class="dot" aria-hidden="true"></span> {t('Everything is saved on this device as you go.')}
      {/if}
    </p>
    <p class="quiet">
      {#if status.persisted === true}
        {t('This browser has agreed to keep it, even when space runs low.')}
      {:else if status.persisted === false}
        {t('This browser has not promised to keep it. Install the app from the browser menu (Add to Home Screen) and keep a backup file. Safari can clear a site’s data after a few weeks without a visit unless it is on the Home Screen.')}
      {:else}
        {t('Install the app from the browser menu and keep a backup file, so nothing is lost if the browser clears its data.')}
      {/if}
    </p>
  </section>


  <Reminder />
  <section aria-labelledby="lang-title">
    <h2 id="lang-title">{t('Language')}</h2>
    <LanguagePicker />
  </section>

  <section aria-labelledby="tour-title">
    <h2 id="tour-title">{t('Tour')}</h2>
    <button class="tourbtn" onclick={() => { localStorage.setItem('b4l.tour', 'again'); location.assign(at('')); }}>{t('Take the tour again')}</button>
  </section>

  <section aria-labelledby="offline-title">
    <h2 id="offline-title">{t('Use it offline')}</h2>
    <p class="quiet">{t('Reading, notes, highlights and anything kept on this device work with no connection. Some things need the internet: anything shared with other people or devices, such as sync, share links and group plans, and also radio, recorded voices and downloads.')}</p>
    {#if pwa.installed}
      <p class="quiet">{t('Installed. It opens from your home screen like any app.')}</p>
    {:else if pwa.canInstall}
      <button class="primary-wide" onclick={install}>{t('Install the app')}</button>
      <p class="quiet">{t('It then opens from your home screen, full screen, and this browser keeps your notes more safely.')}</p>
    {:else}
      <p class="quiet">{t('To install it, choose Add to Home Screen (or Install app) from the browser\'s menu.')}</p>
    {/if}
    {#if 'caches' in globalThis}
      {@const all = packFiles(books).length}
      {#if packing}
        <div class="pack" role="progressbar" aria-valuemin="0" aria-valuemax={all} aria-valuenow={packDone} aria-label={t('Keeping the Bible on this device')}><span style="width: {(packDone / all) * 100}%"></span></div>
        <p class="quiet">{t('Keeping the Bible on this device: {n} of {all} files.', { n: packDone, all })}</p>
      {:else if packed >= all}
        <p class="quiet">{t('The whole Bible is kept on this device, so it reads with no connection. Chapters you open are kept as you go.')}</p>
      {:else}
        <button class="secondary-wide" onclick={pack}>{t('Keep the whole Bible on this device')}</button>
        <p class="quiet">{t('About 7 MB to download. Chapters you open are kept anyway, and the app opens with no connection.')}{packFailed ? ` ${t('{n} files could not be fetched; try again with a connection.', { n: packFailed })}` : ''}</p>
      {/if}
    {/if}
  </section>

  <AccountPanel />

  <SyncPanel joinCode={syncCode} />

  <section aria-labelledby="backup-title">
    <h2 id="backup-title">{t('Backups')}</h2>
    <p class="quiet">
      {t('Backups work with the Branded 4 Life app on Android too, both ways.')}
      {#if kept > 0}
        {#if daysSince === null}
          {t('You have not saved a backup yet.')}
        {:else if daysSince === 0}
          {t('Last saved today.')}
        {:else}
          {t('Last saved {days} ago.', { days: many(daysSince, 'day') })}
        {/if}
      {/if}
    </p>
    {#if kept > 0 && (daysSince === null || daysSince >= 14)}
      <p class="nudge">{daysSince === null ? t('Save a backup file now and then, so your work is safe.') : t('It has been a while. Save a backup file to keep your work safe.')}</p>
    {/if}
    <div class="buttons">
      <button class="primary" onclick={saveFile}>{t('Save a backup file')}</button>
      <button onclick={() => fileInput.click()}>{t('Restore from a file')}</button>
      <button onclick={copyText}>{t('Copy a backup as text')}</button>
      <button onclick={() => (pasteOpen = !pasteOpen)} aria-expanded={pasteOpen}>{t('Restore from copied text')}</button>
    </div>
    <input bind:this={fileInput} type="file" accept=".json,application/json,text/plain" hidden onchange={openFile} />
    {#if pasteOpen}
      <textarea bind:value={pasted} rows="4" placeholder={t('Paste a backup here')} aria-label={t('Backup text')}></textarea>
      <button class="primary" disabled={!pasted.trim()} onclick={() => restore(pasted)}>{t('Restore')}</button>
    {/if}
    {#if message}<p class="message" role="status">{message}</p>{/if}

    {#if autoFileSupported()}
      <div class="auto">
        <h3>{t('Keep a backup file up to date')}</h3>
        {#if autoFileState.name}
          <p class="quiet">
            {t('Writing every change to')} <b>{autoFileName()}</b>.
            {#if autoFileState.needsPermission}{t('The browser needs your permission again.')}{/if}
          </p>
          <div class="buttons">
            {#if autoFileState.needsPermission}<button class="primary" onclick={() => chooseAutoFile(true)}>{t('Allow')}</button>{/if}
            <button onclick={stopAutoFile}>{t('Stop')}</button>
          </div>
        {:else}
          <p class="quiet">{t('Choose a file, and this browser keeps it up to date as you work.')}</p>
          <button onclick={() => chooseAutoFile(false)}>{t('Choose a file')}</button>
        {/if}
      </div>
    {/if}
  </section>

  {#if snaps.length}
    <section aria-labelledby="snap-title">
      <h2 id="snap-title">{t('Automatic copies')}</h2>
      <p class="quiet">{t('A copy is kept each day you work, and before every restore. The last seven are kept in this browser.')}</p>
      <ul class="snaps">
        {#each snaps as s (s.at)}
          <li>
            <span>{when(s.at)}<small>{t(s.why)}</small></span>
            <button onclick={() => restore(s.text)}>{t('Bring back')}</button>
          </li>
        {/each}
      </ul>
    </section>
  {/if}

  <section aria-labelledby="study-title">
    <h2 id="study-title">{t('Open a study someone sent')}</h2>
    <p class="quiet">{t('Paste a study code or file from the app or this site: a reading list, notes or a plan.')}</p>
    <textarea bind:value={studyText} rows="2" placeholder="gecko-study:…" aria-label={t('Study code')}></textarea>
    <button class="primary" disabled={!studyText.trim()} onclick={look}>{t('Open')}</button>
    {#if opening}
      <div class="opening">
        <p>
          <b>{opening.study.title}</b>
          <small>{opening.study.kind === 'plan' ? t('A reading plan of {days}', { days: many(opening.study.days, 'day') }) : opening.study.kind === 'list' ? t('A reading list') : t('Notes and highlights')} · {many(opening.study.entries.length, 'place')}</small>
        </p>
        <ul class="preview">
          {#each opening.study.entries.slice(0, 6) as e}
            <li>{entryName(books, e)}{#if e.note}<span> · {e.note}</span>{/if}</li>
          {/each}
          {#if opening.study.entries.length > 6}<li>{t('and {n} more', { n: opening.study.entries.length - 6 })}</li>{/if}
        </ul>
        <div class="buttons">
          <button class="primary" onclick={addIt}>{opening.study.kind === 'plan' ? t('Follow this plan') : t('Add to mine')}</button>
          <button onclick={() => (opening = null)}>{t('Not now')}</button>
        </div>
      </div>
    {/if}
    {#if studyMessage}<p class="message" role="status">{studyMessage}</p>{/if}
  </section>

  {#if openView}
    <nav class="more" aria-label={t('About')}>
      <button onclick={() => openView('about')}><strong>{t('Sources and credits')}</strong><span>{t('Where the texts, notes and pictures come from')}</span></button>
      <button onclick={() => openView('privacy')}><strong>{t('Privacy')}</strong><span>{t('Nothing about you is collected')}</span></button>
    </nav>
  {/if}
  {:else}
    <div class="head">
      <h1>{t('Yours')}</h1>
      <button class="gear" onclick={() => openView?.('settings')} aria-label={t('Settings')}>
        <svg viewBox="0 0 24 24" width="22" height="22" aria-hidden="true"><circle cx="12" cy="12" r="3" /><path d="M19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 1 1-2.83 2.83l-.06-.06a1.65 1.65 0 0 0-1.82-.33 1.65 1.65 0 0 0-1 1.51V21a2 2 0 1 1-4 0v-.09A1.65 1.65 0 0 0 9 19.4a1.65 1.65 0 0 0-1.82.33l-.06.06a2 2 0 1 1-2.83-2.83l.06-.06A1.65 1.65 0 0 0 4.68 15a1.65 1.65 0 0 0-1.51-1H3a2 2 0 1 1 0-4h.09A1.65 1.65 0 0 0 4.6 9a1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 1 1 2.83-2.83l.06.06A1.65 1.65 0 0 0 9 4.68a1.65 1.65 0 0 0 1-1.51V3a2 2 0 1 1 4 0v.09a1.65 1.65 0 0 0 1 1.51 1.65 1.65 0 0 0 1.82-.33l.06-.06a2 2 0 1 1 2.83 2.83l-.06.06A1.65 1.65 0 0 0 19.4 9a1.65 1.65 0 0 0 1.51 1H21a2 2 0 1 1 0 4h-.09a1.65 1.65 0 0 0-1.51 1z" /></svg>
      </button>
    </div>

    <div class="stats">
      <div><b>{read}</b><span>{t('chapters read')}</span></div>
      <div><b>{marks.filter((m) => m.note).length}</b><span>{t('notes')}</span></div>
      <div><b>{marks.filter((m) => m.highlight !== null).length}</b><span>{t('highlights')}</span></div>
    </div>

    <nav class="more" aria-label={t('Your study')}>
      {#if openPlans}<button onclick={openPlans}><strong>{t('Reading plans')}</strong><span>{t('The plans you follow, and your own')}</span></button>{/if}
      {#if openPaths}<button onclick={openPaths}><strong>{t('Study paths')}</strong><span>{t('Your progress and answers')}</span></button>{/if}
      {#if openMemory}<button onclick={openMemory}><strong>{t('Learn by heart')}</strong><span>{t('Verses you are learning, and practice')}</span></button>{/if}
      {#if openView}
        <button onclick={() => openView('journal')}><strong>{t('Prayer journal')}</strong><span>{t('What you pray for, with verses and answered days')}</span></button>
        <button onclick={() => openView('sermons')}><strong>{t('Sermon notes')}</strong><span>{t('Notes for a sermon or study, with verses opened out')}</span></button>
        <button onclick={() => openView('recap')}><strong>{t('Your year')}</strong><span>{t('What you read, learned and wrote this year')}</span></button>
        <button onclick={() => openView('notebook')}><strong>{t('Your notes as a book')}</strong><span>{t('Highlights and notes to read, print or save as a PDF')}</span></button>
      {/if}
    </nav>

  {#if readingLists.length}
    <section aria-labelledby="lists-title">
      <h2 id="lists-title">{t('Reading lists')}</h2>
      <ul class="lists">
        {#each readingLists as l (l.id)}
          <li>
            <details>
              <summary><b>{l.name}</b> <small>{many(l.size, 'place')}</small></summary>
              <ul>
                {#each l.items as it}
                  <li><button class="link" onclick={() => go({ book: it.book, chapter: Math.max(1, it.chapter) })}>{entryName(books, it)}</button></li>
                {/each}
              </ul>
              <button onclick={() => share({ kind: 'list', title: l.name, entries: l.items.map((i) => ({ ...i, note: '', highlight: null })), days: 0, planKey: null })}>{t('Share this list')}</button>
            </details>
          </li>
        {/each}
      </ul>
    </section>
  {/if}

  <section aria-labelledby="marks-title">
    <h2 id="marks-title">{t('Notes and highlights')}</h2>
    <div class="filters" role="group" aria-label={t('Show')}>
      {#each [['all', msg('All')], ['notes', msg('Notes')], ['highlights', msg('Highlights')], ['bookmarks', msg('Bookmarks')]] as [k, label]}
        <button class:on={filter === k} aria-pressed={filter === k} onclick={() => (filter = k as typeof filter)}>{t(label)}</button>
      {/each}
    </div>
    {#if marks.some((m) => m.note || m.highlight !== null)}
      <div class="buttons">
        <button onclick={() => shareNotes(null)}>{t('Share my notes')}</button>
        {#each folders as f}<button onclick={() => shareNotes(f)}>{t('Share “{name}”', { name: f })}</button>{/each}
      </div>
    {/if}
    {#if shareMessage}<p class="message" role="status">{shareMessage}</p>{/if}
    {#if shown.length === 0}
      <p class="quiet">{t('Tap a verse while reading to highlight it, bookmark it or write a note.')}</p>
    {:else}
      <ul class="marks">
        {#each shown as m (`${m.book}.${m.chapter}.${m.verse}`)}
          <li>
            <button onclick={() => go({ book: m.book, chapter: m.chapter })} data-h={m.highlight ?? undefined}>
              <span class="ref" lang="en">
                {bookName(m.book)} {m.chapter}:{m.verse}
                {#if m.bookmarked}<span aria-label={t('Bookmarked')}>★</span>{/if}
                {#if m.folder}<small>{m.folder}</small>{/if}
              </span>
              {#if m.note}<span class="note">{m.note}</span>{/if}
            </button>
          </li>
        {/each}
      </ul>
    {/if}
  </section>


    <button class="kept" class:warn={status.state === 'failed'} onclick={() => openView?.('settings')}>
      <span class="dot" aria-hidden="true"></span>
      {status.state === 'failed' ? t('The last change could not be saved. Save a backup file now.') : t('Saved on this device. Backups and sync are in Settings.')}
    </button>
  {/if}
</div>

<style>
  .head {
    display: flex;
    align-items: center;
    justify-content: space-between;
  }
  .head h1 {
    margin: 0;
  }
  .gear,
  .back {
    display: inline-flex;
    align-items: center;
    gap: 0.4em;
    border: none;
    background: none;
    color: var(--muted);
    font: inherit;
    cursor: pointer;
  }
  .gear {
    justify-content: center;
    width: 44px;
    height: 44px;
    padding: 0;
    border: none;
    border-radius: 50%;
    background: none;
    color: var(--text);
  }
  .gear:hover {
    background: color-mix(in srgb, var(--text) 6%, transparent);
  }
  .back {
    justify-self: start;
    min-height: 44px;
    padding: 0;
    border: none;
    border-radius: 0;
    background: none;
    font-size: 0.92rem;
  }
  .gear svg,
  .back svg {
    fill: none;
    stroke: currentColor;
    stroke-width: 1.6;
    stroke-linecap: round;
    stroke-linejoin: round;
  }
  .stats {
    display: grid;
    grid-template-columns: repeat(3, 1fr);
    border-top: 1px solid var(--line);
    border-bottom: 1px solid var(--line);
    margin-top: calc(-1 * var(--space-3));
  }
  .stats div {
    display: grid;
    gap: 4px;
    padding: var(--space-4) 0;
    text-align: center;
  }
  .stats div + div {
    border-left: 1px solid var(--line);
  }
  .stats b {
    font-family: var(--reading-font);
    font-weight: 400;
    font-size: 1.9rem;
    line-height: 1;
  }
  .stats span {
    font-size: 0.74rem;
    color: var(--muted);
    letter-spacing: 0.04em;
  }
  .kept {
    display: flex;
    align-items: center;
    gap: var(--space-2);
    min-height: 44px;
    padding: 0;
    border: none;
    background: none;
    color: var(--muted);
    font: inherit;
    font-size: 0.86rem;
    text-align: left;
    cursor: pointer;
  }
  .kept.warn {
    color: #ff8a80;
  }
  .mine {
    max-width: 680px;
    margin: 0 auto;
    padding: var(--space-5) var(--space-5) 150px;
    display: grid;
    gap: var(--space-6);
  }
  h1 {
    font-family: var(--heading-font), serif;
    font-weight: 400;
    letter-spacing: -0.01em;
    font-size: clamp(2.2rem, 9vw, 3.2rem);
    line-height: 1.05;
    margin: var(--space-2) 0 0;
  }
  h2 {
    font-family: var(--ui-font);
    font-size: 0.74rem;
    font-weight: 600;
    letter-spacing: 0.16em;
    text-transform: uppercase;
    color: var(--accent);
    margin: 0 0 var(--space-3);
  }
  h3 {
    font-size: 1rem;
    margin: 0 0 var(--space-2);
  }
  section {
    animation: rise var(--dur-calm) var(--ease-out) both;
  }
  section:nth-of-type(2) { animation-delay: 60ms; }
  section:nth-of-type(3) { animation-delay: 120ms; }
  section:nth-of-type(4) { animation-delay: 180ms; }
  @keyframes rise {
    from {
      opacity: 0;
      transform: translateY(16px);
    }
  }
  .safe {
    background: color-mix(in srgb, var(--raised) 80%, transparent);
    border: 1px solid var(--line);
    border-radius: var(--radius);
    padding: var(--space-5);
    backdrop-filter: blur(12px);
  }
  .big {
    font-family: var(--heading-font), serif;
    font-size: 2rem;
    margin: 0;
    line-height: 1.2;
  }
  .big small {
    display: block;
    font-family: var(--ui-font);
    font-size: 0.9rem;
    color: var(--muted);
  }
  .state {
    display: flex;
    align-items: center;
    gap: var(--space-2);
    margin: var(--space-4) 0 0;
  }
  .state.warn {
    color: #ff8a80;
  }
  .dot {
    width: 10px;
    height: 10px;
    border-radius: 50%;
    background: var(--accent);
    box-shadow: 0 0 0 0 var(--accent);
    animation: breathe 3s ease-in-out infinite;
  }
  @keyframes breathe {
    50% {
      box-shadow: 0 0 0 6px color-mix(in srgb, var(--accent) 0%, transparent);
    }
  }
  .quiet {
    color: var(--muted);
    margin: var(--space-2) 0;
  }
  .nudge {
    color: var(--accent);
    margin: var(--space-2) 0;
  }
  .buttons,
  .filters {
    display: flex;
    flex-wrap: wrap;
    gap: var(--space-2);
    margin-top: var(--space-3);
  }
  button {
    min-height: 44px;
    padding: 0 var(--space-4);
    border-radius: 999px;
    border: 1px solid var(--line);
    background: var(--surface);
    color: var(--text);
    font: inherit;
    cursor: pointer;
  }
  button.primary {
    background: var(--accent);
    border-color: var(--accent);
    color: var(--base);
    font-weight: 600;
  }
  button:disabled {
    opacity: 0.5;
  }
  .filters button.on {
    border-color: var(--accent);
    color: var(--accent);
  }
  textarea {
    width: 100%;
    margin: var(--space-3) 0 var(--space-2);
    border-radius: 12px;
    border: 1px solid var(--line);
    background: var(--surface);
    color: var(--text);
    font: 0.85rem/1.4 ui-monospace, monospace;
    padding: var(--space-3);
  }
  .message {
    margin-top: var(--space-3);
    padding: var(--space-3) var(--space-4);
    border-radius: 12px;
    background: color-mix(in srgb, var(--accent) 14%, transparent);
  }
  .auto {
    margin-top: var(--space-5);
    padding-top: var(--space-4);
    border-top: 1px solid var(--line);
  }
  ul {
    list-style: none;
    margin: var(--space-3) 0 0;
    padding: 0;
    display: grid;
    gap: var(--space-2);
  }
  .opening {
    margin-top: var(--space-4);
    padding: var(--space-4);
    border: 1px solid var(--accent);
    border-radius: var(--radius);
    animation: rise var(--dur-calm) var(--ease-spring);
  }
  .opening p {
    margin: 0;
  }
  .opening small,
  .lists small {
    display: block;
    color: var(--muted);
  }
  .preview {
    color: var(--muted);
    font-size: 0.9rem;
    gap: var(--space-1);
  }
  .lists summary {
    cursor: pointer;
    min-height: 44px;
    padding: var(--space-2) 0;
  }
  .lists ul {
    margin: 0 0 var(--space-3);
  }
  .link {
    border: none;
    background: none;
    padding: 0;
    min-height: 36px;
    color: var(--accent);
  }
  .snaps li {
    display: flex;
    justify-content: space-between;
    align-items: center;
    gap: var(--space-3);
  }
  .snaps small {
    display: block;
    color: var(--muted);
    font-size: 0.8rem;
  }
  .marks button {
    width: 100%;
    text-align: left;
    border-radius: 14px;
    padding: var(--space-3) var(--space-4);
    display: grid;
    gap: var(--space-1);
    border-left: 4px solid var(--line);
  }
  .marks button[data-h='0'] { border-left-color: rgb(255 214 0); }
  .marks button[data-h='1'] { border-left-color: rgb(102 187 106); }
  .marks button[data-h='2'] { border-left-color: rgb(66 165 245); }
  .marks button[data-h='3'] { border-left-color: rgb(236 64 122); }
  .ref {
    font-weight: 600;
  }
  .ref span {
    color: var(--accent);
  }
  .ref small {
    font-weight: 400;
    color: var(--muted);
    margin-left: var(--space-2);
  }
  .note {
    font-family: var(--reading-font);
    color: var(--muted);
    white-space: pre-wrap;
    display: -webkit-box;
    -webkit-line-clamp: 3;
    line-clamp: 3;
    -webkit-box-orient: vertical;
    overflow: hidden;
  }
  .primary-wide,
  .secondary-wide {
    width: 100%;
    min-height: 50px;
    border-radius: 999px;
    font: inherit;
    font-weight: 700;
    cursor: pointer;
  }
  .primary-wide {
    border: none;
    background: var(--accent);
    color: var(--base);
  }
  .secondary-wide {
    border: 1px solid var(--accent);
    background: none;
    color: var(--accent);
  }
  .pack {
    height: 8px;
    border-radius: 4px;
    background: color-mix(in srgb, var(--line) 70%, transparent);
    overflow: hidden;
  }
  .pack span {
    display: block;
    height: 100%;
    background: var(--accent);
    transition: width 0.2s linear;
  }
  .more {
    display: grid;
  }
  .more button {
    position: relative;
    min-height: 0;
    border-radius: 0;
    display: grid;
    gap: 3px;
    padding: var(--space-4) 28px var(--space-4) 0;
    border: none;
    border-bottom: 1px solid color-mix(in srgb, var(--line) 55%, transparent);
    background: none;
    color: var(--text);
    font: inherit;
    text-align: left;
    cursor: pointer;
  }
  .more button::after {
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
  .more strong {
    font-family: var(--reading-font);
    font-size: 1.16rem;
    font-weight: 500;
  }
  .more span {
    color: var(--muted);
    font-size: 0.95rem;
  }
  .tourbtn { min-height: 44px; padding: 0 var(--space-4); border-radius: 999px; border: 1px solid var(--line); background: none; color: var(--text); font: inherit; cursor: pointer; }
</style>
