<script lang="ts">
  // Christian radio (lib/radio/radio_screen.dart). The list of stations comes from
  // this site's server; the sound comes straight from the station chosen.
  import { at } from '../base';
  type Station = { id: string; name: string; url: string; tags: string[]; country: string; bitrate: number; votes: number };
  const KINDS: [string, string][] = [['christian', 'All Christian'], ['gospel', 'Gospel'], ['worship', 'Worship'], ['praise', 'Praise'], ['hymn', 'Hymns'], ['ccm', 'Contemporary'], ['holy hip', 'Holy hip hop']];

  let kind = $state('christian');
  let stations: Station[] = $state([]);
  let loading = $state(true);
  let problem = $state('');
  let find = $state('');
  let playing: Station | null = $state(null);
  let state_: 'loading' | 'playing' | 'failed' | '' = $state('');
  let audio: HTMLAudioElement | undefined;
  const now = () => playing as Station | null;

  $effect(() => {
    const k = kind;
    loading = true;
    problem = '';
    fetch(at(`api/radio?tag=${encodeURIComponent(k)}`))
      .then(async (r) => {
        const body = (await r.json().catch(() => null)) as { stations?: Station[]; error?: string } | null;
        if (!r.ok || !body?.stations) throw new Error(body?.error ?? 'The stations could not be loaded.');
        stations = body.stations;
      })
      .catch((e) => {
        stations = [];
        problem = e instanceof Error ? e.message : 'The stations could not be loaded.';
      })
      .finally(() => (loading = false));
  });

  const shown = $derived(find.trim() ? stations.filter((s) => (s.name + ' ' + s.tags.join(' ')).toLowerCase().includes(find.trim().toLowerCase())) : stations);

  function play(s: Station) {
    stop();
    playing = s;
    state_ = 'loading';
    audio = new Audio(s.url);
    audio.addEventListener('playing', () => (state_ = 'playing'));
    audio.addEventListener('error', () => (state_ = 'failed'));
    audio.play().catch(() => (state_ = 'failed'));
  }
  function stop() {
    audio?.pause();
    audio = undefined;
    playing = null;
    state_ = '';
  }
  $effect(() => stop);
</script>

<div class="pg">
  <h1>Christian radio</h1>
  <p class="intro">Stations from Radio Browser, a free directory run by volunteers. The sound comes straight from the station you choose, so that station can see that you are listening.</p>
  <a class="row" href="https://listen.klove.com/" target="_blank" rel="noopener noreferrer"><strong>K-LOVE ↗</strong><span>Opens K-LOVE's own player in a new tab</span></a>
  <div class="chips" role="group" aria-label="Kind of station">
    {#each KINDS as [k, label]}<button aria-pressed={kind === k} onclick={() => (kind = k)}>{label}</button>{/each}
  </div>
  <input class="search" type="search" placeholder="Find a station" aria-label="Find a station" bind:value={find} />
  {#if loading}
    <p class="quiet">Looking for stations…</p>
  {:else if problem}
    <p class="quiet" role="alert">{problem}</p>
  {:else}
    {#each shown.slice(0, 120) as s, i (s.id)}
      <button class="row" style="--i: {i}" aria-pressed={now()?.id === s.id} onclick={() => (now()?.id === s.id ? stop() : play(s))}>
        <strong>{now()?.id === s.id ? (state_ === 'playing' ? '❚❚ ' : '… ') : '▶ '}{s.name}</strong>
        <span>{[s.tags.slice(0, 3).join(', '), s.country, s.bitrate ? `${s.bitrate} kbps` : ''].filter(Boolean).join(' · ')}</span>
      </button>
    {/each}
    {#if !shown.length}<p class="quiet">No stations match.</p>{/if}
  {/if}
  {#if now()}
    <div class="now" role="status">
      <strong>{now()?.name}</strong>
      <span>{state_ === 'failed' ? 'This station did not play. Try another.' : state_ === 'playing' ? 'Playing' : 'Connecting…'}</span>
      <button onclick={stop}>Stop</button>
    </div>
  {/if}
</div>

<style>
  a.row { text-decoration: none; }
  .now { position: fixed; left: 50%; bottom: 96px; translate: -50% 0; width: min(92vw, 520px); display: grid; grid-template-columns: 1fr auto; gap: 2px var(--space-3); padding: var(--space-3) var(--space-4); border-radius: var(--radius); background: var(--raised); border: 1px solid var(--line); z-index: 20; }
  .now span { color: var(--muted); grid-column: 1; }
  .now button { grid-row: 1 / 3; grid-column: 2; min-height: 44px; padding: 0 var(--space-4); border-radius: 999px; border: 1px solid var(--line); background: none; color: var(--text); font: inherit; cursor: pointer; }
</style>
