<script lang="ts">
  // Sync between devices, on the Yours page: turn it on, join with a code
  // from another device, see when it last ran, bring back an earlier copy,
  // and turn it off.
  import { onMount } from 'svelte';
  import { syncState, turnOn, turnOffHere, turnOffEverywhere, syncNow, syncLink, earlierCopies, bringBack } from './user/sync.svelte';
  import { saving } from './user/status.svelte';

  let { joinCode = '' }: { joinCode?: string } = $props();

  let typed = $state('');
  let joining = $state(false);
  let busy = $state(false);
  let error = $state('');
  let note = $state('');
  let showCode = $state(false);
  let confirmOff = $state(false);
  let copies: { at: number; size: number }[] | null = $state(null);

  onMount(() => {
    if (joinCode && !syncState.code) {
      typed = joinCode;
      joining = true;
    }
  });

  const when = (t: number) => new Date(t).toLocaleString(undefined, { dateStyle: 'medium', timeStyle: 'short' });

  async function run(fn: () => Promise<unknown>) {
    busy = true;
    error = '';
    note = '';
    try {
      await fn();
    } catch (e) {
      error = e instanceof Error && e.message ? e.message : 'That did not work. Try again.';
    } finally {
      busy = false;
    }
  }

  const start = () => run(async () => {
    await turnOn();
    showCode = true;
  });
  const join = () => run(async () => {
    await turnOn(typed);
    typed = '';
    joining = false;
    note = 'Joined. Everything from both devices is now on each.';
  });

  async function copyCode() {
    try {
      await navigator.clipboard.writeText(syncState.code);
      note = 'Code copied.';
    } catch {
      note = 'Copying was not allowed here. Write the code down instead.';
    }
  }

  async function sendLink() {
    const url = syncLink(syncState.code);
    try {
      if (navigator.share) await navigator.share({ title: 'Branded 4 Life sync', text: 'Open this on your other device to sync your notes', url });
      else {
        await navigator.clipboard.writeText(url);
        note = 'Link copied. Open it on your other device. Anyone with this link can see your notes, so send it only to yourself.';
      }
    } catch {
      /* Cancelled. */
    }
  }

  const loadCopies = () => run(async () => (copies = await earlierCopies()));
  const restoreCopy = (at: number) =>
    run(async () => {
      const got = await saving(bringBack(at));
      if (got) note = `Added back what that copy held: ${got.marks} notes and marks. Nothing here was removed.`;
    });
</script>

