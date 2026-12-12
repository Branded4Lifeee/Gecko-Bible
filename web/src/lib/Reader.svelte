<script lang="ts">
  import { t as tr } from './i18n/index.svelte';
  import { flushSync } from 'svelte';
  import { chapter as loadChapter, translated, warm, direction, engravings, skipped as loadSkipped, TRANSLATIONS, TRANSLATION_LANG, HeldError, type Book, type Verse, type Engraving, type Skipped } from './data';
  import { lines, letter, indent } from './layout';
  import ArtBlock from './ArtBlock.svelte';
  import MarkBar from './MarkBar.svelte';
  import StudyPanel from './StudyPanel.svelte';
  import { chapterRead } from './plans';
  import { chapterMarks, onChange, markRead, markUnread, isRead, type Mark } from './user/store';
  import { saving } from './user/status.svelte';
  import { onMount } from 'svelte';
  import { settings, type Place } from './settings.svelte';
  import { step } from './route.svelte';
  import { listen, play } from './listen.svelte';
  import TogetherSheet from './TogetherSheet.svelte';
  import { together, share as shareHere, here, joinRoom, resumeRoom } from './together/together.svelte';
  import { roomCodeFrom } from './together/code';

  let {
    books,
    place,
    go,
    held,
  }: { books: Book[]; place: Place; go: (p: Place, from?: 'next' | 'prev' | 'pick') => void; held: string[] } = $props();

  let verses: Verse[] = $state([]);
  let other: Map<number, string> = $state(new Map());
  let otherNote = $state('');
  let shown: Place | null = $state(null);
  let rulerY = $state(0);
  let presenting = $state(false);
  let art: Engraving[] = $state([]);
  let skips: Skipped[] = $state([]);
  let opened: Set<number> = $state(new Set());
  let marks: Map<number, Mark> = $state(new Map());
  let selected: number | null = $state(null);
  let read = $state(false);
  let studying = $state(false);
  let studied: { verse: number; label: string; lang: Verse['lang']; text: string } | null = $state(null);
  // Keep the verse being read on the screen.
  $effect(() => {
    const i = listen.ord;
    if (!speakingHere || i < 0 || !listen.playing) return;
    const el = document.querySelectorAll<HTMLElement>('.verse')[i];
    if (!el) return;
    const r = el.getBoundingClientRect();
    if (r.top < 80 || r.bottom > innerHeight - 180) el.scrollIntoView({ block: 'center', behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'instant' : 'smooth' });
  });
  // Copying words from the chapter adds where they come from.
  $effect(() => {
    function onCopy(e: ClipboardEvent) {
      const sel = getSelection();
      const s2 = shown as Place | null;
      if (!sel || sel.isCollapsed || !s2 || !e.clipboardData) return;
      const inside = (n: Node | null) => (n instanceof Element ? n : n?.parentElement)?.closest<HTMLElement>('.verse');
      const a = inside(sel.anchorNode);
      const b = inside(sel.focusNode);
      if (!a || !b) return;
      const nums = [Number(a.dataset.v), Number(b.dataset.v)].filter((n) => n > 0).sort((x, y) => x - y);
      const book = books.find((x) => x.id === s2.book);
      if (!book || !nums.length) return;
      const ref = `${book.name} ${s2.chapter}:${nums[0]}${nums[1] !== nums[0] ? `–${nums[1]}` : ''}`;
      e.clipboardData.setData('text/plain', `${sel.toString().trim().replace(/\s+/g, ' ')} (${ref})`);
      e.preventDefault();
    }
    document.addEventListener('copy', onCopy);
    return () => document.removeEventListener('copy', onCopy);
  });
  const speakingHere = $derived.by(() => {
    const s = shown as Place | null;
    return !!s && listen.place?.book === s.book && listen.place?.chapter === s.chapter;
  });

  // Marks and progress of the chapter on show, kept fresh when they change here or in another tab.
  async function refreshMarks() {
    if (!shown) return;
    const at = shown;
    const [m, r] = await Promise.all([chapterMarks(at.book, at.chapter), isRead(at.book, at.chapter)]);
    if (shown && shown.book === at.book && shown.chapter === at.chapter) {
      marks = m;
      read = r;
    }
  }
  $effect(() => {
    if (shown) void refreshMarks();
  });
  onMount(() => onChange(() => void refreshMarks()));

  // Reading with a friend: a link ending in #with=CODE joins the room; a
  // reload goes back into the room of this visit.
  let withFriend = $state(false);
  onMount(() => {
    const code = location.hash.startsWith('#with=') ? roomCodeFrom(location.hash) : null;
    if (code) {
      history.replaceState(history.state, '', location.pathname + location.search);
      void joinRoom(code).then(() => (withFriend = true), () => {});
    } else resumeRoom();
  });
  // Tell the room where this device is and what is highlighted here.
  $effect(() => {
    const s = shown as Place | null;
    if (!s || !together.code) return;
    const v = selected !== null && verses[selected] ? number(verses[selected]) : null;
    shareHere(s.book, s.chapter, v, marks);
  });
  // Turn the page with a friend.
  let followed = 0;
  $effect(() => {
    const m = together.moved;
    const s = shown as Place | null;
    if (!m || !together.follow || m.at === followed || !s) return;
    followed = m.at;
    if (m.book !== s.book || m.chapter !== s.chapter) {
      document.documentElement.dataset.move = 'pick';
      go({ book: m.book, chapter: m.chapter }, 'pick');
    }
  });
  const friendsHere = $derived(shown ? here((shown as Place).book, (shown as Place).chapter) : []);
  const friendsAway = $derived(together.friends.filter((f) => !friendsHere.includes(f)));
  /** Each verse a friend here has highlighted or picked: the colour and their first letter. */
  const friendMarks = $derived.by(() => {
    const out = new Map<number, { h: number | null; who: string; picked: boolean }>();
    friendsHere.forEach((f, i) => {
      const who = (f.name.trim()[0] ?? String(i + 1)).toUpperCase();
      for (const [v, h] of f.marks) if (!out.has(v)) out.set(v, { h, who, picked: false });
      if (f.verse !== null) out.set(f.verse, { h: f.marks.get(f.verse) ?? out.get(f.verse)?.h ?? null, who, picked: true });
    });
    return out;
  });
  const friendName = (f: { name: string }, i: number) => f.name.trim() || tr('Friend {n}', { n: i + 1 });

  // A chapter counts as read once its end has been reached after a while on it.
  let lingered = false;
  let atEnd = false;
  let endEl: HTMLElement | undefined = $state();
  $effect(() => {
    if (!shown) return;
    const at = shown;
    lingered = false;
    atEnd = false;
    const t = setTimeout(() => {
      lingered = true;
      maybeRead(at);
    }, 20000);
    return () => clearTimeout(t);
  });
  $effect(() => {
    if (!endEl || !shown) return;
    const at = shown;
    const io = new IntersectionObserver(([e]) => {
      atEnd = e.isIntersecting;
      maybeRead(at);
    });
    io.observe(endEl);
    return () => io.disconnect();
  });
  function maybeRead(at: Place) {
    if (lingered && atEnd && !read) {
      read = true;
      void saving(markRead(at.book, at.chapter).then(() => chapterRead(at.book, at.chapter, books).catch(() => {})));
    }
  }
  function toggleRead() {
    if (!shown) return;
    read = !read;
    const { book, chapter } = shown;
    void saving(read ? markRead(book, chapter).then(() => chapterRead(book, chapter, books).catch(() => {})) : markUnread(book, chapter));
  }

  // Scrolls to a verse asked for (from a cross-reference, a word's uses, a
  // search) and lights it for a moment.
  function bringIntoView(n: number) {
    requestAnimationFrame(() => {
      const el = document.querySelector<HTMLElement>(`.verse[data-v="${n}"]`);
      if (!el) return;
      el.scrollIntoView({ block: 'center', behavior: 'instant' });
      el.classList.remove('flash');
      void el.offsetWidth;
      el.classList.add('flash');
    });
  }

  function pick(e: MouseEvent, i: number) {
    if ((e.target as HTMLElement).closest('button, a')) return;
    if (getSelection()?.toString()) return; // Selecting words, not the verse.
    selected = selected === i ? null : i;
  }
  let error = $state('');

  const book = $derived(books.find((b) => b.id === place.book)!);
  const prev = $derived(step(place, -1, books));
  const next = $derived(step(place, 1, books));
  const focus = $derived(settings.focus);
  const translation = $derived(focus || !settings.translation || held.includes(settings.translation) ? null : settings.translation);

  // Load the chapter, then swap it in. The swap is the moment the page
  // animates, so the old page stays until the new one is ready.
  $effect(() => {
    const want = { ...place };
    const code = translation;
    let cancelled = false;
    error = '';
    Promise.all([
      loadChapter(want.book, want.chapter),
      engravings(want.book, want.chapter).catch(() => [] as Engraving[]),
      loadSkipped(want.book, want.chapter, held.includes('kjv')).catch(() => [] as Skipped[]),
      code
        ? translated(code, want.book, want.chapter).catch((e) => (e instanceof HeldError ? 'held' : 'failed'))
        : Promise.resolve(new Map<number, string>()),
    ])
      .then(([v, a, sk, t]) => {
        if (cancelled) return;
        const swap = () => {
          verses = v;
          art = a;
          skips = sk;
          opened = new Set();
          selected = null;
          other = t instanceof Map ? t : new Map();
          otherNote =
            t === 'held'
              ? tr('This translation is not offered where you are.')
              : t === 'failed'
                ? tr('The other translation could not be loaded.')
                : code && other.size === 0
                  ? tr('{name} does not have this chapter.', { name: TRANSLATIONS[code].title })
                  : '';
          const moved = !shown || shown.book !== want.book || shown.chapter !== want.chapter;
          shown = want;
          if (moved && !want.verse) scrollTo({ top: 0, behavior: 'instant' });
          if (want.verse) bringIntoView(want.verse);
        };
        const moving = shown && (shown.book !== want.book || shown.chapter !== want.chapter);
        if (moving && document.startViewTransition && !matchMedia('(prefers-reduced-motion: reduce)').matches) {
          document.startViewTransition(() => flushSync(swap));
        } else swap();
        // Have the neighbours ready.
        if (next) warm(next.book);
        if (prev) warm(prev.book);
      })
      .catch(() => {
        if (!cancelled) error = tr('This chapter could not be loaded. Check the connection and try again.');
      });
    return () => {
      cancelled = true;
    };
  });

  // Each engraving goes above the first verse it pictures; each skipped verse
  // number is noted after the verse before it.
  const number = (v: Verse) => parseInt(v.label, 10);
  const artAt = $derived.by(() => {
    const at = new Map<number, Engraving[]>();
    if (focus || !settings.showArt) return at;
    for (const a of art) {
      const i = verses.findIndex((v) => number(v) >= a.from);
      if (i >= 0) at.set(i, [...(at.get(i) ?? []), a]);
    }
    return at;
  });
  const skipAfter = $derived.by(() => {
    const at = new Map<number, Skipped[]>();
    if (focus) return at;
    for (const s of skips) {
      let i = -1;
      verses.forEach((v, j) => {
        if (number(v) < s.number) i = j;
      });
      if (i >= 0) at.set(i, [...(at.get(i) ?? []), s]);
    }
    return at;
  });
  const showNotes = $derived(!focus && settings.showNotes);

  function toggleNotes(i: number) {
    const next = new Set(opened);
    if (next.has(i)) next.delete(i);
    else next.add(i);
    opened = next;
  }

  function move(to: Place | null, dir: 'next' | 'prev') {
    if (!to) return;
    document.documentElement.dataset.move = dir;
    go(to, dir);
  }

  // Keyboard: arrows between chapters, unless typing or a dialog is open.
  function onkey(e: KeyboardEvent) {
    if (e.defaultPrevented || e.altKey || e.ctrlKey || e.metaKey) return;
    const t = e.target as HTMLElement;
    if (t.closest('input, textarea, select, dialog, [contenteditable]')) return;
    if (e.key === 'ArrowRight') move(next, 'next');
    else if (e.key === 'ArrowLeft') move(prev, 'prev');
  }

  // The page moves with a swipe, and a moved element holds anything fixed
  // inside it, so the verse tools are kept at the end of the page instead.
  function toBody(node: HTMLElement) {
    document.body.appendChild(node);
    return { destroy: () => node.remove() };
  }

  // Swipe: the page follows the finger, then either goes or springs back.
  let dx = $state(0);
  let dragging = $state(false);
  let start: { x: number; y: number; id: number; locked: boolean | null } | null = null;
  function down(e: PointerEvent) {
    if (e.pointerType === 'mouse') return;
    start = { x: e.clientX, y: e.clientY, id: e.pointerId, locked: null };
  }
  function moveFinger(e: PointerEvent) {
    if (!start || e.pointerId !== start.id) return;
    const x = e.clientX - start.x;
    const y = e.clientY - start.y;
    if (start.locked === null && Math.hypot(x, y) > 10) start.locked = Math.abs(x) > Math.abs(y) * 1.4;
    if (!start.locked) return;
    dragging = true;
    const edge = (x > 0 && !prev) || (x < 0 && !next);
    dx = edge ? x * 0.15 : x;
  }
  function up(e: PointerEvent) {
    if (!start || e.pointerId !== start.id) return;
    const go = dragging && Math.abs(dx) > Math.min(110, innerWidth * 0.22);
    const dir = dx < 0 ? 'next' : 'prev';
    start = null;
    dragging = false;
    if (go) {
      dx = 0;
      move(dir === 'next' ? next : prev, dir);
    } else dx = 0;
  }
