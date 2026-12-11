<script lang="ts">
  // The Book of Common Prayer to browse (lib/prayer/prayer_book_screen.dart):
  // its services, the Psalter, canticles and collects.
  import { load } from './data';
  import { settings } from './settings.svelte';
  import { lectionary, parsePsalm, psalmLabel, psalm, OFFICES, PRAYER_BOOK_CREDIT, type Service, type ServiceItem, type PsalmVerse } from './prayer';

  let { opened = null, onopen, openPrayer }: { opened?: string | null; onopen: (k: string | null) => void; openPrayer: () => void } = $props();

  const GROUPS: [string, string][] = [
    ['Prayers and thanksgivings', 'prayers'],
    ['The Holy Eucharist', 'eucharist'],
    ['Holy Baptism', 'baptism'],
    ['Pastoral offices', 'pastoral'],
    ['Special days', 'special'],
    ['The catechism', 'catechism'],
    ['Ordinations and other services of the bishop', 'episcopal'],
  ];
  const BLURBS: Record<string, string> = {
    prayers: 'For the world, the church, the nation, the home and the heart',
    thanksgivings: 'For use after the collects, or on their own',
    catechism: 'Questions and answers on the faith, from creation to eternal life',
    'eucharist-one': 'In traditional language',
    'eucharist-two': 'In contemporary language',
    'eucharist-prayers': 'Six forms of prayer for the church and the world',
    confirmation: 'With forms for reception and for renewing baptismal vows',
    marriage: 'The wedding service',
    'marriage-order': 'When a wedding is held in another way',
    'marriage-civil': 'For a couple married by a civil authority',
    birth: 'For the birth or adoption of a child',
    reconciliation: 'Confession to a priest, in two forms',
    sick: 'Visits, prayers and anointing',
    death: 'Prayers for a person near death',
    'burial-one': 'In traditional language',
    'burial-two': 'In contemporary language',
    'burial-order': 'When the full service cannot be used',
    baptism: 'With the Baptismal Covenant',
    'ash-wednesday': 'The beginning of Lent',
    'palm-sunday': 'The procession and the Passion',
    'maundy-thursday': 'The washing of feet and the stripping of the altar',
    'good-friday': 'The Passion, the solemn collects and the veneration of the cross',
    'holy-saturday': 'A service of waiting at the tomb',
    'easter-vigil': 'Light, readings, baptism and the first Eucharist of Easter',
  };
  const COLLECT_GROUPS: [string, string][] = [
    ['church-year', 'Church year'],
    ['holy-days', 'Holy days'],
    ['common-of-saints', 'Common of saints'],
    ['various-occasions', 'Various occasions'],
  ];

  type Index = Record<string, [string, string][]>;
  type Canticle = [number, string, string, string, string, string[]];
  type Collects = Record<string, Record<string, Record<string, [string, string]>>>;

  let index: Index | null = $state(null);
  const ix = () => index as Index | null;
  let failed = $state(false);
  load<Index>('prayer/services.json').then((i) => (index = i), () => (failed = true));

  const key = $derived(opened ?? '');
  const num = $derived(Number(/-(\d+)$/.exec(key)?.[1] ?? 0));

  // A service.
  let svc: Service | null = $state(null);
  $effect(() => {
    const k = key;
    svc = null;
    if (k.startsWith('s-')) load<Service>(`prayer/${k.slice(2)}.json`).then((s) => (svc = s), () => (failed = true));
  });

  // Psalms: one, or a day of the month.
  let days: Record<string, [string[], string[]]> | null = $state(null);
  let psalms: { label: string; verses: PsalmVerse[] }[] = $state([]);
  $effect(() => {
    const k = key;
    const n = num;
    psalms = [];
    if (k === 'days' || k.startsWith('day-')) lectionary().then((l) => (days = l.psalmday), () => (failed = true));
    if (k.startsWith('psalm-')) psalmsOf([String(n)]);
    else if (k.startsWith('day-'))
      lectionary().then((l) => {
        const [am, pm] = l.psalmday[String(n)] ?? [[], []];
        psalmsOf([...am, ...pm]);
      });
  });
  async function psalmsOf(refs: string[]) {
    psalms = await Promise.all(
      refs.map(async (t) => {
        const ref = parsePsalm(t);
        return ref ? { label: psalmLabel(ref), verses: await psalm(ref) } : { label: t, verses: [] };
      }),
    );
  }
  const range = (refs: string[]) => (refs.length === 1 ? refs[0] : `${refs[0]}–${refs[refs.length - 1]}`);

  let canticles: Canticle[] | null = $state(null);
  const cs = () => canticles as Canticle[] | null;
  $effect(() => {
    if (key.startsWith('canticle') && !canticles) load<Canticle[]>('prayer/canticles.json').then((c) => (canticles = c), () => (failed = true));
  });
  const canticle = $derived(cs()?.find((c) => c[0] === num) ?? null);

  let collects: Collects | null = $state(null);
  const co = () => collects as Collects | null;
  $effect(() => {
    if (key === 'collects' && !collects) load<Collects>('prayer/collects.json').then((c) => (collects = c), () => (failed = true));
  });
