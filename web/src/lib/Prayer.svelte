<script lang="ts">
  import { t as tr, lang, locale } from './i18n/index.svelte';
  // Daily prayer, as lib/prayer/daily_prayer_screen.dart and service_view.dart:
  // the day in the church year, its four offices, and each office set out with
  // the day's psalms, readings and collect.
  import { chapter as loadChapter, type Book } from './data';
  import { settings, type Place } from './settings.svelte';
  import {
    lectionary,
    churchDay,
    appointment,
    collectOf,
    officeSummary,
    weekLabel,
    parsePsalm,
    psalmLabel,
    psalm,
    parseCitation,
    service,
    sentenceSeasons,
    OFFICES,
    SECTION_TITLES,
    PRAYER_BOOK_CREDIT,
    type ChurchDay,
    type DayAppointment,
    type Collect,
    type Service,
    type ServiceItem,
    type PsalmVerse,
    type OfficeReading,
  } from './prayer';

  let { books, go, openFeasts, openBook }: { books: Book[]; go: (p: Place) => void; openFeasts: () => void; openBook: () => void } = $props();

  const LONG_MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  const LONG_DAYS = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

  const now = new Date();
  let date = $state(new Date(now.getFullYear(), now.getMonth(), now.getDate()));
  let day: ChurchDay | null = $state(null);
  let appt: DayAppointment | null = $state(null);
  let failed = $state(false);

  type OfficeKey = (typeof OFFICES)[number]['key'];
  let open: OfficeKey | null = $state(null);
  let svc: Service | null = $state(null);
  let collect: Collect | null = $state(null);
  let psalms: { label: string; optional: boolean; verses: PsalmVerse[] }[] = $state([]);
  let readings: { reading: OfficeReading; verses: { n: number; text: string }[]; start: Place | null }[] = $state([]);
  let showOther = $state(false);

  const isToday = $derived(date.toDateString() === now.toDateString());
  const longDate = (d: Date) => (lang.code === 'en' ? `${LONG_DAYS[d.getDay()]}, ${LONG_MONTHS[d.getMonth()]} ${d.getDate()}` : d.toLocaleDateString(locale(), { weekday: 'long', month: 'long', day: 'numeric' }));

  $effect(() => {
    const d = date;
    lectionary()
      .then((lect) => {
        const cd = churchDay(lect, d.getFullYear(), d.getMonth() + 1, d.getDate());
        day = cd;
        appt = appointment(lect, cd);
      })
      .catch(() => (failed = true));
  });

  // The office opened, set for the day and the wording chosen.
  $effect(() => {
    const o = OFFICES.find((x) => x.key === open);
    const cd = day;
    const a = appt;
    const traditional = settings.prayerTraditional;
    if (!o || !cd || !a) return;
    svc = null;
    showOther = false;
    void (async () => {
      const lect = await lectionary();
      const [s, c] = await Promise.all([service(traditional ? o.traditional : o.modern), collectOf(lect, cd, traditional)]);
      const today = o.key === 'morning' ? a.morning : o.key === 'evening' ? a.evening : null;
      psalms = await Promise.all(
        (today?.psalms ?? []).map(async (t) => {
          const ref = parsePsalm(t);
          return ref ? { label: psalmLabel(ref), optional: ref.optional, verses: await psalm(ref) } : { label: t, optional: false, verses: [] };
        }),
      );
      readings = await Promise.all((today?.readings ?? []).map((r) => readingOf(r)));
      collect = c;
      svc = s;
    })().catch(() => (failed = true));
  });

  /** A reading's verses from the Bible's text. */
  async function readingOf(reading: OfficeReading) {
    const ranges = parseCitation(reading.citation, books);
    if (!ranges) return { reading, verses: [], start: null };
    const verses: { n: number; text: string }[] = [];
    for (const r of ranges) {
      const ch = await loadChapter(r.book, r.chapter).catch(() => []);
      for (const v of ch) {
        // A label such as "15-16" is two verses printed as one; 0 is a psalm title.
        const n = parseInt(v.label, 10);
        const through = Number(/-(\d+)$/.exec(v.label)?.[1] ?? n);
        if (n <= r.last && through >= r.first && v.english.trim()) verses.push({ n, text: v.english.trim() });
      }
    }
    return { reading, verses, start: { book: ranges[0].book, chapter: ranges[0].chapter, verse: ranges[0].first } };
  }

  function step(by: number) {
    date = new Date(date.getFullYear(), date.getMonth(), date.getDate() + by);
  }

  function openOffice(key: OfficeKey | null) {
    open = key;
    scrollTo({ top: 0, behavior: 'instant' });
  }

  /** The opening sentences are kept by season: this one's first, the rest folded away. */
  function split(key: string, items: ServiceItem[]) {
    const marked = key === 'opening' ? items.findIndex((i) => i.kind === 'season') : -1;
    if (marked < 0 || !day) return { lead: items, shown: [] as ServiceItem[], hidden: [] as ServiceItem[] };
    const seasons = sentenceSeasons(day).filter(Boolean);
    const shown: ServiceItem[] = [];
    const hidden: ServiceItem[] = [];
    let show = false;
    for (const item of items.slice(marked)) {
      if (item.kind === 'season') show = seasons.some((s) => item.text.toLowerCase().startsWith(s));
      (show ? shown : hidden).push(item);
    }
    return { lead: items.slice(0, marked), shown, hidden };
  }

  const office = $derived(OFFICES.find((x) => x.key === open));
