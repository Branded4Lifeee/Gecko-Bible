<script lang="ts">
  // The optional account, on the Yours page. Signed out it explains itself and
  // offers a passkey; signed in it shows the name, passkeys and signed-in
  // devices, with download and delete. Nothing here is needed for anything else.
  import { onMount } from 'svelte';
  import { t, lang, locale } from './i18n/index.svelte';
  import {
    accountState, loadAccount, passkeysWork, signUp, signIn, addPasskey, rename, setColour,
    removePasskey, signOutDevice, signOut, downloadAccount, deleteAccount,
  } from './user/account.svelte';

  const COLOURS = ['#c8a24a', '#7fa7c9', '#9cc08a', '#d48a7b', '#b49bd1', '#e0b872', '#7cc4b8', '#c98fae'];

  let making = $state(false);
  let name = $state('');
  let adult = $state(false);
  let editing = $state(false);
  let newName = $state('');
  let confirmDelete = $state(false);
  let busy = $state(false);
  let error = $state('');
  let note = $state('');
  const works = passkeysWork();

  onMount(() => {
    loadAccount();
  });

  const when = (ms: number) => new Date(ms).toLocaleDateString(lang.code === 'en' ? undefined : locale(), { dateStyle: 'medium' });

  async function run(fn: () => Promise<unknown>, done = '') {
    busy = true;
    error = '';
    note = '';
    try {
      await fn();
      note = done;
    } catch (e) {
      error = e instanceof Error && e.message ? t(e.message) : t('That did not work. Try again.');
    } finally {
      busy = false;
    }
  }

  const initial = (n: string) => [...n.trim()][0]?.toUpperCase() ?? '?';
</script>

