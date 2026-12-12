<script lang="ts">
  import { t as tr, lang, locale } from './i18n/index.svelte';
  // A look back over a year: what was read, written and learned, from what is kept on this device.
  import type { Book } from './data';
  import { chaptersRead, allMarks, getValue, memories, type Sermon, type Prayer } from './user/store';

  let { books }: { books: Book[] } = $props();
  const MONTHS = lang.code === 'en' ? ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'] : Array.from({ length: 12 }, (_, m) => new Date(2026, m, 1).toLocaleDateString(locale(), { month: 'short' }));

  let year = $state(new Date().getFullYear());
  let read: Map<string, number> = $state(new Map());
  let marks: Awaited<ReturnType<typeof allMarks>> = $state([]);
  let sermons: Sermon[] = $state([]);
  let prayers: Prayer[] = $state([]);
  let learning = $state(0);
  let ready = $state(false);

  Promise.all([chaptersRead(), allMarks(), getValue<Sermon[]>('sermons'), getValue<Prayer[]>('prayers'), memories()]).then(([r, m, s, p, l]) => {
    read = r;
    marks = m;
    sermons = s ?? [];
    prayers = p ?? [];
    learning = l.length;
    ready = true;
  });

  const inYear = (t: number) => new Date(t).getFullYear() === year;
  const years = $derived.by(() => {
    const ys = new Set<number>([new Date().getFullYear()]);
    for (const t of read.values()) ys.add(new Date(t).getFullYear());
    for (const p of prayers) if (/^\d{4}/.test(p.answered)) ys.add(Number(p.answered.slice(0, 4)));
    return [...ys].sort((a, b) => b - a);
  });
  const chapters = $derived([...read.entries()].filter(([, t]) => inYear(t)));
  const perMonth = $derived.by(() => {
    const m = Array<number>(12).fill(0);
    for (const [, t] of chapters) m[new Date(t).getMonth()]++;
    return m;
  });
  const top = $derived(Math.max(1, ...perMonth));
  const days = $derived(new Set(chapters.map(([, t]) => new Date(t).toDateString())).size);
  const finished = $derived(
    books.filter((b) => Array.from({ length: b.chapters }, (_, i) => read.get(`${b.id}.${i + 1}`)).every((t) => t !== undefined && inYear(t))),
  );
  const bestMonth = $derived(perMonth.indexOf(Math.max(...perMonth)));
  const notes = $derived(marks.filter((m) => inYear(m.at) && m.note).length);
  const lights = $derived(marks.filter((m) => inYear(m.at) && m.highlight !== null).length);
  const answeredList = $derived(prayers.filter((p) => p.answered.startsWith(String(year))).sort((a, b) => a.answered.localeCompare(b.answered)));
  const answered = $derived(answeredList.length);
  const day = (iso: string) => {
    const d = new Date(`${iso}T12:00:00`);
    return Number.isNaN(d.getTime()) ? iso : d.toLocaleDateString(locale(), { day: 'numeric', month: 'long' });
  };
  const preached = $derived(sermons.filter((s) => s.date.startsWith(String(year))).length);
  const topBooks = $derived.by(() => {
    const n = new Map<number, number>();
    for (const [k] of chapters) n.set(Number(k.split('.')[0]), (n.get(Number(k.split('.')[0])) ?? 0) + 1);
    return [...n.entries()].sort((a, b) => b[1] - a[1]).slice(0, 3).map(([id, c]) => `${books.find((b) => b.id === id)?.name ?? ''} (${c})`);
  });
  async function share() {
    const text = `${tr('My {year} in the Bible: {n} chapters read on {days} days', { year, n: chapters.length, days })}${finished.length ? `, ${tr('{n} books finished', { n: finished.length })}` : ''}. Branded 4 Life Study Bible.`;
    if (navigator.share) await navigator.share({ title: tr('My {year}', { year }), text }).catch(() => {});
    else await navigator.clipboard?.writeText(text);
  }
</script>