</script>

{#snippet item(i: ServiceItem)}
  {#if i.kind === 'rubric'}
    <p class="rubric">{i.text}</p>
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
    {#each p.verses as v}
      <div class="pv" class:optional={v.optional}>
        <span class="n">{v.number}</span>
        <span>{#each v.text.split(' * ') as half, h}<span class="half" class:second={h > 0}>{half}</span>{/each}</span>
      </div>
    {/each}
  {/each}
{/snippet}

<div class="pg">
  {#if failed}
    <button class="back" onclick={() => { failed = false; onopen(null); }}>‹ Prayer book</button>
    <p class="quiet">This could not be loaded. Check the connection and try again.</p>
  {:else if key.startsWith('s-')}
    <button class="back" onclick={() => onopen(null)}>‹ Prayer book</button>
    {#if svc}
      <h1>{svc.name}</h1>
      <article class="service">
        {#each svc.sections as section}
          {#each section.items as i}{@render item(i)}{/each}
        {/each}
      </article>
      <p class="credit">{PRAYER_BOOK_CREDIT}</p>
    {:else}
      <p class="quiet">Opening…</p>
    {/if}
  {:else if key === 'psalms'}
    <button class="back" onclick={() => onopen(null)}>‹ Prayer book</button>
    <h1>The Psalms</h1>
    <div class="nums">
      {#each Array.from({ length: 150 }, (_, i) => i + 1) as n}
        <button onclick={() => onopen(`psalm-${n}`)}>{n}</button>
      {/each}
    </div>
  {:else if key.startsWith('psalm-')}
    <button class="back" onclick={() => onopen('psalms')}>‹ The Psalms</button>
    <h1>Psalm {num}</h1>
    <article class="service">{@render psalmsBlock()}</article>
    <div class="chips">
      {#if num > 1}<button onclick={() => onopen(`psalm-${num - 1}`)}>‹ Psalm {num - 1}</button>{/if}
      {#if num < 150}<button onclick={() => onopen(`psalm-${num + 1}`)}>Psalm {num + 1} ›</button>{/if}
    </div>
    <p class="credit">{PRAYER_BOOK_CREDIT}</p>
  {:else if key === 'days'}
    <button class="back" onclick={() => onopen(null)}>‹ Prayer book</button>
    <h1>Psalms for each day</h1>
    {#each Array.from({ length: 30 }, (_, i) => i + 1) as d}
      {@const pair = days?.[String(d)]}
      <button class="row" style="--i: {d}" onclick={() => onopen(`day-${d}`)}>
        <strong>Day {d}</strong>
        {#if pair}<span>Morning {range(pair[0])}. Evening {range(pair[1])}.</span>{/if}
      </button>
    {/each}
  {:else if key.startsWith('day-')}
    <button class="back" onclick={() => onopen('days')}>‹ Psalms for each day</button>
    <h1>Day {num}</h1>
    <article class="service">{@render psalmsBlock()}</article>
    <div class="chips">
      {#if num > 1}<button onclick={() => onopen(`day-${num - 1}`)}>‹ Day {num - 1}</button>{/if}
      {#if num < 30}<button onclick={() => onopen(`day-${num + 1}`)}>Day {num + 1} ›</button>{/if}
    </div>
  {:else if key === 'canticles'}
    <button class="back" onclick={() => onopen(null)}>‹ Prayer book</button>
    <h1>Canticles</h1>
    {#each cs() ?? [] as [n, title, latin, source], i}
      <button class="row" style="--i: {i}" onclick={() => onopen(`canticle-${n}`)}><strong>{n}. {title}</strong><span>{latin || source}</span></button>
    {/each}
  {:else if key.startsWith('canticle-')}
    <button class="back" onclick={() => onopen('canticles')}>‹ Canticles</button>
    {#if canticle}
      {@const [, title, latin, source, note, lines] = canticle}
      <h1>{title}</h1>
      {#if latin}<p class="latin">{latin}</p>{/if}
      {#if source}<p class="quiet small">{source}</p>{/if}
      {#if note}<p class="quiet small">{note}</p>{/if}
      <article class="service">
        {#each lines as line}
          {#if line.startsWith('# ')}<h3>{line.slice(2)}</h3>{:else}<p class="said">{line}</p>{/if}
        {/each}
      </article>
      <p class="credit">{PRAYER_BOOK_CREDIT}</p>
    {:else}
      <p class="quiet">Opening…</p>
    {/if}
  {:else if key === 'collects'}
    <button class="back" onclick={() => onopen(null)}>‹ Prayer book</button>
    <h1>Collects</h1>
    <div class="chips" role="radiogroup" aria-label="Wording">
      <button role="radio" aria-checked={!settings.prayerTraditional} aria-pressed={!settings.prayerTraditional} onclick={() => (settings.prayerTraditional = false)}>Modern</button>
      <button role="radio" aria-checked={settings.prayerTraditional} aria-pressed={settings.prayerTraditional} onclick={() => (settings.prayerTraditional = true)}>Traditional</button>
    </div>
    {@const rite = co()?.[settings.prayerTraditional ? 'traditional' : 'contemporary']}
    {#each COLLECT_GROUPS as [group, name]}
      <details>
        <summary>{name}</summary>
        <div class="service">
          {#each Object.entries(rite?.[group] ?? {}) as [title, [text, notes]]}
            <div class="collect">
              <strong>{title}</strong>
              <p>{text}</p>
              {#if notes}<small>{notes}</small>{/if}
            </div>
          {/each}
        </div>
      </details>
    {/each}
    <p class="credit">{PRAYER_BOOK_CREDIT}</p>
  {:else}
    <h1>Prayer book</h1>
    <h2>The Daily Office</h2>
    {#each OFFICES as o, i}
      <button class="row" style="--i: {i}" onclick={openPrayer}>
        <strong>{o.title}</strong>
        <span>{o.key === 'compline' ? 'Prayers at the close of the day' : o.key === 'noonday' ? 'A short prayer for the middle of the day' : "Set for today's psalms and readings"}</span>
      </button>
    {/each}
    {#each ix()?.devotion ?? [] as [id, name]}
      <button class="row" onclick={() => onopen(`s-${id}`)}><strong>Devotion: {name}</strong><span>A short prayer for one person or a family</span></button>
    {/each}
    <h2>The Psalter</h2>
    <button class="row" onclick={() => onopen('psalms')}><strong>The Psalms</strong><span>All one hundred fifty</span></button>
    <button class="row" onclick={() => onopen('days')}><strong>Psalms for each day of the month</strong><span>The whole Psalter in thirty days</span></button>
    <h2>Songs and prayers</h2>
    <button class="row" onclick={() => onopen('canticles')}><strong>Canticles</strong><span>The songs of the Bible and of the church, 1–21</span></button>
    <button class="row" onclick={() => onopen('collects')}><strong>Collects</strong><span>For the church year, holy days and special needs</span></button>
    <button class="row" onclick={() => onopen('s-litany')}><strong>The Great Litany</strong><span>A long prayer of petition, said in procession or kneeling</span></button>
    {#each GROUPS as [heading, kind]}
      {#if ix()?.[kind]?.length}
        <h2>{heading}</h2>
        {#each ix()?.[kind] ?? [] as [id, name], i}
          <button class="row" style="--i: {i}" onclick={() => onopen(`s-${id}`)}><strong>{name}</strong>{#if BLURBS[id]}<span>{BLURBS[id]}</span>{/if}</button>
        {/each}
      {/if}
    {/each}
    <p class="credit">{PRAYER_BOOK_CREDIT}</p>
  {/if}
</div>

<style>
  h3 { font-size: 1.05rem; margin: var(--space-4) 0 var(--space-1); }
  h3 small { display: block; font-weight: 400; color: var(--muted); font-size: 0.85rem; }
  .small { font-size: 0.88rem; margin: 0 0 var(--space-1); }
  .latin { font-style: italic; margin: 0 0 var(--space-1); }
  .nums { display: grid; grid-template-columns: repeat(auto-fill, minmax(56px, 1fr)); gap: var(--space-2); }
  .nums button { min-height: 44px; border-radius: 10px; border: 1px solid var(--line); background: none; color: var(--text); font: inherit; cursor: pointer; }
  .service { font-family: Spectral, serif; font-size: 1.07rem; line-height: 1.55; }
  .rubric { font-style: italic; color: var(--muted); font-size: 0.92rem; margin: var(--space-2) 0; }
  .season { color: var(--accent); font-family: var(--ui-font, system-ui), sans-serif; font-weight: 600; font-size: 0.9rem; margin: var(--space-4) 0 2px; }
  .option { font-style: italic; color: var(--accent); font-size: 0.95rem; }
  .question { font-weight: 700; }
  .said { margin: 0 0 var(--space-2); }
  .said small { font-style: italic; color: var(--muted); font-size: 0.85rem; }
  .said.people { padding-left: 14px; font-weight: 700; }
  .said.all { font-weight: 700; }
  .collect { margin: var(--space-2) 0 var(--space-3); padding: var(--space-2) var(--space-3); border-left: 2px solid var(--accent); }
  .collect p { margin: var(--space-1) 0; }
  .collect small { color: var(--muted); }
  .pv { display: grid; grid-template-columns: 30px 1fr; margin-bottom: 7px; }
  .pv.optional { color: var(--muted); }
  .pv .n { font-size: 0.75rem; font-weight: 600; color: var(--accent); text-align: right; padding: 4px 8px 0 0; font-family: var(--ui-font, system-ui), sans-serif; }
  .half { display: block; }
  .half.second { padding-left: 18px; }
  details { border-bottom: 1px solid color-mix(in srgb, var(--line) 60%, transparent); }
  summary { cursor: pointer; min-height: 48px; display: flex; align-items: center; font-family: var(--reading-font); font-size: 1.12rem; font-weight: 600; }
</style>