<section aria-labelledby="account-title">
  <h2 id="account-title">{t('Account')}</h2>

  {#if accountState.status === 'in' && accountState.info}
    {@const info = accountState.info}
    <div class="who">
      <span class="avatar" style="background: {COLOURS[info.account.colour] ?? COLOURS[0]}" aria-hidden="true">{initial(info.account.name)}</span>
      <div>
        <p class="name">{info.account.name}</p>
        <p class="quiet small">{t('Shown to people in the same groups.')}</p>
      </div>
    </div>

    {#if editing}
      <label class="field">
        <span>{t('Your name')}</span>
        <input bind:value={newName} maxlength="40" autocomplete="nickname" />
      </label>
      <div class="colours" role="group" aria-label={t('Colour')}>
        {#each COLOURS as c, i}
          <button class="swatch" class:on={info.account.colour === i} style="background: {c}" aria-label={t('Colour {n}', { n: i + 1 })} aria-pressed={info.account.colour === i} onclick={() => run(() => setColour(i))}></button>
        {/each}
      </div>
      <div class="buttons">
        <button class="primary" disabled={busy || newName.trim().length < 2} onclick={() => run(async () => { await rename(newName); editing = false; })}>{t('Save')}</button>
        <button onclick={() => (editing = false)}>{t('Cancel')}</button>
      </div>
    {:else}
      <div class="buttons">
        <button onclick={() => { newName = info.account.name; editing = true; }}>{t('Change name or colour')}</button>
        <button disabled={busy} onclick={() => run(signOut)}>{t('Sign out')}</button>
      </div>
    {/if}

    <details>
      <summary>{t('Passkeys')}</summary>
      <ul>
        {#each info.passkeys as k (k.id)}
          <li>
            <span>{k.label}<br /><span class="quiet small">{t('Last used {when}', { when: when(k.used) })}</span></span>
            {#if info.passkeys.length > 1}<button disabled={busy} onclick={() => run(() => removePasskey(k.id))}>{t('Remove')}</button>{/if}
          </li>
        {/each}
      </ul>
      <button disabled={busy || !works} onclick={() => run(addPasskey, t('Passkey added.'))}>{t('Add a passkey')}</button>
      <p class="quiet small">{t('Add one on each phone or computer you use, so losing one does not lock you out.')}</p>
    </details>

    <details>
      <summary>{t('Signed-in devices')}</summary>
      <ul>
        {#each info.sessions as s (s.id)}
          <li>
            <span>{s.label}{s.current ? ` (${t('this device')})` : ''}<br /><span class="quiet small">{t('Last used {when}', { when: when(s.seen) })}</span></span>
            <button disabled={busy} onclick={() => run(() => signOutDevice(s.id))}>{t('Sign out')}</button>
          </li>
        {/each}
      </ul>
    </details>

    <details bind:open={confirmDelete}>
      <summary>{t('Download or delete your account')}</summary>
      <div class="buttons">
        <button disabled={busy} onclick={() => run(downloadAccount)}>{t('Download my account')}</button>
      </div>
      <p class="quiet">{t('Deleting your account removes your name, passkeys and signed-in devices from the server straight away. Your notes are not part of the account and stay on your devices.')}</p>
      <div class="buttons">
        <button class="danger" disabled={busy} onclick={() => run(deleteAccount, t('Your account was deleted.'))}>{t('Delete my account')}</button>
      </div>
    </details>
  {:else if accountState.status === 'unavailable'}
    <p class="quiet">{t('Accounts are not ready yet.')}</p>
  {:else}
    <p class="quiet">{t('Optional. Everything on this site works without one. An account gives you a name to use with other readers, for groups and messages. Your notes are never part of it.')}</p>
    {#if !works}
      <p class="quiet">{t('This browser cannot use passkeys, so it cannot sign in.')}</p>
    {:else if making}
      <label class="field">
        <span>{t('Your name')}</span>
        <input bind:value={name} maxlength="40" autocomplete="nickname" />
      </label>
      <p class="quiet small">{t('Shown to people in the same groups. It can be a first name or a nickname.')}</p>
      <label class="tick">
        <input type="checkbox" bind:checked={adult} />
        <span>{t('I am 13 or older')}</span>
      </label>
      <div class="buttons">
        <button class="primary" disabled={busy || name.trim().length < 2 || !adult} onclick={() => run(() => signUp(name, adult))}>{t('Make the account')}</button>
        <button onclick={() => (making = false)}>{t('Cancel')}</button>
      </div>
      <p class="quiet small">{t('Your phone or computer will ask for its screen lock (fingerprint, face or PIN) to make a passkey. There is no password.')}</p>
    {:else}
      <div class="buttons">
        <button class="primary" disabled={busy} onclick={() => run(signIn)}>{t('Sign in with a passkey')}</button>
        <button disabled={busy} onclick={() => (making = true)}>{t('Make an account')}</button>
      </div>
    {/if}
    <p class="quiet small">{t('Signing in needs a connection.')}</p>
  {/if}

  {#if error}<p class="message warn" role="alert">{error}</p>{/if}
  {#if note}<p class="message" role="status">{note}</p>{/if}
</section>

<style>
  h2 {
    font-family: var(--ui-font);
    font-size: 0.74rem;
    font-weight: 600;
    letter-spacing: 0.16em;
    text-transform: uppercase;
    color: var(--accent);
    margin: 0 0 var(--space-3);
  }
  .quiet { color: var(--muted); margin: var(--space-2) 0; }
  .small { font-size: 0.88rem; }
  .who { display: flex; align-items: center; gap: var(--space-3); }
  .who p { margin: 0; }
  .name { font-size: 1.15rem; font-weight: 600; }
  .avatar {
    width: 44px; height: 44px; border-radius: 50%; flex: none;
    display: grid; place-items: center; font-weight: 700; color: #1b1712; font-size: 1.2rem;
  }
  .buttons { display: flex; flex-wrap: wrap; gap: var(--space-2); margin-top: var(--space-3); }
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
  button.primary { background: var(--accent); border-color: var(--accent); color: var(--base); font-weight: 600; }
  button.danger { border-color: #ff8a80; color: #ff8a80; }
  button:disabled { opacity: 0.5; }
  .field { display: grid; gap: var(--space-2); margin: var(--space-3) 0 0; }
  .field input {
    min-height: 44px; padding: 0 var(--space-3); border-radius: 12px;
    border: 1px solid var(--line); background: transparent; color: var(--text); font: inherit;
  }
  .tick { display: flex; align-items: center; gap: var(--space-2); min-height: 44px; }
  .tick input { width: 22px; height: 22px; accent-color: var(--accent); }
  .colours { display: flex; flex-wrap: wrap; gap: var(--space-2); margin-top: var(--space-3); }
  .swatch { width: 44px; height: 44px; padding: 0; border: 2px solid transparent; }
  .swatch.on { border-color: var(--text); }
  details { margin-top: var(--space-4); }
  summary { cursor: pointer; min-height: 44px; display: flex; align-items: center; }
  ul { list-style: none; margin: var(--space-2) 0 var(--space-3); padding: 0; display: grid; gap: var(--space-3); }
  li { display: flex; justify-content: space-between; align-items: center; gap: var(--space-3); }
  .message {
    margin-top: var(--space-3);
    padding: var(--space-3) var(--space-4);
    border-radius: 12px;
    background: color-mix(in srgb, var(--accent) 14%, transparent);
  }
  .message.warn { color: #ff8a80; }
</style>