<div class="pg">
  <h1>{tr('Your {year}', { year })}</h1>
  {#if years.length > 1}
    <div class="chips" role="group" aria-label={tr('Year')}>
      {#each years as y}<button aria-pressed={y === year} onclick={() => (year = y)}>{y}</button>{/each}
    </div>
  {/if}
  {#if !ready}
    <p class="quiet">{tr('Looking back…')}</p>
  {:else if !chapters.length}
    <p class="intro">{tr('Nothing marked as read in {year} yet. Mark a chapter as read at the end of it and this page fills in.', { year })}</p>
  {:else}
    <div class="big"><strong>{chapters.length}</strong><span>{days === 1 ? tr('chapters read, on 1 day') : tr('chapters read, on {n} days', { n: days })}</span></div>
    <div class="bars" role="img" aria-label={`${tr('Chapters read each month')}: ${MONTHS.map((m, i) => `${m} ${perMonth[i]}`).join(', ')}`}>
      {#each perMonth as n, i}
        <div class="col"><span class="bar" style="height: {Math.max(2, (n / top) * 100)}%"></span><small>{MONTHS[i][0]}</small></div>
      {/each}
    </div>
    <p class="quiet">{tr('Your busiest month was {month}, with {n} chapters.', { month: MONTHS[bestMonth], n: perMonth[bestMonth] })}</p>
    {#if topBooks.length}<p class="text">{tr('You spent the most time in {books}.', { books: topBooks.join(', ') })}</p>{/if}
    {#if finished.length}<p class="text"><strong>{tr('Books finished this year:')}</strong> {finished.map((b) => b.name).join(', ')}.</p>{/if}
    <ul class="facts">
      {#if notes}<li>{notes === 1 ? tr('1 verse note written') : tr('{n} verse notes written', { n: notes })}</li>{/if}
      {#if lights}<li>{lights === 1 ? tr('1 verse highlighted') : tr('{n} verses highlighted', { n: lights })}</li>{/if}
      {#if preached}<li>{tr('{n} sets of sermon notes', { n: preached })}</li>{/if}
      {#if answered}<li>{answered === 1 ? tr('1 answered prayer') : tr('{n} answered prayers', { n: answered })}</li>{/if}
      {#if learning}<li>{learning === 1 ? tr('1 verse being learned by heart') : tr('{n} verses being learned by heart', { n: learning })}</li>{/if}
    </ul>
    <button class="go" onclick={share}>{tr('Share my year')}</button>
  {/if}
  {#if ready && answeredList.length}
    <h2 class="sec">{tr('Answered prayers')}</h2>
    {#each answeredList as p (p.id)}
      <div class="answer">
        <p>{p.text}</p>
        <small>{p.date && p.date !== p.answered ? tr('Asked {asked}, answered {answered}', { asked: day(p.date), answered: day(p.answered) }) : tr('Answered {answered}', { answered: day(p.answered) })}</small>
        {#if p.note}<small class="from">{p.note}</small>{/if}
      </div>
    {/each}
  {/if}
  <p class="credit">{tr('Counted from the chapters you marked as read on this device. A chapter read twice counts once, on the day it was last marked.')}</p>
</div>

<style>
  .big { display: grid; margin: var(--space-4) 0; }
  .big strong { font-family: var(--heading-font), serif; font-size: 4.5rem; line-height: 1; color: var(--accent); }
  .big span { color: var(--muted); }
  .bars { display: grid; grid-template-columns: repeat(12, 1fr); gap: 6px; height: 140px; align-items: end; margin: var(--space-3) 0; }
  .col { display: grid; grid-template-rows: 1fr auto; height: 100%; justify-items: center; align-items: end; }
  .bar { width: 100%; background: var(--accent); border-radius: 4px 4px 0 0; }
  small { color: var(--muted); }
  .facts { padding-left: 1.2em; font-family: var(--reading-font); font-size: 1.05rem; line-height: 1.7; }
  .sec { font-size: 0.85rem; letter-spacing: 0.06em; text-transform: uppercase; color: var(--muted); margin: var(--space-6) 0 var(--space-2); }
  .answer { padding: var(--space-3) 0; border-bottom: 1px solid color-mix(in srgb, var(--line) 60%, transparent); display: grid; gap: 2px; }
  .answer p { margin: 0; font-family: var(--reading-font); font-size: 1.05rem; line-height: 1.5; }
  .answer small { color: var(--accent); }
  .answer .from { color: var(--muted); }
  .go { min-height: 48px; padding: 0 var(--space-5); border-radius: 999px; border: none; background: var(--accent); color: var(--base); font: inherit; font-weight: 600; cursor: pointer; margin-top: var(--space-3); }
</style>
