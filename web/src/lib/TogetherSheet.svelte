<script lang="ts">
  // Reading with a friend: start a room or join one by code, see who is in it.
  import Sheet from './Sheet.svelte';
  import { t } from './i18n/index.svelte';
  import type { Book } from './data';
  import type { Place } from './settings.svelte';
  import { href } from './route.svelte';
  import { together, startRoom, joinRoom, leaveRoom, roomLink, myName, setMyName } from './together/together.svelte';
  import { RoomCodeError } from './together/code';
  import { makeShare } from './shares';

  let { open = $bindable(false), place, books, go }: { open: boolean; place: Place; books: Book[]; go: (p: Place) => void } = $props();

  let name = $state(myName());
  let typed = $state('');
  let problem = $state('');
  let copied = $state('');
  const where = (b: number, c: number) => `${books.find((x) => x.id === b)?.name ?? ''} ${c}`;

  async function start() {
    problem = '';
    setMyName(name);
    await startRoom();
  }
  async function join() {
    problem = '';
    setMyName(name);
    try {
      await joinRoom(typed);
      typed = '';
    } catch (e) {
      problem = e instanceof RoomCodeError ? t(e.message) : t('Could not join. Check the connection and try again.');
    }
  }
  // A branded4life.net/s/ link that holds only the place; the code rides after
  // the #, so it never reaches the server. Made once for each room and chapter.
  const links = new Map<string, string>();
  async function link(): Promise<string> {
    const at = `${together.code}|${place.book}|${place.chapter}`;
    if (!links.has(at)) {
      try {
        const made = await makeShare('friend', t('Read with me'), { book: place.book, chapter: place.chapter });
        links.set(at, made.url);
      } catch {
        return roomLink(together.code, href({ book: place.book, chapter: place.chapter }, books));
      }
    }
    return `${links.get(at)}#with=${together.code}`;
  }
  // Made ahead, so sending is still within the tap (share sheets need that).
  $effect(() => {
    if (open && together.code && place) void link();
  });
  async function send() {
    const url = await link();
    if (navigator.share) {
      try {
        await navigator.share({ title: t('Read with me'), text: t('Read with me: {place}. Code {code}', { place: where(place.book, place.chapter), code: together.code }), url });
        return;
      } catch {
        /* closed */
      }
    }
    await navigator.clipboard?.writeText(url);
    copied = 'link';
    setTimeout(() => (copied = ''), 2000);
  }
  async function copyCode() {
    await navigator.clipboard?.writeText(together.code);
    copied = 'code';
    setTimeout(() => (copied = ''), 2000);
  }
</script>

<Sheet bind:open label={t('Read with a friend')}>
  <h2>{t('Read with a friend')}</h2>
  {#if !together.code}
    <p class="quiet">{t('Open the same chapter together and see each other’s highlights as you make them. No accounts. What you send is locked with the code, so only those with it can read it, and nothing is kept once you leave.')}</p>
    <label class="field">
      <span>{t('Your name (shown to your friend)')}</span>
      <input bind:value={name} maxlength="30" autocomplete="given-name" placeholder={t('Optional')} />
    </label>
    <button class="primary" onclick={start}>{t('Start reading together')}</button>
    <form
      class="join"
      onsubmit={(e) => {
        e.preventDefault();
        void join();
      }}
    >
      <label class="field">
        <span>{t('Or join with a code')}</span>
        <input bind:value={typed} placeholder="XXXX-XXXX-XXXX" autocapitalize="characters" spellcheck="false" />
      </label>
      <button class="plain" disabled={!typed.trim()}>{t('Join')}</button>
    </form>
  {:else}
    <p class="code" aria-label={t('Reading code')}>{together.code}</p>
    <div class="line">
      <button class="primary" onclick={send}>{copied === 'link' ? t('Link copied') : t('Send the link')}</button>
      <button class="plain" onclick={copyCode}>{copied === 'code' ? t('Copied') : t('Copy the code')}</button>
    </div>
    <p class="quiet" role="status">
      {#if together.status === 'joining'}{t('Joining…')}
      {:else if together.status === 'lost'}{t('Connection lost. Trying again…')}
      {:else if together.status === 'full'}{t('This room is full (8 people).')}
      {:else if together.status === 'missing'}{t('Reading together is not on this copy of the site yet.')}
      {:else if !together.friends.length}{t('Waiting for your friend. Send them the link, or read out the code.')}
      {/if}
    </p>
    {#if together.friends.length}
      <ul class="friends">
        {#each together.friends as f, i (f.id)}
          <li>
            <span class="who">{f.name.trim() || t('Friend {n}', { n: i + 1 })}</span>
            <span class="at">{where(f.book, f.chapter)}{#if f.verse}:{f.verse}{/if}</span>
            {#if f.book !== place.book || f.chapter !== place.chapter}
              <button class="plain small" onclick={() => go({ book: f.book, chapter: f.chapter, verse: f.verse ?? undefined })}>{t('Go there')}</button>
            {:else}
              <span class="same">{t('Same chapter')}</span>
            {/if}
          </li>
        {/each}
      </ul>
    {/if}
    <label class="switch">
      <input type="checkbox" bind:checked={together.follow} />
      <span>{t('Turn the page when a friend does')}</span>
    </label>
    <button class="plain" onclick={leaveRoom}>{t('Stop reading together')}</button>
  {/if}
  {#if problem}<p class="problem" role="alert">{problem}</p>{/if}
  <p class="small quiet">{t('Only highlights in the chapter you are on are shared, with your name and where you are reading. Notes stay on your device.')}</p>
</Sheet>

<style>
  h2 { font-family: var(--heading-font), serif; color: var(--accent); margin: 0 0 var(--space-3); }
  .quiet { color: var(--muted); }
  .small { font-size: 0.85rem; }
  .field { display: grid; gap: var(--space-1); margin: var(--space-3) 0; }
  .field span { font-size: 0.9rem; color: var(--muted); }
  input:not([type='checkbox']) { min-height: 44px; padding: 0 var(--space-3); border-radius: 12px; border: 1px solid var(--line); background: transparent; color: var(--text); font: inherit; }
  .primary { min-height: 44px; padding: 0 var(--space-4); border-radius: 999px; border: none; background: var(--accent); color: var(--base); font: inherit; font-weight: 600; cursor: pointer; }
  .plain { min-height: 44px; padding: 0 var(--space-4); border-radius: 999px; border: 1px solid var(--line); background: transparent; color: var(--text); font: inherit; cursor: pointer; }
  .plain.small { min-height: 36px; padding: 0 var(--space-3); }
  .join { display: flex; gap: var(--space-2); align-items: end; margin-top: var(--space-4); }
  .join .field { flex: 1; margin: 0; }
  .line { display: flex; gap: var(--space-2); flex-wrap: wrap; }
  .code { font-family: ui-monospace, monospace; font-size: 1.6rem; letter-spacing: 0.08em; text-align: center; margin: var(--space-2) 0 var(--space-4); color: var(--accent); }
  .friends { list-style: none; padding: 0; margin: var(--space-3) 0; display: grid; gap: var(--space-2); }
  .friends li { display: flex; gap: var(--space-2); align-items: center; flex-wrap: wrap; }
  .who { font-weight: 600; }
  .at, .same { color: var(--muted); }
  .friends button, .same { margin-left: auto; }
  .switch { display: flex; gap: var(--space-2); align-items: center; margin: var(--space-3) 0; min-height: 44px; }
  .problem { color: var(--danger, #e57373); }
</style>
