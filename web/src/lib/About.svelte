<script lang="ts">
  // Sources and credits (lib/about_screen.dart, word for word) and what this
  // site does and does not do with anything about you.
  import { credits } from './data';

  let { page, open }: { page: 'about' | 'privacy'; open: (p: 'about' | 'privacy') => void } = $props();

  // Credits for parts of the phone app the browser version does not have.
  const PHONE_ONLY = new Set(['PDF files']);
  // Credits for parts only the website has.
  const WEB_ONLY: [string, string][] = [
    ['SimpleWebAuthn', 'Passkey sign-in for the optional accounts, by Matthew Miller and contributors. MIT License.'],
  ];
  let list: [string, string][] | null = $state(null);
  let failed = $state(false);
  credits().then((c) => (list = [...c.filter(([name]) => !PHONE_ONLY.has(name)), ...WEB_ONLY]), () => (failed = true));
</script>

<div class="about">
  <div class="tabs" role="tablist" aria-label="About">
    <button role="tab" aria-selected={page === 'about'} class:on={page === 'about'} onclick={() => open('about')}>Sources and credits</button>
    <button role="tab" aria-selected={page === 'privacy'} class:on={page === 'privacy'} onclick={() => open('privacy')}>Privacy</button>
  </div>

  {#if page === 'privacy'}
    <article>
      <h1>Privacy</h1>
      <p class="lead">Branded 4 Life Study Bible needs no account, and has no ads and no tracking. Nothing about you is collected unless you choose to make an account. Your notes, highlights, searches and anything you type in the Guide are never sent anywhere, unless you turn on sync, and then only in a locked form that nobody else can read.</p>

      <h2>What stays in your browser</h2>
      <ul>
        <li>Your notes, highlights, bookmarks, lists, reading plans, study answers, verses you are learning and settings are kept in this browser on this device. Unless you turn on sync, they are kept nowhere else.</li>
        <li>What you type in the Guide is not saved at all.</li>
        <li>A backup file is made only when you ask for one, and it goes where you put it. It is the same kind of file as the Android app's, so either can open it.</li>
        <li>A study someone sends you is read in your browser. Opening one sends nothing back.</li>
      </ul>

      <h2>Sync between devices</h2>
      <p>Sync is off unless you turn it on, on the Yours page. When it is on:</p>
      <ul>
        <li>Your device makes a random sync code. Your other devices join by typing that code or opening a link that holds it. There is no account, name or email.</li>
        <li>Before anything leaves your device, it is locked (encrypted with AES-256) with a key made from the code. The key never leaves your devices, so this site's server cannot read your notes, and neither can Cloudflare or anyone else who gets hold of the stored copy.</li>
        <li>The server keeps the locked copy, and earlier locked copies for a while so a mistake can be undone. It also keeps a check value made from the code, so that only devices with the code can change or delete the copy. It does not record which devices use it or where they are.</li>
        <li>What is synced: notes, highlights, bookmarks, folders, reading lists, chapters read, reading plans and your progress, study answers, verses you are learning, word cards, sermon notes and the prayer journal. Settings such as the look and text size stay on each device.</li>
        <li>Anyone who has your sync code can see and change your synced notes, so keep it private. If the code is lost, nobody can unlock the copy, including us.</li>
        <li>To stop, choose Turn off sync on the Yours page. Turning it off on every device deletes the copy and every earlier copy from the server straight away. Your notes stay on each device.</li>
      </ul>

      <h2>If you make an account</h2>
      <p>An account is optional. Everything on the site works without one; it is only for being known by name to other readers, in groups and messages as they are added.</p>
      <ul>
        <li><strong>What is kept:</strong> the name and colour you choose, when the account was made and last used, the public half of each passkey (the private half never leaves your phone or computer), and a list of the devices you are signed in on, named like "Chrome on Android", with when each was last used.</li>
        <li><strong>What is not:</strong> your notes, highlights, bookmarks, prayer journal, sermon notes, reading or searches. They are not part of an account. No email, phone number, password, location or contacts are asked for.</li>
        <li><strong>Who sees it:</strong> your name and colour will be shown only to people in the same groups as you. There are no public profiles and no way to search for people.</li>
        <li><strong>One cookie:</strong> signing in sets a single cookie that keeps you signed in. It is only sent to this site's account service, cannot be read by scripts on the page, and is removed when you sign out. Without an account, no cookie is set.</li>
        <li><strong>Limits:</strong> to stop misuse, the server counts sign-in tries from each internet address for an hour, keeping only a scrambled form of the address.</li>
        <li><strong>Download and delete:</strong> on the Yours page you can download everything the account holds, or delete the account. Deleting removes it from the server straight away; the database's own safety copies are gone within 30 days.</li>
        <li><strong>Unused accounts:</strong> an account not used for 2 years will be deleted. Signed-in devices not used for 180 days are signed out.</li>
        <li>Accounts are for people aged 13 and over.</li>
      </ul>

      <h2>What the site fetches</h2>
      <p>The words, notes, maps and pictures all come from this site, as you open them, and are kept by your browser so they open again with no connection. The site loads no fonts, scripts or pictures from other companies, and sets no cookies unless you sign in.</p>
      <p>When it opens, the app asks the site which country you are in, worked out from your internet address, only to know whether the King James Version may be shown there. The answer is kept in your browser and is not recorded.</p>

      <h2>Things the site asks other places for</h2>
      <ul>
        <li><strong>Recorded voices.</strong> When you choose a recorded voice to read aloud, this site's server fetches that chapter's recording from openbible.com or from the app's release files on GitHub and passes it to you. Those places see this site's server, not you.</li>
        <li><strong>Christian radio.</strong> The list of stations is fetched by this site's server from Radio Browser. When you play a station, your device connects to that station directly, so the station can see your internet address. Radio is not offered in the United Kingdom.</li>
        <li><strong>Group reading plans.</strong> A plan you share is saved on this site under a random link, with its title and passages. Each device that ticks a day sends the plan and day with a random code made on that device, so the plan can show how many have read. No names or accounts are involved. Anyone who has the link can see the plan.</li>
      </ul>

      <h2>The server</h2>
      <p>The site is served by Cloudflare. Like any web host, Cloudflare sees your internet address when your browser asks for a page; its own privacy policy covers what it keeps. The site's own request logs are turned off, and it keeps no record of who visits or what they read.</p>

      <h2>The verse box and the browser add-on</h2>
      <p>The verse of the day box that other websites can show is a page from this site in a frame: it sets no cookies and stores nothing. The browser add-on looks for Bible references only inside your own browser. When you point at one, it sends just that reference, such as "John 3:16", to this site to fetch the words, and keeps its on and off switches in your browser. Nothing about you or the page you are reading is sent or kept.</p>

      <h2>Anyone using it</h2>
      <p>There are no ads, and nothing is collected from anyone who has not made an account, so the site can be used by people of any age. Making an account is for people aged 13 and over.</p>

      <h2>Questions</h2>
      <p>Open an issue on <a href="https://github.com/GhostKrampus/Gecko-Bible/issues" rel="noopener">GitHub</a>. Issues are public, so leave private details out.</p>
      <p class="quiet">Last changed December 12, 2026, to describe the optional accounts.</p>
    </article>
  {:else}
    <article>
      <h1>Sources and credits</h1>
      <p class="lead">The texts, notes, pictures and data come from these people and projects, credited as their licenses ask.</p>
      {#if failed}
        <p class="quiet">The list could not be opened. Try again with a connection.</p>
      {:else if list}
        <dl>
          {#each list as [name, detail]}
            <dt>{name}</dt>
            <dd>{detail}</dd>
          {/each}
        </dl>
        <p class="quiet">The source of this site and the app is on <a href="https://github.com/GhostKrampus/Gecko-Bible" rel="noopener">GitHub</a>.</p>
      {:else}
        <p class="quiet" aria-live="polite">Opening…</p>
      {/if}
    </article>
  {/if}
</div>

<style>
  .about { max-width: 720px; margin: 0 auto; padding: var(--space-4) var(--space-5) 140px; }
  .tabs { display: flex; margin: var(--space-3) 0 var(--space-5); border: 1px solid var(--line); border-radius: 999px; overflow: hidden; }
  .tabs button { flex: 1; min-height: 44px; border: none; background: none; color: var(--text); font: inherit; cursor: pointer; }
  .tabs button.on { background: var(--accent); color: var(--base); font-weight: 600; }
  h1 { font-family: var(--heading-font), serif; font-size: clamp(2.2rem, 9vw, 3.2rem); margin: 0 0 var(--space-3); line-height: 1.1; }
  h2 { font-size: 1.1rem; margin: var(--space-5) 0 var(--space-2); }
  .lead { font-size: 1.1rem; }
  p, li, dd { line-height: 1.6; }
  ul { padding-left: 1.2em; }
  li { margin: var(--space-2) 0; }
  dt { font-weight: 600; margin-top: var(--space-4); }
  dd { margin: var(--space-1) 0 0; color: var(--muted); }
  a { color: var(--accent); }
  .quiet { color: var(--muted); margin-top: var(--space-5); }
  article { animation: in var(--dur-calm) var(--ease-out) both; }
  @keyframes in { from { opacity: 0; transform: translateY(8px); } }
  @media (prefers-reduced-motion: reduce) { article { animation: none; } }
</style>
