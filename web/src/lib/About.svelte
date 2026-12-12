<script lang="ts">
  // Sources and credits (lib/about_screen.dart, word for word) and what this
  // site does and does not do with anything about you.
  import { credits } from './data';

  let { page, open }: { page: 'about' | 'privacy'; open: (p: 'about' | 'privacy') => void } = $props();

  // Credits for parts of the phone app the browser version does not have.
  const PHONE_ONLY = new Set(['PDF files']);
  let list: [string, string][] | null = $state(null);
  let failed = $state(false);
  credits().then((c) => (list = c.filter(([name]) => !PHONE_ONLY.has(name))), () => (failed = true));
</script>

<div class="about">
  <div class="tabs" role="tablist" aria-label="About">
    <button role="tab" aria-selected={page === 'about'} class:on={page === 'about'} onclick={() => open('about')}>Sources and credits</button>
    <button role="tab" aria-selected={page === 'privacy'} class:on={page === 'privacy'} onclick={() => open('privacy')}>Privacy</button>
  </div>

  {#if page === 'privacy'}
    <article>
      <h1>Privacy</h1>
      <p class="lead">Branded 4 Life Study Bible has no account, no ads and no tracking. Nothing about you is collected. Your notes, highlights, searches and anything you type in the Guide are never sent anywhere, unless you turn on sync, and then only in a locked form that nobody else can read.</p>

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

      <h2>What the site fetches</h2>
      <p>The words, notes, maps and pictures all come from this site, as you open them, and are kept by your browser so they open again with no connection. The site loads no fonts, scripts or pictures from other companies, and sets no cookies.</p>
      <p>When it opens, the app asks the site which country you are in, worked out from your internet address, only to know whether the King James Version may be shown there. The answer is kept in your browser and is not recorded.</p>

      <h2>Things the site asks other places for</h2>
      <ul>
        <li><strong>Recorded voices.</strong> When you choose a recorded voice to read aloud, this site's server fetches that chapter's recording from openbible.com or from the app's release files on GitHub and passes it to you. Those places see this site's server, not you.</li>
        <li><strong>Christian radio.</strong> The list of stations is fetched by this site's server from Radio Browser. When you play a station, your device connects to that station directly, so the station can see your internet address. Radio is not offered in the United Kingdom.</li>
        <li><strong>Group reading plans.</strong> A plan you share is saved on this site under a random link, with its title, passages and start date. Each device that ticks a day sends the plan and day with a random code made on that device, so the plan can show how many have read. If you choose to give a first name for a group, it is kept with that plan and shown to anyone with the link beside the days you finished; clear it to take it off. Anyone who has the link can see the plan.</li>
        <li><strong>Reading with a friend.</strong> Your highlights in the chapter you are on, the name you give and where you are reading pass through this site's server to the others in your room, locked on your device with a key made from the room code. The code stays in the link after the # sign, which browsers never send to a server, so the server cannot read what passes through. Nothing is kept once everyone has left.</li>
        <li><strong>Share links.</strong> Something you share by a branded4life.net/s/ link (a study, or an invitation to read together) is saved on this site under a random address, so anyone with the link can open it. Your device keeps a key that lets you change or delete it; only a scrambled form of that key is kept on the server. An invitation to read together holds only the chapter, never the room code.</li>
      </ul>

      <h2>The server</h2>
      <p>The site is served by Cloudflare. Like any web host, Cloudflare sees your internet address when your browser asks for a page; its own privacy policy covers what it keeps. The site's own request logs are turned off, and it keeps no record of who visits or what they read.</p>

      <h2>The verse box and the browser add-on</h2>
      <p>The verse of the day box that other websites can show is a page from this site in a frame: it sets no cookies and stores nothing. The browser add-on looks for Bible references only inside your own browser. When you point at one, it sends just that reference, such as "John 3:16", to this site to fetch the words, and keeps its on and off switches in your browser. Nothing about you or the page you are reading is sent or kept.</p>

      <h2>Anyone using it</h2>
      <p>There are no ads, accounts or chat, and nothing is collected from anyone, so the site can be used by people of any age.</p>

      <h2>Questions</h2>
      <p>Open an issue on <a href="https://github.com/GhostKrampus/Gecko-Bible/issues" rel="noopener">GitHub</a>. Issues are public, so leave private details out.</p>
      <p class="quiet">Last changed December 12, 2026, to describe reading with a friend, group names and share links.</p>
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