</script>

<svelte:window onkeydown={onkey} onpointermove={(e) => (rulerY = e.clientY)} />

{#if presenting && shown}
  {#await import('./Presenter.svelte') then { default: Presenter }}<Presenter {books} place={shown as Place} close={() => (presenting = false)} />{/await}
{/if}

{#if settings.ruler && rulerY > 0}
  <div class="ruler" aria-hidden="true" style="--y: {rulerY}px"></div>
{/if}

<div
  class="chapter"
  class:airy={settings.airy}
  class:dragging
  style="--dx: {dx}px; --size: {settings.textSize}px; --spacing: {settings.lineSpacing}; --reading: {settings.font === 'clear'
    ? "'Atkinson Hyperlegible', system-ui, sans-serif"
    : "'Spectral', Georgia, serif"}"
  onpointerdown={down}
  onpointermove={moveFinger}
  onpointerup={up}
  onpointercancel={up}
  role="presentation"
>
  {#if error}
    <p class="error" role="alert">{error}</p>
  {:else if shown}
    <article aria-labelledby="chapter-title">
      <h1 id="chapter-title">
        <span class="book">{books.find((b) => b.id === shown!.book)?.name}</span>
        {#if (books.find((b) => b.id === shown!.book)?.chapters ?? 1) > 1}<span class="number">{shown.chapter}</span>{/if}
      </h1>
      <div class="hears">
      <button class="hear" onclick={() => shown && play(shown)}><span aria-hidden="true">▶</span> {tr('Listen')}</button>
      <button class="hear" onclick={() => (presenting = true)}><span aria-hidden="true">▢</span> {tr('Present')}</button>
      <button class="hear" class:on={!!together.code} onclick={() => (withFriend = true)}><span aria-hidden="true">◎</span> {tr('With a friend')}</button>
      </div>
      {#if together.code}
        <button class="together" onclick={() => (withFriend = true)}>
          {#if together.status !== 'on'}
            {tr('Reading together')} · {tr('Connecting…')}
          {:else if !together.friends.length}
            {tr('Reading together')} · {tr('Waiting for your friend')}
          {:else if friendsHere.length}
            {tr('Reading together with {names}', { names: friendsHere.map((f) => friendName(f, together.friends.indexOf(f))).join(', ') })}
          {:else}
            {tr('{name} is reading {place}', { name: friendName(friendsAway[0], 0), place: `${books.find((b) => b.id === friendsAway[0].book)?.name} ${friendsAway[0].chapter}` })}
          {/if}
        </button>
      {/if}
      {#if shown.chapter === 1 && !focus}
        {@const b = books.find((x) => x.id === shown!.book)}
        {#if b?.intro}
          <p class="intro">{b.intro}{#if b.date}<span>{b.date}</span>{/if}</p>
        {/if}
      {/if}
      {#if translation && otherNote}<p class="other-note">{otherNote}</p>{/if}
      {#each verses as v, i (i)}
        {#each artAt.get(i) ?? [] as a (a.n)}<ArtBlock art={a} />{/each}
        {#if v.heading && !focus}<h2 class="heading">{v.heading}</h2>{/if}
        {@const set = lines(v.english, v.setting, showNotes)}
        {@const poem = !!v.setting?.l?.length}
        {@const m = marks.get(number(v))}
        <!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
        <div
          class="verse"
          class:title={v.label === '0'}
          class:gap={!focus && v.setting?.g && !v.heading}
          class:poem
          class:picked={selected === i}
          class:speaking={speakingHere && listen.ord === i}
          style:--fill={speakingHere && listen.ord === i ? listen.fill : undefined}
          data-h={m?.highlight ?? undefined}
          data-fh={friendMarks.get(number(v))?.h ?? undefined}
          class:friend-picked={friendMarks.get(number(v))?.picked}
          data-v={number(v)}
          onclick={(e) => pick(e, i)}
        >
          {#if friendMarks.has(number(v))}
            <span class="friend" title={tr('A friend marked this verse')} aria-label={tr('A friend marked this verse')}>{friendMarks.get(number(v))?.who}</span>
          {/if}
          {#if m && (m.bookmarked || m.note) && !focus}
            <span class="marks" aria-label={[m.bookmarked && tr('Bookmarked'), m.note && tr('Has a note')].filter(Boolean).join(', ')}>
              {#if m.bookmarked}★{/if}{#if m.note}✎{/if}
            </span>
          {/if}
          {#each set as line, li}
            <p
              class="line"
              class:right={line.level === 7}
              class:centre={line.level === 8}
              style:padding-left={poem ? `${indent(line.level) * 1.4 + (poem ? 1.6 : 0)}em` : undefined}
            >
              {#if li === 0 && v.label !== '0'}<sup class="num">{v.label}</sup>{/if}<span lang="en"
                >{#each line.pieces as piece}{#if 'text' in piece}{piece.text}{:else}<button
                      class="fn"
                      aria-label="Footnote {letter(piece.note)}"
                      aria-expanded={opened.has(i)}
                      onclick={() => toggleNotes(i)}>{letter(piece.note)}</button
                    >{/if}{/each}</span
              >
            </p>
          {/each}
          {#if showNotes && opened.has(i) && v.setting?.n}
            <ol class="notes" aria-label={tr('Footnotes')}>
              {#each v.setting.n as [, note], n}
                <li><b>{letter(n)}</b> {note}</li>
              {/each}
            </ol>
          {/if}
          {#if !focus && settings.showOriginal && v.original}
            <p class="original" class:hebrew={direction(v.lang) === 'rtl'} lang={v.lang ?? undefined} dir={direction(v.lang)}>{v.original}</p>
          {/if}
          {#if translation && other.get(number(v))}
            <p class="other" lang={TRANSLATION_LANG[translation]}>
              <b>{TRANSLATIONS[translation].short}</b>
              {other.get(number(v))}
            </p>
          {/if}
        </div>
        {#each skipAfter.get(i) ?? [] as sk (sk.number)}
          <details class="skipped">
            <summary>{tr('Verse {n} is not in the oldest manuscripts, so the main text skips it.', { n: sk.number })}</summary>
            {#if sk.text}
              <p><sup class="num">{sk.number}</sup>{sk.text}</p>
              <p class="source">{sk.source}</p>
            {/if}
          </details>
        {/each}
      {/each}
    </article>

    <div class="end" bind:this={endEl}>
      <button class="read listen" onclick={() => shown && play(shown, selected ?? undefined)}>
        <span aria-hidden="true">▶</span> {tr('Listen')}
      </button>
      <button class="read" class:on={read} onclick={toggleRead} aria-pressed={read}>
        <span aria-hidden="true">{read ? '✓' : '○'}</span>
        {read ? tr('Read') : tr('Mark as read')}
      </button>
    </div>

    {#if selected !== null && verses[selected] && shown}
      {@const v = verses[selected]}
      {@const b = books.find((x) => x.id === shown!.book)}
      <div class="portal" use:toBody>
      <MarkBar
        book={shown.book}
        chapter={shown.chapter}
        verse={number(v)}
        title="{b?.name} {shown.chapter}:{v.label}"
        text={v.english}
        onclose={() => (selected = null)}
        onstudy={() => {
          studied = { verse: number(v), label: v.label, lang: v.lang, text: v.english };
          studying = true;
        }}
      />
      </div>
    {/if}

    <TogetherSheet bind:open={withFriend} place={shown} {books} go={(p) => {
      withFriend = false;
      document.documentElement.dataset.move = 'pick';
      go(p, 'pick');
    }} />

    {#if studied && shown}
      <StudyPanel
        bind:open={studying}
        {books}
        book={shown.book}
        chapter={shown.chapter}
        verse={studied.verse}
        label={studied.label}
        lang={studied.lang}
        text={studied.text}
        {held}
        go={(p) => {
          selected = null;
          document.documentElement.dataset.move = 'pick';
          go(p, 'pick');
        }}
      />
    {/if}

    <nav class="turn" aria-label={tr('Chapters')}>
      <button disabled={!prev} onclick={() => move(prev, 'prev')}>
        <span aria-hidden="true">‹</span>
        {prev ? `${books.find((b) => b.id === prev.book)?.name} ${prev.chapter}` : ''}
      </button>
      <button disabled={!next} onclick={() => move(next, 'next')}>
        {next ? `${books.find((b) => b.id === next.book)?.name} ${next.chapter}` : ''}
        <span aria-hidden="true">›</span>
      </button>
    </nav>
  {:else}
    <div class="loading" aria-label={tr('Loading {place}', { place: `${book?.name} ${place.chapter}` })}>
      {#each { length: 8 } as _, i}<span style="--w: {100 - ((i * 37) % 30)}%"></span>{/each}
    </div>
  {/if}
</div>

<style>
  .chapter {
    max-width: 720px;
    margin: 0 auto;
    padding: var(--space-4) var(--space-5) 140px;
    transform: translateX(var(--dx));
    transition: transform var(--dur-calm) var(--ease-spring);
    touch-action: pan-y;
    view-transition-name: chapter;
  }
  .chapter.dragging {
    transition: none;
  }

  h1 {
    font-family: var(--heading-font), serif;
    font-weight: 600;
    text-align: center;
    margin: var(--space-6) 0 var(--space-6);
    line-height: 1;
  }
  h1 .book {
    display: block;
    font-family: var(--ui-font);
    font-size: 0.74rem;
    font-weight: 600;
    letter-spacing: 0.26em;
    text-transform: uppercase;
    color: var(--accent);
    margin-bottom: var(--space-3);
  }
  h1 .number {
    font-size: clamp(3.5rem, 14vw, 5.5rem);
    font-weight: 400;
  }
  /* A short gold rule under the number, like a printed chapter opening. */
  h1::after {
    content: '';
    display: block;
    width: 36px;
    height: 1px;
    margin: var(--space-5) auto 0;
    background: linear-gradient(90deg, transparent, var(--accent), transparent);
  }

  .intro {
    text-align: center;
    max-width: 30em;
    margin: calc(-1 * var(--space-4)) auto var(--space-6);
    font-family: var(--reading);
    font-style: italic;
    font-size: 1.05rem;
    color: var(--muted);
  }
  .intro span {
    display: block;
    font-family: var(--ui-font);
    font-style: normal;
    font-size: 0.8rem;
    margin-top: var(--space-2);
    opacity: 0.85;
  }

  .heading {
    font-family: var(--heading-font), serif;
    font-size: 1.05rem;
    font-style: italic;
    font-weight: 400;
    letter-spacing: 0.01em;
    color: var(--accent);
    margin: var(--space-6) 0 var(--space-3);
  }

  .verse {
    font-family: var(--reading);
    font-size: var(--size);
    line-height: calc(1.65 * var(--spacing));
    margin: 0 0 calc(var(--space-3) * var(--spacing));
    content-visibility: auto;
    contain-intrinsic-size: auto 4em;
  }
  .verse {
    position: relative;
    border-radius: 8px;
    cursor: pointer;
    transition: background-color var(--dur-quick), box-shadow var(--dur-quick);
  }
  .verse[data-h] > .line span {
    border-radius: 3px;
    box-decoration-break: clone;
    -webkit-box-decoration-break: clone;
  }
  .verse[data-h='0'] > .line span { background: rgb(255 214 0 / 0.4); }
  .verse[data-h='1'] > .line span { background: rgb(102 187 106 / 0.4); }
  .verse[data-h='2'] > .line span { background: rgb(66 165 245 / 0.4); }
  .verse[data-h='3'] > .line span { background: rgb(236 64 122 / 0.4); }
  /* A friend's highlights: a coloured underline, so they read apart from your own. */
  .verse[data-fh] > .line span { text-decoration: underline 3px; text-underline-offset: 5px; text-decoration-skip-ink: none; }
  .verse[data-fh='0'] > .line span { text-decoration-color: rgb(255 214 0 / 0.85); }
  .verse[data-fh='1'] > .line span { text-decoration-color: rgb(102 187 106 / 0.85); }
  .verse[data-fh='2'] > .line span { text-decoration-color: rgb(66 165 245 / 0.85); }
  .verse[data-fh='3'] > .line span { text-decoration-color: rgb(236 64 122 / 0.85); }
  .verse.friend-picked { box-shadow: inset -3px 0 0 color-mix(in srgb, var(--accent) 70%, transparent); }
  .friend {
    float: right;
    width: 1.4rem;
    height: 1.4rem;
    margin-left: var(--space-2);
    border-radius: 50%;
    display: grid;
    place-items: center;
    font: 600 0.7rem var(--ui-font);
    color: var(--base);
    background: var(--accent);
  }
  .together {
    display: block;
    margin: calc(-1 * var(--space-3)) auto var(--space-5);
    padding: var(--space-2) var(--space-4);
    border-radius: 999px;
    border: 1px solid color-mix(in srgb, var(--accent) 50%, transparent);
    background: color-mix(in srgb, var(--accent) 8%, transparent);
    color: var(--text);
    font: inherit;
    font-size: 0.9rem;
    cursor: pointer;
  }
  .verse:global(.flash) {
    animation: flash 2.2s var(--ease-out);
  }
  @keyframes flash {
    0%,
    30% {
      background: color-mix(in srgb, var(--accent) 24%, transparent);
      box-shadow: 0 0 0 6px color-mix(in srgb, var(--accent) 24%, transparent);
    }
  }
  /* The verse being read aloud, lit from the left as far as it has been said. */
  .verse.speaking {
    background: linear-gradient(90deg, color-mix(in srgb, var(--accent) 18%, transparent) calc(var(--fill, 0) * 100%), color-mix(in srgb, var(--accent) 6%, transparent) calc(var(--fill, 0) * 100%));
    box-shadow: -4px 0 0 var(--accent);
  }
  .chapter.airy {
    letter-spacing: 0.06em;
    word-spacing: 0.22em;
  }
  .ruler {
    position: fixed;
    left: 0;
    right: 0;
    top: calc(var(--y) - 1.6em);
    height: 3.2em;
    z-index: 5;
    pointer-events: none;
    box-shadow: 0 0 0 100vmax rgb(0 0 0 / 0.45);
    clip-path: inset(-100vmax 0);
  }
  :global(.verse[data-hit]) { box-shadow: inset 3px 0 0 var(--accent); background: color-mix(in srgb, var(--accent) 12%, transparent); }
  .hears {
    display: flex;
    justify-content: center;
    flex-wrap: wrap;
    gap: var(--space-2);
    margin: 0 0 var(--space-4);
  }
  .hear {
    display: inline-flex;
    align-items: center;
    gap: var(--space-2);
    min-height: 40px;
    margin: 0;
    padding: 0 var(--space-4);
    border-radius: 999px;
    border: 1px solid color-mix(in srgb, var(--line) 80%, transparent);
    background: none;
    color: var(--muted);
    font: inherit;
    font-size: 0.88rem;
    letter-spacing: 0.02em;
    cursor: pointer;
    transition: color var(--dur-quick), border-color var(--dur-quick);
  }
  .hear.on { color: var(--accent); border-color: color-mix(in srgb, var(--accent) 50%, transparent); }
  .hear:hover {
    color: var(--accent);
    border-color: color-mix(in srgb, var(--accent) 50%, transparent);
  }
  .verse.picked {
    box-shadow: 0 0 0 2px color-mix(in srgb, var(--accent) 70%, transparent);
    background: color-mix(in srgb, var(--accent) 8%, transparent);
  }
  .marks {
    position: absolute;
    left: -1.3em;
    top: 0.2em;
    font-size: 0.6em;
    color: var(--accent);
    display: grid;
    line-height: 1.4;
  }
  .end {
    display: flex;
    flex-wrap: wrap;
    gap: var(--space-3);
    justify-content: center;
    margin-top: var(--space-6);
  }
  .read {
    min-height: 48px;
    padding: 0 var(--space-5);
    border-radius: 999px;
    border: 1px solid var(--line);
    background: none;
    color: var(--muted);
    font: inherit;
    cursor: pointer;
    transition: color var(--dur-quick), border-color var(--dur-quick), transform var(--dur-quick) var(--ease-spring);
  }
  .read.on {
    color: var(--accent);
    border-color: var(--accent);
  }
  .read:active {
    transform: scale(0.95);
  }
  .verse.gap {
    margin-top: calc(var(--space-5) * var(--spacing));
  }
  .verse.title {
    font-style: italic;
    color: var(--muted);
  }
  .line {
    margin: 0;
  }
  .poem .line {
    text-indent: -1.6em;
  }
  .poem .line:first-child .num {
    display: inline-block;
    width: 1.6em;
    text-indent: 0;
    text-align: right;
    padding-right: 0.5em;
    margin: 0;
  }
  .line.right {
    text-align: right;
    font-style: italic;
    color: var(--muted);
  }
  .line.centre {
    text-align: center;
    font-style: italic;
    color: var(--muted);
  }
  .num {
    color: var(--accent);
    font-family: var(--ui-font);
    font-size: 0.55em;
    font-weight: 400;
    opacity: 0.85;
    margin-right: 0.35em;
    vertical-align: 0.6em;
    line-height: 0;
  }
  .fn {
    font: 600 0.6em/1 Spectral, serif;
    color: var(--accent);
    background: none;
    border: none;
    padding: 0 0.15em;
    margin: 0;
    vertical-align: 0.7em;
    cursor: pointer;
    position: relative;
  }
  .fn::after {
    content: '';
    position: absolute;
    inset: -14px -10px;
  }
  .notes {
    list-style: none;
    margin: var(--space-2) 0;
    padding: 0 0 0 var(--space-3);
    border-left: 2px solid color-mix(in srgb, var(--accent) 60%, transparent);
    font-family: var(--ui-font);
    font-size: 0.72em;
    line-height: 1.5;
    color: var(--muted);
    animation: notes-open var(--dur-calm) var(--ease-out);
  }
  .notes b {
    color: var(--accent);
    margin-right: 0.3em;
  }
  @keyframes notes-open {
    from {
      opacity: 0;
      transform: translateY(-6px);
    }
  }
  .original {
    display: block;
    font-family: 'Noto Serif Hebrew', 'Times New Roman', serif;
    font-size: 0.92em;
    line-height: 1.85;
    color: var(--muted);
    margin: var(--space-1) 0 0;
  }
  .original:not(.hebrew) {
    font-family: 'Times New Roman', serif;
  }
  .skipped {
    margin: 0 0 var(--space-4);
    padding: var(--space-2) var(--space-3);
    border: 1px dashed var(--line);
    border-radius: 10px;
    color: var(--muted);
    font-size: 0.9rem;
  }
  .skipped summary {
    cursor: pointer;
    min-height: 32px;
  }
  .skipped p {
    font-family: var(--reading);
    font-size: 1.05rem;
    color: var(--text);
    margin: var(--space-2) 0 0;
  }
  .skipped .source {
    font-family: var(--ui-font);
    font-size: 0.8rem;
    color: var(--muted);
  }
  .other {
    display: block;
    margin: var(--space-1) 0 0;
    font-size: 0.85em;
    color: var(--muted);
    margin-top: var(--space-1);
    padding-left: var(--space-3);
    border-left: 2px solid var(--line);
  }
  .other b {
    font-family: var(--ui-font);
    font-size: 0.7em;
    letter-spacing: 0.06em;
    color: var(--accent);
    margin-right: 0.4em;
  }
  .other-note,
  .error {
    color: var(--muted);
    text-align: center;
  }

  .turn {
    display: flex;
    justify-content: space-between;
    gap: var(--space-3);
    margin-top: var(--space-6);
  }
  .turn button {
    min-height: 48px;
    display: inline-flex;
    align-items: center;
    gap: var(--space-2);
    padding: 0 var(--space-4);
    border-radius: 999px;
    border: 1px solid color-mix(in srgb, var(--line) 80%, transparent);
    background: none;
    color: var(--text);
    font: inherit;
    cursor: pointer;
    max-width: 48%;
    transition: border-color var(--dur-quick);
  }
  .turn button span {
    font-size: 1.4rem;
    line-height: 1;
    color: var(--accent);
  }
  .turn button:disabled {
    visibility: hidden;
  }

  .loading {
    padding-top: 120px;
    display: grid;
    gap: 14px;
  }
  .loading span {
    height: 14px;
    border-radius: 7px;
    background: linear-gradient(90deg, var(--line), var(--raised), var(--line));
    background-size: 200% 100%;
    animation: shimmer 1.4s linear infinite;
    width: var(--w);
  }
  @keyframes shimmer {
    to {
      background-position: -200% 0;
    }
  }
</style>
