<script lang="ts">
  // Make your own plan, as lib/plans/plan_builder.dart: what to read (books or a
  // reading list), then how fast (minutes a day, a finish date or days).
  import type { Book } from './data';
  import { lists as allLists, items } from './user/store';
  import { saving } from './user/status.svelte';
  import { dayNumber } from './user/backup';
  import { minutes, saveOwnPlan, setActive, type Passage } from './plans';

  let { books, done }: { books: Book[]; done: (key: string | null) => void } = $props();

  type Pace = 'minutes' | 'date' | 'days';
  const PACES: [Pace, string][] = [
    ['minutes', 'Minutes a day'],
    ['date', 'Finish by'],
    ['days', 'Days'],
  ];

  const now = new Date();
  const iso = (d: Date) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
  let list: number | null = $state(null);
  let chosenBooks: number[] = $state([]);
  let name = $state('');
  let pace: Pace = $state('minutes');
  let perDay = $state(10);
  let days = $state(30);
  let finish = $state(iso(new Date(now.getFullYear(), now.getMonth(), now.getDate() + 30)));
  let openSection: string | null = $state(null);

  let lists: { id: number; name: string; size: number }[] = $state([]);
  allLists().then((l) => (lists = l.filter((x) => x.size > 0)), () => {});

  let listChapters: Passage[] = $state([]);
  $effect(() => {
    const id = list;
    if (id == null) return;
    void items(id).then((rows) => {
      // A whole book (chapter 0) is every chapter of it; each chapter once, in the list's order.
      const all = rows.flatMap((r) =>
        r.chapter === 0 ? Array.from({ length: books.find((b) => b.id === r.book)?.chapters ?? 0 }, (_, i) => ({ book: r.book, chapter: i + 1 })) : [{ book: r.book, chapter: r.chapter }],
      );
      const seen = new Set<string>();
      listChapters = all.filter((p) => !seen.has(`${p.book}.${p.chapter}`) && !!seen.add(`${p.book}.${p.chapter}`));
    });
  });

  const chapters = $derived(
    list != null ? listChapters : books.filter((b) => chosenBooks.includes(b.id)).flatMap((b) => Array.from({ length: b.chapters }, (_, i) => ({ book: b.id, chapter: i + 1 }))),
  );

  let total = $state(0);
  $effect(() => {
    const c = chapters;
    void minutes(c).then((m) => (total = m));
  });

  /** Never more days than chapters, so that no day is empty. */
  const length = $derived.by(() => {
    const [y, m, d] = finish.split('-').map(Number);
    const wanted = pace === 'minutes' ? Math.ceil(total / perDay) : pace === 'date' ? dayNumber(new Date(y, m - 1, d)) - dayNumber(now) + 1 : days;
    return Math.min(Math.max(1, wanted || 1), Math.max(1, chapters.length));
  });

  const suggested = $derived.by(() => {
    if (list != null) return lists.find((l) => l.id === list)?.name ?? '';
    const names = books.filter((b) => chosenBooks.includes(b.id)).map((b) => b.name);
    return names.length === 0 ? 'My plan' : names.length === 1 ? names[0] : names.length === 2 ? `${names[0]} and ${names[1]}` : `${names[0]} and ${names.length - 1} more`;
  });

  const sections = $derived([...new Set(books.map((b) => b.section))]);
  const count = (n: number, word: string) => `${n} ${word}${n === 1 ? '' : 's'}`;

  function toggleSection(section: string) {
    const inside = books.filter((b) => b.section === section).map((b) => b.id);
    const all = inside.every((id) => chosenBooks.includes(id));
    chosenBooks = all ? chosenBooks.filter((id) => !inside.includes(id)) : [...new Set([...chosenBooks, ...inside])];
  }
  function toggleBook(id: number) {
    chosenBooks = chosenBooks.includes(id) ? chosenBooks.filter((x) => x !== id) : [...chosenBooks, id];
  }

  async function start() {
    const key = `own.${Date.now()}`;
    const title = name.trim() || suggested;
    await saving(saveOwnPlan({ key, title, days: length, chapters: chapters.map((c) => [c.book, c.chapter]) }).then(() => setActive(key)));
    done(key);
  }
</script>