<section aria-labelledby="sync-title">
  <h2 id="sync-title">Sync between devices</h2>

  {#if !syncState.code}
    <p class="quiet">
      Keep your notes, highlights, lists, plans and answers the same on your phone and computer. There is no account: your devices share a code, and everything is locked with it before it leaves the device, so nobody else can read it, not even this site.
    </p>
    {#if syncState.message}<p class="message" role="status">{syncState.message}</p>{/if}
    <div class="buttons">
      <button class="primary" disabled={busy} onclick={start}>Turn on sync</button>
      <button disabled={busy} onclick={() => (joining = !joining)} aria-expanded={joining}>I have a code from another device</button>
    </div>
    {#if joining}
      <label class="code-entry">
        <span>Sync code</span>
        <input bind:value={typed} autocomplete="off" autocapitalize="characters" spellcheck="false" placeholder="XXXXX-XXXXX-XXXXX-XXXXX-XXXXX" />
      </label>
      <button class="primary" disabled={busy || !typed.trim()} onclick={join}>Join</button>
      <p class="quiet">What is on this device is kept and joined with what is already synced.</p>
    {/if}
  {:else}
    <p class="state" class:warn={syncState.state === 'failed'}>
      {#if syncState.state === 'syncing'}
        Syncing…
      {:else if syncState.state === 'failed' || syncState.state === 'offline'}
        {syncState.message}
      {:else if syncState.last}
        <span class="dot" aria-hidden="true"></span> Synced {when(syncState.last)}.
      {:else}
        Sync is on.
      {/if}
    </p>
    {#if syncState.joined}
      <p class="nudge">
        {syncState.joined === 1 ? 'One note was' : `${syncState.joined} notes were`} changed on two devices before they synced. Both versions are kept, one under the other, so you can tidy them.
      </p>
    {/if}

    <div class="buttons">
      <button disabled={busy || syncState.state === 'syncing'} onclick={() => run(syncNow)}>Sync now</button>
      <button onclick={() => (showCode = !showCode)} aria-expanded={showCode}>Add another device</button>
    </div>

    {#if showCode}
      <div class="pair">
        <p class="quiet">On your other device, open Yours, choose “I have a code from another device”, and type this code:</p>
        <p class="code" aria-label="Sync code">{syncState.code}</p>
        <div class="buttons">
          <button onclick={copyCode}>Copy the code</button>
          <button onclick={sendLink}>Send a link to yourself</button>
        </div>
        <p class="quiet">Keep the code private. Anyone with it can see and change your notes. If you lose every device, the code and a backup file are how you get them back, so writing it down is a good idea.</p>
      </div>
    {/if}

    <details ontoggle={(e) => (e.currentTarget as HTMLDetailsElement).open && copies === null && loadCopies()}>
      <summary>Earlier synced copies</summary>
      <p class="quiet">The server keeps earlier copies for a while. Bringing one back adds what it held to what is here; nothing is removed.</p>
      {#if copies === null}
        <p class="quiet">Looking…</p>
      {:else if !copies.length}
        <p class="quiet">None yet.</p>
      {:else}
        <ul class="snaps">
          {#each copies as c (c.at)}
            <li>
              <span>{when(c.at)}</span>
              <button disabled={busy} onclick={() => restoreCopy(c.at)}>Bring back</button>
            </li>
          {/each}
        </ul>
      {/if}
    </details>

    <details bind:open={confirmOff}>
      <summary>Turn off sync</summary>
      <p class="quiet">Your notes stay on every device either way.</p>
      <div class="buttons">
        <button disabled={busy} onclick={() => run(turnOffHere)}>Only on this device</button>
        <button disabled={busy} onclick={() => run(turnOffEverywhere)}>On every device, and delete the synced copy</button>
      </div>
    </details>
  {/if}

  {#if error}<p class="message warn" role="alert">{error}</p>{/if}
  {#if note}<p class="message" role="status">{note}</p>{/if}
</section>

<style>
  /* As on the rest of the Yours page. */
  h2 {
    font-family: var(--heading-font), serif;
    font-size: 1.3rem;
    margin: 0 0 var(--space-3);
  }
  .quiet { color: var(--muted); margin: var(--space-2) 0; }
  .nudge { color: var(--accent); margin: var(--space-2) 0; }
  .state { display: flex; align-items: center; gap: var(--space-2); margin: var(--space-3) 0 0; }
  .state.warn { color: #ff8a80; }
  .dot { width: 10px; height: 10px; border-radius: 50%; background: var(--accent); flex: none; }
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
  button:disabled { opacity: 0.5; }
  .message {
    margin-top: var(--space-3);
    padding: var(--space-3) var(--space-4);
    border-radius: 12px;
    background: color-mix(in srgb, var(--accent) 14%, transparent);
  }
  ul { list-style: none; margin: var(--space-3) 0 0; padding: 0; display: grid; gap: var(--space-2); }
  .snaps li { display: flex; justify-content: space-between; align-items: center; gap: var(--space-3); }
  .pair { margin-top: var(--space-3); }
  .code {
    font-family: ui-monospace, 'SF Mono', Menlo, Consolas, monospace;
    font-size: clamp(1rem, 4.6vw, 1.25rem);
    letter-spacing: 0.04em;
    padding: var(--space-3) var(--space-4);
    border: 1px solid var(--line);
    border-radius: 12px;
    user-select: all;
  }
  .code-entry {
    display: grid;
    gap: var(--space-2);
    margin: var(--space-3) 0;
  }
  .code-entry input {
    min-height: 44px;
    padding: 0 var(--space-3);
    border-radius: 12px;
    border: 1px solid var(--line);
    background: transparent;
    color: var(--text);
    font: inherit;
    font-family: ui-monospace, 'SF Mono', Menlo, Consolas, monospace;
    text-transform: uppercase;
  }
  details {
    margin-top: var(--space-4);
  }
  summary {
    cursor: pointer;
    min-height: 44px;
    display: flex;
    align-items: center;
  }
  .message.warn {
    color: #ff8a80;
  }
</style>
