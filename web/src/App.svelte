<script lang="ts">
  import Aurora from './lib/Aurora.svelte';
  import Reader from './lib/Reader.svelte';
  import BookSheet from './lib/BookSheet.svelte';
  import DisplaySheet from './lib/DisplaySheet.svelte';
  import { themes } from './lib/themes';
  import { books as loadBooks, type Book } from './lib/data';
  import { settings, persistSettings, type Place } from './lib/settings.svelte';
  import { parse, href } from './lib/route.svelte';
  import { at, local } from './lib/base';
  import Mine from './lib/Mine.svelte';
  import Explore from './lib/Explore.svelte';
  import Search from './lib/Search.svelte';
  import Jump from './lib/Jump.svelte';
  import Tour from './lib/Tour.svelte';
  import Today from './lib/Today.svelte';
  import Plans from './lib/Plans.svelte';
  import Guide from './lib/Guide.svelte';
  import { pwa, applyUpdate } from './lib/pwa.svelte';
  import ListenBar from './lib/ListenBar.svelte';
  import { connectListen } from './lib/listen.svelte';
  import { snapshot } from './lib/user/store';
  import { status } from './lib/user/status.svelte';
  import { startAutoFile } from './lib/user/autofile.svelte';
  import { startSync } from './lib/user/sync.svelte';
  import { t as tr, msg } from './lib/i18n/index.svelte';

  persistSettings();

  let books: Book[] = $state([]);
  let place: Place = $state({ ...settings.place });
  let held: string[] = $state([]);
  let country: string | null = $state(null);
  let pickBook = $state(false);
  let display = $state(false);
  let failed = $state(false);
  let touring = $state((() => { try { return localStorage.getItem('b4l.tour') === 'again' || (!localStorage.getItem('b4l.toured') && !localStorage.getItem('b4l.settings')); } catch { return false; } })());
  // A study sent as a link: /mine#gecko-study:... (or any address with that hash).
  const sent = decodeURIComponent(location.hash.slice(1));
  const incoming = sent.startsWith('gecko-study:') ? sent : '';
  // A sync link from another device: /mine#sync=CODE. The code stays after #, so it is never sent to the server.
  const syncCode = sent.startsWith('sync=') ? sent.slice(5) : '';
  if (incoming || syncCode) history.replaceState(null, '', at('settings'));
  type View = 'today' | 'read' | 'search' | 'mine' | 'plans' | 'guide' | 'prayer' | 'feasts' | 'light' | 'paths' | 'memory' | 'connections' | 'glance' | 'maps' | 'timeline' | 'charts' | 'about' | 'privacy' | 'study' | 'kinds' | 'compare' | 'retold' | 'variants' | 'quotes' | 'guides' | 'topics' | 'dictionary' | 'articles' | 'connect' | 'learn' | 'aramaic' | 'library' | 'shelf' | 'stories' | 'prayerbook' | 'group' | 'sermons' | 'journal' | 'recap' | 'notebook' | 'radio' | 'shared' | 'studies' | 'explore' | 'settings';
  function viewAt(path: string): View {
    const p = local(path);
    for (const v of ['read', 'search', 'mine', 'plans', 'guide', 'prayer', 'feasts', 'light', 'paths', 'memory', 'connections', 'glance', 'maps', 'timeline', 'charts', 'about', 'privacy', 'study', 'kinds', 'compare', 'retold', 'variants', 'quotes', 'guides', 'topics', 'dictionary', 'articles', 'connect', 'learn', 'aramaic', 'library', 'shelf', 'stories', 'prayerbook', 'group', 'sermons', 'journal', 'recap', 'notebook', 'radio', 'shared', 'studies', 'explore', 'settings'] as const) if (p === `/${v}` || p.startsWith(`/${v}/`)) return v;
    return 'today';
  }
  const planAt = (path: string) => /^\/plans\/([^/]+)/.exec(local(path))?.[1] ?? null;
  let view: View = $state(incoming || syncCode ? 'settings' : viewAt(location.pathname));
  let planKey: string | null = $state(planAt(location.pathname));
  const pathAt = (path: string) => {
    const m = /^\/paths\/([^/]+)(?:\/(\d+))?/.exec(local(path));
    return { id: m ? decodeURIComponent(m[1]) : null, step: m?.[2] ? Number(m[2]) - 1 : null };
  };
  let pathRoute = $state(pathAt(location.pathname));
  /** The item open in a view that has one: a place on the map, a chart. */
  const subAt = (path: string) => {
    const m = /^\/(?:explore|maps|charts|kinds|compare|retold|guides|topics|articles|learn|aramaic|stories|prayerbook|group|sermons|shared|studies)\/([^/]+)/.exec(local(path))?.[1];
    return m ? decodeURIComponent(m) : null;
  };
  let subKey: string | null = $state(subAt(location.pathname));
  function openSub(v: View, key: string | null) {
    const swap = () => {
      view = v;
      subKey = key;
      scrollTo({ top: 0, behavior: 'instant' });
    };
    document.documentElement.dataset.move = 'pick';
    if (document.startViewTransition && !matchMedia('(prefers-reduced-motion: reduce)').matches) document.startViewTransition(swap);
    else swap();
    history.pushState(null, '', at(key ? `${v}/${encodeURIComponent(key)}` : v));
  }
  const TITLES: Record<View, string> = { today: msg('Today'), read: '', search: msg('Search'), mine: msg('Yours'), plans: msg('Reading plans'), guide: msg('How are you?'), prayer: msg('Daily prayer'), feasts: msg('Feasts and seasons'), light: msg('Daily Light'), paths: msg('Study paths'), memory: msg('Learn by heart'), connections: msg('Every connection'), glance: msg('Your Bible at a glance'), maps: msg('Maps'), timeline: msg('Timeline'), charts: msg('Charts and family trees'), about: msg('Sources and credits'), privacy: msg('Privacy'), study: msg('Study'), kinds: msg('Browse by kind'), compare: msg('Side by side'), retold: msg('Told again'), variants: msg('Where the copies differ'), quotes: msg('The Old Testament in the New'), guides: msg('Book guides'), topics: msg('Topics'), dictionary: msg('Dictionary'), articles: msg('Themes and people'), connect: msg('Connections'), learn: msg('Learn Hebrew and Greek'), aramaic: msg('Aramaic'), library: msg('Library'), shelf: msg('Your bookshelf'), stories: msg('Story books'), prayerbook: msg('Prayer book'), group: msg('Reading plan'), sermons: msg('Sermon notes'), journal: msg('Prayer journal'), recap: msg('Your year'), notebook: msg('Your notes as a book'), radio: msg('Christian radio'), shared: msg('Shared with you'), studies: msg('Your studies'), explore: msg('Explore'), settings: msg('Settings') };
  const addressOf = (v: View) => (v === 'read' ? href(place, books) : v === 'today' ? at('') : at(v));

  // A copy of everything once a day, kept in the browser (see Yours).
  void snapshot().catch(() => {});
  void startAutoFile();
  void startSync().catch(() => {});
  document.addEventListener('visibilitychange', () => {
    if (document.hidden) void snapshot().catch(() => {});
  });

  function show(next: View) {
    if (view === next) return;
    const swap = () => {
      view = next;
      scrollTo({ top: 0, behavior: 'instant' });
    };
    document.documentElement.dataset.move = 'pick';
    if (document.startViewTransition && !matchMedia('(prefers-reduced-motion: reduce)').matches) document.startViewTransition(swap);
    else swap();
    if (next !== 'plans') planKey = null;
    if (next !== 'paths') pathRoute = { id: null, step: null };
    subKey = null;
    history.pushState(null, '', addressOf(next));
  }

  const t = $derived(themes[settings.theme]);
  const book = $derived(books.find((b) => b.id === place.book));

  // Colours from the chosen look.
  $effect(() => {
    const root = document.documentElement;
    root.dataset.theme = settings.theme;
    for (const [k, v] of Object.entries(t)) {
      if (typeof v === 'string' && k !== 'label') root.style.setProperty(`--${k === 'headingFont' ? 'heading-font' : k}`, v);
    }
    root.style.colorScheme = t.dark ? 'dark' : 'light';
    document.querySelector('meta[name="theme-color"]')?.setAttribute('content', t.base);
  });

  // Keep the address, the title and the saved place in step with the chapter.
  $effect(() => {
    if (!books.length || !book) return;
    if (view !== 'read') {
      document.title = `${tr(TITLES[view])} · Branded 4 Life`;
      return;
    }
    const url = href(place, books);
    if (location.pathname !== url) history.replaceState(null, '', url);
    document.title = `${book.name}${book.chapters > 1 ? ' ' + place.chapter : ''} · Branded 4 Life`;
    settings.place = { book: place.book, chapter: place.chapter };
  });

  loadBooks()
    .then((b) => {
      books = b;
      // Reading aloud turns the page along with it while the chapter is on show.
      connectListen(b, (p) => view === 'read' && go(p, 'next'));
      const fromUrl = parse(location.pathname, b);
      if (fromUrl) place = fromUrl;
      else if (!b.some((x) => x.id === place.book && place.chapter <= x.chapters)) place = { book: 1, chapter: 1 };
    })
    .catch(() => (failed = true));

  // The last answer is kept, so the same translations are held back offline.
  const useRegion = (r: { held?: unknown; country?: unknown } | null) => {
    if (r && Array.isArray(r.held)) held = r.held;
    if (r && typeof r.country === 'string') country = r.country;
  };
  try {
    useRegion(JSON.parse(localStorage.getItem('b4l.region') ?? 'null'));
  } catch {}
  fetch(at('api/region'))
    .then((r) => (r.ok ? r.json() : null))
    .then((r) => {
      useRegion(r);
      if (r) localStorage.setItem('b4l.region', JSON.stringify(r));
    })
    .catch(() => {});

  function openPath(id: string | null, step: number | null = null) {
    const swap = () => {
      view = 'paths';
      pathRoute = { id, step };
      scrollTo({ top: 0, behavior: 'instant' });
    };
    document.documentElement.dataset.move = 'pick';
    if (document.startViewTransition && !matchMedia('(prefers-reduced-motion: reduce)').matches) document.startViewTransition(swap);
    else swap();
    history.pushState(null, '', at(id ? `paths/${encodeURIComponent(id)}${step != null ? `/${step + 1}` : ''}` : 'paths'));
  }

  function openPlan(key: string | null) {
    const swap = () => {
      view = 'plans';
      planKey = key;
      scrollTo({ top: 0, behavior: 'instant' });
    };
    document.documentElement.dataset.move = 'pick';
    if (document.startViewTransition && !matchMedia('(prefers-reduced-motion: reduce)').matches) document.startViewTransition(swap);
    else swap();
    history.pushState(null, '', at(key ? `plans/${encodeURIComponent(key)}` : 'plans'));
  }

  function go(p: Place, from?: 'next' | 'prev' | 'pick') {
    if (from === 'pick') document.documentElement.dataset.move = 'pick';
    if (view !== 'read') {
      view = 'read';
      place = p;
      history.pushState(null, '', href(p, books));
      return;
    }
    if (p.book === place.book && p.chapter === place.chapter && !p.verse) return;
    if (p.book !== place.book || p.chapter !== place.chapter) history.pushState(null, '', href(p, books));
    place = p;
  }