<div class="builder">
  <button class="back" onclick={() => done(null)}>‹ Reading plans</button>
  <h1>Make your own plan</h1>

  <h2>What to read</h2>
  {#if lists.length}
    <div class="chips">
      <button class:on={list === null} aria-pressed={list === null} onclick={() => (list = null)}>Choose books</button>
      {#each lists as l (l.id)}<button class:on={list === l.id} aria-pressed={list === l.id} onclick={() => (list = l.id)}>{l.name}</button>{/each}
    </div>
  {/if}
  {#if list === null}
    <div class="sections">
      {#each sections as section (section)}
        {@const inside = books.filter((b) => b.section === section)}
        {@const n = inside.filter((b) => chosenBooks.includes(b.id)).length}
        <div class="section">
          <div class="head">
            <input
              type="checkbox"
              aria-label="All of {section}"
              checked={n === inside.length}
              indeterminate={n > 0 && n < inside.length}
              onchange={() => toggleSection(section)}
            />
            <button aria-expanded={openSection === section} onclick={() => (openSection = openSection === section ? null : section)}>
              <span>{section}{#if n}<small>{n} of {inside.length} chosen</small>{/if}</span>
              <span class="chev" class:open={openSection === section} aria-hidden="true">›</span>
            </button>
          </div>
          {#if openSection === section}
            <div class="books">
              {#each inside as b (b.id)}
                <label><input type="checkbox" checked={chosenBooks.includes(b.id)} onchange={() => toggleBook(b.id)} /> {b.name}</label>
              {/each}
            </div>
          {/if}
        </div>
      {/each}
    </div>
  {/if}

  <h2>How fast</h2>
  <div class="segments" role="radiogroup" aria-label="How fast">
    {#each PACES as [p, title]}<button role="radio" aria-checked={pace === p} class:on={pace === p} onclick={() => (pace = p)}>{title}</button>{/each}
  </div>
  {#if pace === 'minutes'}
    <div class="chips">
      {#each [5, 10, 15, 20, 30, 45] as m}<button class:on={perDay === m} aria-pressed={perDay === m} onclick={() => (perDay = m)}>{m} min</button>{/each}
    </div>
  {:else if pace === 'days'}
    <div class="chips">
      {#each [7, 14, 30, 60, 90, 180, 365] as d}<button class:on={days === d} aria-pressed={days === d} onclick={() => (days = d)}>{d} days</button>{/each}
    </div>
  {:else}
    <input class="date" type="date" bind:value={finish} min={iso(now)} max={iso(new Date(now.getFullYear() + 5, now.getMonth(), now.getDate()))} aria-label="Finish by" />
  {/if}

  <h2>Name</h2>
  <input class="name" type="text" bind:value={name} placeholder={suggested} aria-label="Name" />

  <div class="foot">
    <p>
      {chapters.length ? `${count(chapters.length, 'chapter')} over ${count(length, 'day')}, about ${count(Math.ceil(total / length), 'minute')} a day` : 'Choose something to read.'}
    </p>
    <button class="primary" disabled={!chapters.length} onclick={start}>Start this plan</button>
  </div>
</div>

<style>
  .builder {
    max-width: 720px;
    margin: 0 auto;
    padding: var(--space-4) var(--space-5) 160px;
  }
  h1 {
    font-family: var(--heading-font), serif;
    font-size: clamp(2rem, 8vw, 3rem);
    margin: var(--space-3) 0;
    line-height: 1.1;
  }
  h2 {
    font-family: var(--heading-font), serif;
    font-size: 1.15rem;
    margin: var(--space-6) 0 var(--space-2);
  }
  .back {
    min-height: 44px;
    padding: 0;
    border: none;
    background: none;
    color: var(--accent);
    font: inherit;
    font-weight: 600;
    cursor: pointer;
  }
  .chips {
    display: flex;
    flex-wrap: wrap;
    gap: 8px;
    margin-bottom: var(--space-2);
  }
  .chips button {
    min-height: 40px;
    padding: 0 14px;
    border: 1px solid var(--line);
    border-radius: 999px;
    background: none;
    color: var(--text);
    font: inherit;
    cursor: pointer;
  }
  .chips button.on {
    background: var(--accent);
    border-color: var(--accent);
    color: var(--base);
    font-weight: 600;
  }
  .sections {
    border: 1px solid var(--line);
    border-radius: 20px;
    background: color-mix(in srgb, var(--raised) 80%, transparent);
    overflow: hidden;
  }
  .section + .section {
    border-top: 1px solid color-mix(in srgb, var(--line) 60%, transparent);
  }
  .head {
    display: flex;
    align-items: center;
    padding-left: var(--space-3);
  }
  .head button {
    flex: 1;
    display: flex;
    justify-content: space-between;
    align-items: center;
    min-height: 52px;
    padding: 0 var(--space-3);
    border: none;
    background: none;
    color: var(--text);
    font: inherit;
    text-align: left;
    cursor: pointer;
  }
  .head small {
    display: block;
    color: var(--accent);
    font-size: 0.82rem;
  }
  .chev {
    transition: transform 0.2s ease;
    color: var(--muted);
  }
  .chev.open {
    transform: rotate(90deg);
  }
  input[type='checkbox'] {
    width: 20px;
    height: 20px;
    accent-color: var(--accent);
  }
  .books {
    display: grid;
    grid-template-columns: repeat(auto-fill, minmax(150px, 1fr));
    padding: 0 var(--space-3) var(--space-3) var(--space-6);
  }
  .books label {
    display: flex;
    gap: 8px;
    align-items: center;
    min-height: 40px;
    cursor: pointer;
  }
  .segments {
    display: flex;
    border: 1px solid var(--line);
    border-radius: 999px;
    overflow: hidden;
    margin-bottom: var(--space-3);
  }
  .segments button {
    flex: 1;
    min-height: 44px;
    border: none;
    background: none;
    color: var(--text);
    font: inherit;
    cursor: pointer;
  }
  .segments button.on {
    background: var(--accent);
    color: var(--base);
    font-weight: 600;
  }
  .date,
  .name {
    width: 100%;
    box-sizing: border-box;
    min-height: 48px;
    padding: 0 var(--space-3);
    border: 1px solid var(--line);
    border-radius: 14px;
    background: color-mix(in srgb, var(--base) 70%, transparent);
    color: var(--text);
    font: inherit;
    color-scheme: dark light;
  }
  .foot {
    position: sticky;
    bottom: 96px;
    margin-top: var(--space-6);
    padding: var(--space-3);
    border: 1px solid var(--line);
    border-radius: 20px;
    background: color-mix(in srgb, var(--base) 88%, transparent);
    backdrop-filter: blur(12px);
    text-align: center;
  }
  .foot p {
    margin: 0 0 var(--space-2);
    font-weight: 600;
  }
  .primary {
    width: 100%;
    min-height: 50px;
    border: none;
    border-radius: 999px;
    background: var(--accent);
    color: var(--base);
    font: inherit;
    font-weight: 700;
    cursor: pointer;
  }
  .primary:disabled {
    opacity: 0.45;
    cursor: default;
  }
</style>