</script>

{#snippet item(i: ServiceItem)}
  {#if i.kind === 'rubric'}
    <p class="rubric">{i.text}</p>
    {#if i.text === 'The Collect of the Day' && collect}
      <div class="collect">
        <strong>{collect.title}</strong>
        <p>{collect.text}</p>
        {#if collect.notes}<small>{collect.notes}</small>{/if}
      </div>
    {/if}
  {:else if i.kind === 'heading'}
    <h3>{i.text}{#if i.citation}<small>{i.citation}</small>{/if}</h3>
  {:else if i.kind === 'season'}
    <p class="season">{i.text}</p>
  {:else if i.kind === 'option'}
    <p class="option">{i.text}</p>
  {:else if i.kind === 'question'}
    <p class="question">{i.text}</p>
  {:else}
    <p class="said" class:people={i.speaker === 'people'} class:all={i.speaker === 'all'}>
      {i.text}{#if i.citation}<small>&nbsp;&nbsp; {i.citation}</small>{/if}
    </p>
  {/if}
{/snippet}

{#snippet psalmsBlock()}
  {#each psalms as p}
    <h3>{p.label}</h3>
    {#if p.optional}<p class="rubric">This psalm may be left out.</p>{/if}
    {#each p.verses as v}
      <div class="pv" class:optional={v.optional}>
        <span class="n">{v.number}</span>
        <span>{#each v.text.split(' * ') as half, h}<span class="half" class:second={h > 0}>{half}</span>{/each}</span>
      </div>
    {/each}
  {/each}
{/snippet}

{#snippet readingsBlock()}
  {#each readings as r}
    <p class="season">{r.reading.label}</p>
    <h3>{r.reading.citation}</h3>
    {#if r.verses.length}
      <p class="lesson">{#each r.verses as v}<sup>{v.n}</sup> {v.text} {/each}</p>
      <p class="said"><em>The Word of the Lord.</em></p>
      <p class="said people">Thanks be to God.</p>
    {/if}
    {#if r.start}<button class="link" onclick={() => r.start && go(r.start)}>{tr('Open in the reader')}</button>{/if}
  {/each}
{/snippet}

<div class="prayer">
  {#if failed}
    <p class="quiet">{tr('Daily prayer could not be loaded. Check the connection and try again.')}</p>
  {:else if office && day && appt}
    <button class="back" onclick={() => openOffice(null)}>‹ {tr('Daily prayer')}</button>
    <h1>{office.title}</h1>
    <p class="date">{longDate(date)}</p>
    <p class="title">{appt.title}</p>
    <div class="wording" role="radiogroup" aria-label={tr('Wording')}>
      <button role="radio" aria-checked={!settings.prayerTraditional} class:on={!settings.prayerTraditional} onclick={() => (settings.prayerTraditional = false)}>{tr('Modern')}</button>
      <button role="radio" aria-checked={settings.prayerTraditional} class:on={settings.prayerTraditional} onclick={() => (settings.prayerTraditional = true)}>{tr('Traditional')}</button>
    </div>
    {#if !svc}
      <p class="quiet">…</p>
    {:else}
      <article class="service">
        {#each svc.sections as section}
          {#if svc.sections.length > 1 && SECTION_TITLES[section.key]}<h2>{SECTION_TITLES[section.key]}</h2>{/if}
          {#if section.key === 'psalms' || section.key === 'selection-from-the-psalter'}{@render psalmsBlock()}{/if}
          {#if section.key === 'lessons' || section.key === 'bible-reading'}{@render readingsBlock()}{/if}
          {@const parts = split(section.key, section.items)}
          {#each parts.lead as i}{@render item(i)}{/each}
          {#each parts.shown as i}{@render item(i)}{/each}
          {#if parts.hidden.length}
            <details bind:open={showOther}>
              <summary>{tr('Sentences for other seasons')}</summary>
              {#each parts.hidden as i}{@render item(i)}{/each}
            </details>
          {/if}
        {/each}
      </article>
      <p class="credit">{PRAYER_BOOK_CREDIT}</p>
    {/if}
  {:else if day && appt}
    <h1>{tr('Daily prayer')}</h1>
    <div class="day">
      <button class="arrow" onclick={() => step(-1)} aria-label={tr('Day before')}>‹</button>
      <div>
        <p class="date">{longDate(date)}</p>
        <p class="title">{appt.title}</p>
        <p class="small">{weekLabel(day.week)} · {day.year === 1 ? tr('Year One') : tr('Year Two')}</p>
      </div>
      <button class="arrow" onclick={() => step(1)} aria-label={tr('Day after')}>›</button>
    </div>
    {#if !isToday}<button class="link center" onclick={() => (date = new Date(now.getFullYear(), now.getMonth(), now.getDate()))}>{tr('Back to today')}</button>{/if}
    {#if appt.note}<p class="small">{appt.note}</p>{/if}
    <div class="wording" role="radiogroup" aria-label={tr('Wording')}>
      <button role="radio" aria-checked={!settings.prayerTraditional} class:on={!settings.prayerTraditional} onclick={() => (settings.prayerTraditional = false)}>{tr('Modern wording')}</button>
      <button role="radio" aria-checked={settings.prayerTraditional} class:on={settings.prayerTraditional} onclick={() => (settings.prayerTraditional = true)}>{tr('Traditional wording')}</button>
    </div>
    <div class="rows">
      {#each OFFICES as o}
        <button class="row" onclick={() => openOffice(o.key)}>
          <strong>{o.title}</strong>
          <span>
            {o.key === 'morning'
              ? officeSummary(appt.morning)
              : o.key === 'evening'
                ? officeSummary(appt.evening)
                : o.key === 'noonday'
                  ? tr('A short prayer for the middle of the day')
                  : tr('Prayers at the close of the day')}
          </span>
        </button>
      {/each}
      <button class="row" onclick={openBook}>
        <strong>{tr('The prayer book')}</strong>
        <span>{tr('Services, the Psalter, canticles and collects')}</span>
      </button>
      <button class="row" onclick={openFeasts}>
        <strong>{tr('Feasts and seasons')}</strong>
        <span>{tr('The coming feasts of the church year and the Jewish year')}</span>
      </button>
    </div>
    <p class="credit">{PRAYER_BOOK_CREDIT}</p>
  {:else}
    <p class="quiet">…</p>
  {/if}
</div>

<style>
  .prayer {
    max-width: 720px;
    margin: 0 auto;
    padding: var(--space-4) var(--space-5) 140px;
  }
  h1 {
    font-family: var(--heading-font), serif;
    font-size: clamp(2.2rem, 9vw, 3.2rem);
    margin: var(--space-3) 0;
    line-height: 1.1;
  }
  h2 {
    font-family: var(--heading-font), serif;
    font-size: 1.35rem;
    margin: var(--space-6) 0 var(--space-2);
  }
  h3 {
    font-size: 1.05rem;
    margin: var(--space-4) 0 var(--space-1);
  }
  h3 small {
    display: block;
    font-weight: 400;
    color: var(--muted);
    font-size: 0.85rem;
  }
  .day {
    display: grid;
    grid-template-columns: 48px 1fr 48px;
    align-items: center;
    text-align: center;
  }
  .arrow {
    width: 44px;
    height: 44px;
    border-radius: 50%;
    border: 1px solid var(--line);
    background: none;
    color: var(--text);
    font-size: 1.4rem;
    cursor: pointer;
  }
  .date {
    font-family: var(--heading-font), serif;
    font-size: 1.3rem;
    margin: 0;
  }
  .title {
    color: var(--accent);
    font-weight: 600;
    margin: 2px 0;
  }
  .small,
  .quiet,
  .credit {
    color: var(--muted);
    font-size: 0.85rem;
    line-height: 1.5;
  }
  .credit {
    margin-top: var(--space-6);
  }
  .wording {
    display: flex;
    margin: var(--space-4) 0;
    border: 1px solid var(--line);
    border-radius: 999px;
    overflow: hidden;
  }
  .wording button {
    flex: 1;
    min-height: 44px;
    border: none;
    background: none;
    color: var(--text);
    font: inherit;
    cursor: pointer;
  }
  .wording button.on {
    background: var(--accent);
    color: var(--base);
    font-weight: 600;
  }
  .rows {
    display: grid;
  }
  .row {
    display: grid;
    gap: 2px;
    padding: var(--space-4) 0;
    border: none;
    border-bottom: 1px solid color-mix(in srgb, var(--line) 60%, transparent);
    background: none;
    color: var(--text);
    font: inherit;
    text-align: left;
    cursor: pointer;
  }
  .row strong {
    font-family: Spectral, serif;
    font-size: 1.15rem;
  }
  .row span {
    color: var(--muted);
  }
  .back,
  .link {
    min-height: 44px;
    padding: 0;
    border: none;
    background: none;
    color: var(--accent);
    font: inherit;
    font-weight: 600;
    cursor: pointer;
  }
  .center {
    display: block;
    margin: 0 auto;
  }
  .service {
    font-family: Spectral, serif;
    font-size: 1.07rem;
    line-height: 1.55;
  }
  .rubric {
    font-style: italic;
    color: var(--muted);
    font-size: 0.92rem;
    margin: var(--space-2) 0;
  }
  .season {
    color: var(--accent);
    font-family: var(--ui-font, system-ui), sans-serif;
    font-weight: 600;
    font-size: 0.9rem;
    margin: var(--space-4) 0 2px;
  }
  .option {
    font-style: italic;
    color: var(--accent);
    font-size: 0.95rem;
  }
  .question {
    font-weight: 700;
  }
  .said {
    margin: 0 0 var(--space-2);
  }
  .said small {
    font-style: italic;
    color: var(--muted);
    font-size: 0.85rem;
  }
  .said.people {
    padding-left: 14px;
    font-weight: 700;
  }
  .said.all {
    font-weight: 700;
  }
  .collect {
    margin: var(--space-2) 0 var(--space-3);
    padding: var(--space-2) var(--space-3);
    border-left: 2px solid var(--accent);
  }
  .collect p {
    margin: var(--space-1) 0;
  }
  .collect small {
    color: var(--muted);
  }
  .pv {
    display: grid;
    grid-template-columns: 30px 1fr;
    margin-bottom: 7px;
  }
  .pv.optional {
    color: var(--muted);
  }
  .pv .n {
    font-size: 0.75rem;
    font-weight: 600;
    color: var(--accent);
    text-align: right;
    padding: 4px 8px 0 0;
    font-family: var(--ui-font, system-ui), sans-serif;
  }
  .half {
    display: block;
  }
  .half.second {
    padding-left: 18px;
  }
  .lesson sup {
    color: var(--accent);
    font-weight: 700;
    font-size: 0.7rem;
  }
  details {
    margin: var(--space-3) 0;
  }
  summary {
    cursor: pointer;
    min-height: 44px;
    display: flex;
    align-items: center;
    color: var(--accent);
    font-family: var(--ui-font, system-ui), sans-serif;
    font-weight: 600;
  }
</style>