</script>

<svelte:window
  onpopstate={() => {
    view = viewAt(location.pathname);
    planKey = planAt(location.pathname);
    pathRoute = pathAt(location.pathname);
    subKey = subAt(location.pathname);
    const p = parse(location.pathname, books);
    if (p) {
      document.documentElement.dataset.move = 'pick';
      place = p;
    }
  }}
/>

{#if touring}
  <Tour done={() => { touring = false; try { localStorage.setItem('b4l.toured', '1'); localStorage.removeItem('b4l.tour'); } catch {} }} />
{/if}
<Jump {books} go={(p) => go(p, 'pick')} />
<Aurora base={t.base} glow={t.glow} />

<a class="skip" href="#main">{tr('Skip to the page')}</a>
<header class="bar">
  <span class="mark" class:saving={status.state === 'saving'} title={status.state === 'failed' ? tr('Not saved') : tr('Saved on this device')}>
    <img src={at('brand/mark.webp')} alt="" width="28" height="28" />
  </span>
  <button class="place" onclick={() => (pickBook = true)} disabled={!books.length} aria-haspopup="dialog">
    {#if book}
      {book.name}{book.chapters > 1 ? ` ${place.chapter}` : ''}
    {:else}
      Branded 4 Life
    {/if}
    <svg class="caret" viewBox="0 0 12 12" width="10" height="10" aria-hidden="true"><path d="M2.5 4.5 6 8l3.5-3.5" /></svg>
  </button>
  <button class="tool" class:on={view === 'search'} onclick={() => show('search')} aria-label={tr('Search')} aria-current={view === 'search' ? 'page' : undefined}>
    <svg viewBox="0 0 24 24" width="21" height="21" aria-hidden="true"><circle cx="10.5" cy="10.5" r="6.5" /><path d="m15.5 15.5 5 5" /></svg>
  </button>
  <button class="tool type" onclick={() => (display = true)} aria-label={tr('Reading display')} aria-haspopup="dialog">Aa</button>
</header>

<main id="main" tabindex="-1">
  {#if failed}
    <div class="failed" role="alert">
      <p>{navigator.onLine ? tr('The books did not load just now.') : tr('You are offline, and the books are not saved on this device yet.')}</p>
      <p>{navigator.onLine ? tr('This is usually a slow connection. Your notes and marks are safe on this device.') : tr('Connect once and the whole Bible is kept for next time, so it works without a connection.')}</p>
      <button class="retry" onclick={() => location.reload()}>{tr('Try again')}</button>
    </div>
  {:else if books.length}
    {#if view === 'mine' || view === 'settings'}
      <Mine part={view === 'settings' ? 'settings' : 'yours'} {books} go={(p) => go(p, 'pick')} {incoming} {syncCode} openMemory={() => show('memory')} openPaths={() => openPath(null)} openPlans={() => openPlan(null)} openView={(v) => (v === 'studies' ? openSub('studies', null) : show(v))} />
    {:else if view === 'explore' || view === 'study'}
      <Explore {country} {held} opened={view === 'study' ? 'study' : subKey} onopen={(k) => openSub('explore', k)} open={(v, k) => (v === 'paths' ? openPath(null) : v === 'plans' ? openPlan(null) : k ? openSub(v as View, k) : show(v as View))} />
    {:else if view === 'today'}
      <Today
        {books}
        last={settings.place}
        go={(p) => go(p, 'pick')}
        resume={() => show('read')}
        openPlans={(key) => openPlan(key ?? null)}
        openGuide={() => show('guide')}
        openPrayer={() => show('prayer')}
        openFeasts={() => show('feasts')}
        openLight={() => show('light')}
        openPath={(id, step) => openPath(id, step ?? null)}
        openMemory={() => show('memory')}
        openYours={() => show('mine')}
        {held}
      />
    {:else if view === 'prayer'}
      {#await import('./lib/Prayer.svelte') then { default: Prayer }}<Prayer {books} go={(p) => go(p, 'pick')} openFeasts={() => show('feasts')} openBook={() => show('prayerbook')} />{/await}
    {:else if view === 'timeline'}
      {#await import('./lib/visual/Timeline.svelte') then { default: Timeline }}<Timeline {books} go={(p) => go(p, 'pick')} />{/await}
    {:else if view === 'maps'}
      {#await import('./lib/visual/Maps.svelte') then { default: Maps }}<Maps {books} go={(p) => go(p, 'pick')} opened={subKey} onopen={(k) => openSub('maps', k)} />{/await}
    {:else if view === 'charts'}
      {#await import('./lib/visual/Charts.svelte') then { default: Charts }}<Charts {books} go={(p) => go(p, 'pick')} opened={subKey} onopen={(k) => openSub('charts', k)} />{/await}
    {:else if view === 'connections'}
      {#await import('./lib/visual/Connections.svelte') then { default: Connections }}<Connections {books} go={(p) => go(p, 'pick')} />{/await}
    {:else if view === 'glance'}
      {#await import('./lib/visual/Glance.svelte') then { default: Glance }}<Glance {books} go={(p) => go(p, 'pick')} />{/await}
    {:else if view === 'memory'}
      {#await import('./lib/Memory.svelte') then { default: Memory }}<Memory {books} go={(p) => go(p, 'pick')} />{/await}
    {:else if view === 'paths'}
      {#await import('./lib/Paths.svelte') then { default: Paths }}<Paths {books} go={(p) => go(p, 'pick')} opened={pathRoute.id} step={pathRoute.step} onopen={openPath} />{/await}
    {:else if view === 'feasts'}
      {#await import('./lib/Feasts.svelte') then { default: Feasts }}<Feasts {books} go={(p) => go(p, 'pick')} />{/await}
    {:else if view === 'about' || view === 'privacy'}
      {#await import('./lib/About.svelte') then { default: About }}<About page={view} open={(p) => show(p)} />{/await}
    {:else if view === 'light' && !held.includes('kjv')}
      {#await import('./lib/DailyLight.svelte') then { default: DailyLight }}<DailyLight go={(p) => go(p, 'pick')} />{/await}
    {:else if view === 'kinds'}
      {#await import('./lib/study/Kinds.svelte') then { default: Kinds }}<Kinds {books} go={(p) => go(p, 'pick')} opened={subKey} onopen={(k) => openSub('kinds', k)} />{/await}
    {:else if view === 'compare' || view === 'retold'}
      {#await import('./lib/study/Compare.svelte') then { default: Compare }}<Compare {books} go={(p) => go(p, 'pick')} mode={view} opened={subKey} onopen={(k) => openSub(view, k)} />{/await}
    {:else if view === 'variants'}
      {#await import('./lib/study/Variants.svelte') then { default: Variants }}<Variants {books} go={(p) => go(p, 'pick')} />{/await}
    {:else if view === 'quotes'}
      {#await import('./lib/study/Quotes.svelte') then { default: Quotes }}<Quotes {books} go={(p) => go(p, 'pick')} />{/await}
    {:else if view === 'guides'}
      {#await import('./lib/study/Guides.svelte') then { default: Guides }}<Guides {books} go={(p) => go(p, 'pick')} opened={subKey} onopen={(k) => openSub('guides', k)} />{/await}
    {:else if view === 'topics'}
      {#await import('./lib/study/Topics.svelte') then { default: Topics }}<Topics {books} go={(p) => go(p, 'pick')} opened={subKey} onopen={(k) => openSub('topics', k)} openStudy={(k) => openSub('studies', k)} />{/await}
    {:else if view === 'dictionary'}
      {#await import('./lib/study/Dictionary.svelte') then { default: Dictionary }}<Dictionary />{/await}
    {:else if view === 'articles'}
      {#await import('./lib/study/Articles.svelte') then { default: Articles }}<Articles go={(p) => go(p, 'pick')} opened={subKey} onopen={(k) => openSub('articles', k)} />{/await}
    {:else if view === 'library'}
      {#await import('./lib/library/Library.svelte') then { default: Library }}<Library {books} go={(p) => go(p, 'pick')} open={(v, k) => (k ? openSub(v as View, k) : show(v as View))} />{/await}
    {:else if view === 'shelf'}
      {#await import('./lib/library/Bookshelf.svelte') then { default: Bookshelf }}<Bookshelf {books} go={(p) => go(p, 'pick')} />{/await}
    {:else if view === 'stories'}
      {#await import('./lib/library/Stories.svelte') then { default: Stories }}<Stories {books} go={(p) => go(p, 'pick')} opened={subKey} onopen={(k) => openSub('stories', k)} />{/await}
    {:else if view === 'connect'}
      {#await import('./lib/study/Connect.svelte') then { default: Connect }}<Connect {books} start={settings.place} go={(p) => go(p, 'pick')} />{/await}
    {:else if view === 'learn'}
      {#await import('./lib/study/Learn.svelte') then { default: Learn }}<Learn {books} go={(p) => go(p, 'pick')} opened={subKey} onopen={(k) => openSub('learn', k)} />{/await}
    {:else if view === 'journal'}
      {#await import('./lib/PrayerJournal.svelte') then { default: PrayerJournal }}<PrayerJournal {books} go={(p) => go(p, 'pick')} />{/await}
    {:else if view === 'radio'}
      {#await import('./lib/study/Radio.svelte') then { default: Radio }}<Radio />{/await}
    {:else if view === 'notebook'}
      {#await import('./lib/Notebook.svelte') then { default: Notebook }}<Notebook {books} go={(p) => go(p, 'pick')} />{/await}
    {:else if view === 'recap'}
      {#await import('./lib/Recap.svelte') then { default: Recap }}<Recap {books} />{/await}
    {:else if view === 'sermons'}
      {#await import('./lib/Sermons.svelte') then { default: Sermons }}<Sermons {books} go={(p) => go(p, 'pick')} opened={subKey} onopen={(k) => openSub('sermons', k)} />{/await}
    {:else if view === 'shared'}
      {#await import('./lib/Shared.svelte') then { default: Shared }}<Shared id={subKey ?? ''} {books} openStudy={(k) => openSub('studies', k)} />{/await}
    {:else if view === 'studies'}
      {#await import('./lib/Studies.svelte') then { default: Studies }}<Studies {books} go={(p) => go(p, 'pick')} opened={subKey} onopen={(k) => openSub('studies', k)} />{/await}
    {:else if view === 'group'}
      {#await import('./lib/GroupJoin.svelte') then { default: GroupJoin }}<GroupJoin id={subKey ?? ''} openPlan={(k) => openPlan(k)} />{/await}
    {:else if view === 'prayerbook'}
      {#await import('./lib/PrayerBook.svelte') then { default: PrayerBook }}<PrayerBook opened={subKey} onopen={(k) => openSub('prayerbook', k)} openPrayer={() => show('prayer')} />{/await}
    {:else if view === 'aramaic'}
      {#await import('./lib/study/Aramaic.svelte') then { default: Aramaic }}<Aramaic {books} go={(p) => go(p, 'pick')} opened={subKey} onopen={(k) => openSub('aramaic', k)} />{/await}
    {:else if view === 'guide'}
      <Guide {books} go={(p) => go(p, 'pick')} {country} />
    {:else if view === 'plans'}
      <Plans {books} go={(p) => go(p, 'pick')} opened={planKey} onopen={openPlan} />
    {:else if view === 'search'}
      <Search {books} go={(p) => go(p, 'pick')} {country} />
    {:else}
      <Reader {books} {place} {go} {held} />
    {/if}
  {/if}
</main>

{#if pwa.updateReady}
  <div class="update" role="status">
    <span>{tr('A new version is ready.')}</span>
    <button onclick={applyUpdate}>{tr('Update now')}</button>
  </div>
{/if}

<div class="dock-fade" aria-hidden="true"></div>
<nav class="dock" aria-label={tr('Sections')}>
  <button class:on={view === 'today'} aria-current={view === 'today' ? 'page' : undefined} onclick={() => show('today')}>
    <span class="icos" aria-hidden="true"><img class="ico" src={at('brand/nav/today.png')} alt="" width="28" height="28" /><img class="ico lit" src={at('brand/nav/today-on.png')} alt="" width="28" height="28" /></span>{tr('Today')}
  </button>
  <button class:on={view === 'read'} aria-current={view === 'read' ? 'page' : undefined} onclick={() => show('read')}>
    <span class="icos" aria-hidden="true"><img class="ico" src={at('brand/nav/read.png')} alt="" width="28" height="28" /><img class="ico lit" src={at('brand/nav/read-on.png')} alt="" width="28" height="28" /></span>{tr('Read')}
  </button>
  <button class:on={['explore', 'study', 'library', 'shelf', 'stories', 'kinds', 'compare', 'retold', 'variants', 'quotes', 'guides', 'topics', 'dictionary', 'articles', 'connect', 'learn', 'aramaic', 'prayerbook', 'radio', 'paths', 'memory', 'connections', 'feasts', 'charts', 'prayer', 'maps', 'timeline', 'guide', 'glance', 'light', 'plans', 'search'].includes(view)} aria-current={view === 'explore' ? 'page' : undefined} onclick={() => show('explore')}>
    <span class="icos" aria-hidden="true"><img class="ico" src={at('brand/nav/study.png')} alt="" width="28" height="28" /><img class="ico lit" src={at('brand/nav/study-on.png')} alt="" width="28" height="28" /></span>{tr('Explore')}
  </button>
  <button class:on={['mine', 'settings', 'studies', 'sermons', 'journal', 'recap', 'notebook', 'about', 'privacy'].includes(view)} aria-current={view === 'mine' ? 'page' : undefined} onclick={() => show('mine')}>
    <span class="icos" aria-hidden="true"><img class="ico" src={at('brand/nav/yours.png')} alt="" width="28" height="28" /><img class="ico lit" src={at('brand/nav/yours-on.png')} alt="" width="28" height="28" /></span>{tr('Yours')}
  </button>
  {#key status.saves}
    <span class="saved" class:show={status.state === 'saved'} class:failed={status.state === 'failed'} role="status">
      {status.state === 'failed' ? tr('Not saved') : tr('Saved on this device')}
    </span>
  {/key}
</nav>

{#if books.length}
  <BookSheet bind:open={pickBook} {books} current={place} go={(p) => go(p, 'pick')} />
{/if}
<DisplaySheet bind:open={display} {held} />
<ListenBar {books} />

<style>
  .skip {
    position: fixed;
    top: 8px;
    left: 8px;
    z-index: 100;
    padding: 10px 16px;
    border-radius: 999px;
    background: var(--accent);
    color: var(--base);
    font-weight: 600;
    text-decoration: none;
    transform: translateY(-200%);
  }
  .skip:focus { transform: none; }
  main:focus { outline: none; }
  .update {
    position: fixed;
    left: 50%;
    bottom: calc(96px + env(safe-area-inset-bottom));
    z-index: 40;
    display: flex;
    gap: var(--space-3);
    align-items: center;
    padding: 8px 8px 8px 18px;
    border: 1px solid var(--line);
    border-radius: 999px;
    background: color-mix(in srgb, var(--base) 92%, transparent);
    backdrop-filter: blur(14px);
    box-shadow: 0 12px 40px rgb(0 0 0 / 0.35);
    transform: translateX(-50%);
    white-space: nowrap;
    animation: rise-in 0.4s cubic-bezier(0.2, 0.8, 0.2, 1);
  }
  .update button {
    min-height: 40px;
    padding: 0 16px;
    border: none;
    border-radius: 999px;
    background: var(--accent);
    color: var(--base);
    font: inherit;
    font-weight: 700;
    cursor: pointer;
  }
  @keyframes rise-in {
    from {
      opacity: 0;
      transform: translate(-50%, 16px);
    }
  }
  .bar {
    position: sticky;
    top: 0;
    z-index: 10;
    display: grid;
    grid-template-columns: 44px 1fr 44px 44px;
    align-items: center;
    gap: var(--space-1);
    padding: max(var(--space-2), env(safe-area-inset-top)) var(--space-3) var(--space-2);
    background: color-mix(in srgb, var(--base) 84%, transparent);
    backdrop-filter: blur(20px) saturate(1.2);
    -webkit-backdrop-filter: blur(20px) saturate(1.2);
    border-bottom: 1px solid color-mix(in srgb, var(--line) 55%, transparent);
    view-transition-name: bar;
  }
  .mark {
    display: grid;
    place-items: center;
    width: 44px;
    height: 44px;
  }
  .mark.saving img {
    animation: pulse 0.8s ease-in-out infinite;
  }
  @keyframes pulse {
    50% {
      transform: scale(0.9);
      opacity: 0.7;
    }
  }
  .mark img {
    filter: drop-shadow(0 0 8px color-mix(in srgb, var(--glow) 35%, transparent));
  }
  .place {
    justify-self: center;
    display: inline-flex;
    align-items: center;
    gap: 0.45em;
    min-height: 44px;
    padding: 0 var(--space-4);
    border-radius: 999px;
    border: none;
    background: none;
    color: var(--text);
    font-family: var(--heading-font), serif;
    font-size: 1.08rem;
    font-weight: 500;
    letter-spacing: 0.01em;
    cursor: pointer;
    transition: background-color var(--dur-quick);
  }
  .place:hover {
    background: color-mix(in srgb, var(--text) 6%, transparent);
  }
  .caret {
    fill: none;
    stroke: var(--accent);
    stroke-width: 1.6;
    stroke-linecap: round;
    stroke-linejoin: round;
  }
  .tool {
    display: grid;
    place-items: center;
    width: 44px;
    height: 44px;
    border-radius: 50%;
    border: none;
    background: none;
    color: var(--text);
    cursor: pointer;
    transition: background-color var(--dur-quick), color var(--dur-quick);
  }
  .tool:hover { background: color-mix(in srgb, var(--text) 6%, transparent); }
  .tool svg {
    fill: none;
    stroke: currentColor;
    stroke-width: 1.6;
    stroke-linecap: round;
  }
  .tool.on { color: var(--accent); background: color-mix(in srgb, var(--accent) 14%, transparent); }
  .type {
    font-family: var(--reading-font);
    font-size: 1.05rem;
    letter-spacing: 0.02em;
  }
  /* The page fades out under the dock, so its words never sit behind the labels. */
  .dock-fade {
    position: fixed;
    left: 0;
    right: 0;
    bottom: 0;
    height: calc(110px + env(safe-area-inset-bottom));
    z-index: 14;
    pointer-events: none;
    background: linear-gradient(to bottom, transparent, color-mix(in srgb, var(--base) 92%, transparent) 62%);
  }
  .dock {
    position: fixed;
    bottom: max(var(--space-3), env(safe-area-inset-bottom));
    left: 50%;
    transform: translateX(-50%);
    z-index: 15;
    display: flex;
    gap: 2px;
    padding: 5px;
    border-radius: 999px;
    background: color-mix(in srgb, var(--raised) 94%, transparent);
    backdrop-filter: blur(20px) saturate(1.2);
    -webkit-backdrop-filter: blur(20px) saturate(1.2);
    border: 1px solid color-mix(in srgb, var(--line) 80%, transparent);
    box-shadow: 0 18px 40px -20px rgb(0 0 0 / 0.55), inset 0 1px 0 color-mix(in srgb, var(--text) 5%, transparent);
    view-transition-name: dock;
  }
  .dock button {
    min-height: 54px;
    min-width: 76px;
    display: inline-flex;
    flex-direction: column;
    align-items: center;
    justify-content: center;
    gap: 2px;
    padding: 0 var(--space-2);
    border-radius: 999px;
    border: none;
    background: none;
    color: var(--muted);
    font: inherit;
    font-size: 0.72rem;
    letter-spacing: 0.03em;
    line-height: 1.1;
    cursor: pointer;
    transition: background-color var(--dur-quick), color var(--dur-quick);
  }
  /* Gold icons; the one for the open section glows like the fire in the icon. */
  .dock button .icos {
    position: relative;
    width: 28px;
    height: 28px;
  }
  .dock button .ico {
    position: absolute;
    inset: 0;
    width: 28px;
    height: 28px;
    opacity: 0.82;
    transition: opacity 220ms, transform 220ms cubic-bezier(0.22, 1, 0.36, 1);
  }
  .dock button .ico.lit {
    opacity: 0;
    transform: scale(0.9);
  }
  .dock button.on .ico.lit {
    opacity: 1;
    transform: scale(1.08);
  }
  .dock button.on .ico:not(.lit) {
    opacity: 0;
  }
  .dock button.on {
    background: color-mix(in srgb, var(--accent) 11%, transparent);
    color: var(--accent);
  }
  .saved {
    position: absolute;
    bottom: calc(100% + 8px);
    left: 50%;
    transform: translate(-50%, 6px);
    white-space: nowrap;
    font-size: 0.8rem;
    color: var(--muted);
    opacity: 0;
    pointer-events: none;
    transition: opacity 400ms, transform 400ms var(--ease-out);
  }
  .saved.show {
    animation: saved 2.4s var(--ease-out);
  }
  .saved.failed {
    opacity: 1;
    transform: translate(-50%, 0);
    color: #ff8a80;
  }
  @keyframes saved {
    10%,
    70% {
      opacity: 1;
      transform: translate(-50%, 0);
    }
  }
  .retry { min-height: 48px; padding: 0 var(--space-5); border-radius: 999px; border: none; background: var(--accent); color: var(--base); font: inherit; font-weight: 600; cursor: pointer; }
  .failed {
    text-align: center;
    color: var(--muted);
    padding: var(--space-7) var(--space-5);
  }
</style>
