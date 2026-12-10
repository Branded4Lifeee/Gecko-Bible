<script lang="ts">
  import Aurora from './lib/Aurora.svelte';
  import { themes, themeNames, isThemeName, type ThemeName } from './lib/themes';

  const saved = document.documentElement.dataset.theme;
  let theme: ThemeName = $state(isThemeName(saved) ? saved : 'dark');
  let showOriginal = $state(true);
  const t = $derived(themes[theme]);

  $effect(() => {
    const root = document.documentElement;
    root.dataset.theme = theme;
    for (const [k, v] of Object.entries(t)) {
      if (typeof v === 'string' && k !== 'label') root.style.setProperty(`--${k === 'headingFont' ? 'heading-font' : k}`, v);
    }
    root.style.colorScheme = t.dark ? 'dark' : 'light';
    document.querySelector('meta[name="theme-color"]')?.setAttribute('content', t.base);
    try {
      localStorage.setItem('b4l.theme', theme);
    } catch {}
  });
</script>

<Aurora base={t.base} glow={t.glow} />

<main>
  <header class="rise" style="--d: 0ms">
    <img src="/brand/mark.webp" alt="" width="88" height="88" />
    <h1>Branded 4 Life</h1>
    <p class="sub">Study Bible, in your browser</p>
  </header>

  <article class="page rise" style="--d: 120ms" aria-label="Genesis 1:1">
    <p class="heading">The Creation</p>
    <p class="verse" lang="en">
      <sup>1</sup>In the beginning God created the heavens and the earth.
    </p>
    {#if showOriginal}
      <p class="original" lang="he" dir="rtl">בְּרֵאשִׁ֖ית בָּרָ֣א אֱלֹהִ֑ים אֵ֥ת הַשָּׁמַ֖יִם וְאֵ֥ת הָאָֽרֶץ׃</p>
    {/if}
    <p class="ref">Genesis 1:1</p>
  </article>

  <section class="controls rise" style="--d: 240ms" aria-label="Look">
    <div class="chips" role="radiogroup" aria-label="Look">
      {#each themeNames as name}
        <button
          role="radio"
          aria-checked={theme === name}
          class:on={theme === name}
          onclick={() => (theme = name)}
          style="--swatch: {themes[name].base}; --swatch-glow: {themes[name].glow}"
        >
          <span class="swatch" aria-hidden="true"></span>{themes[name].label}
        </button>
      {/each}
    </div>
    <label class="toggle">
      <input type="checkbox" bind:checked={showOriginal} />
      Hebrew and Greek underneath
    </label>
  </section>

  <p class="note rise" style="--d: 360ms">
    Being built. All 232 books, the study panel, plans and your notes are on the way.
    Everything you save will stay on your device.
  </p>
</main>

<style>
  main {
    max-width: 640px;
    margin: 0 auto;
    padding: max(var(--space-7), env(safe-area-inset-top)) var(--space-5) var(--space-7);
    display: grid;
    gap: var(--space-6);
  }

  header {
    text-align: center;
  }
  header img {
    filter: drop-shadow(0 6px 24px color-mix(in srgb, var(--glow) 45%, transparent));
  }
  h1 {
    font-family: var(--heading-font), serif;
    font-weight: 600;
    font-size: clamp(2.2rem, 7vw, 3.2rem);
    letter-spacing: -0.01em;
    margin: var(--space-3) 0 0;
    line-height: 1.1;
  }
  .sub {
    margin: var(--space-1) 0 0;
    color: var(--muted);
  }

  .page {
    background: color-mix(in srgb, var(--raised) 78%, transparent);
    backdrop-filter: blur(14px);
    -webkit-backdrop-filter: blur(14px);
    border: 1px solid var(--line);
    border-radius: var(--radius);
    padding: var(--space-5) var(--space-5) var(--space-4);
    box-shadow: 0 24px 60px -30px rgb(0 0 0 / 0.5);
  }
  .heading {
    margin: 0 0 var(--space-2);
    font-family: var(--heading-font), serif;
    font-weight: 600;
    color: var(--accent);
    font-size: 0.95rem;
  }
  .verse {
    font-family: var(--reading-font);
    font-size: 1.3rem;
    line-height: 1.6;
    margin: 0;
  }
  .verse sup {
    color: var(--accent);
    font-size: 0.6em;
    margin-right: 0.3em;
  }
  .original {
    font-family: 'Noto Serif Hebrew', serif;
    font-size: 1.35rem;
    line-height: 1.9;
    color: var(--muted);
    margin: var(--space-2) 0 0;
    animation: fade var(--dur-calm) var(--ease-out);
  }
  .ref {
    margin: var(--space-3) 0 0;
    font-size: 0.85rem;
    color: var(--muted);
    text-align: right;
  }

  .controls {
    display: grid;
    gap: var(--space-4);
    justify-items: center;
  }
  .chips {
    display: flex;
    flex-wrap: wrap;
    gap: var(--space-2);
    justify-content: center;
  }
  .chips button {
    min-height: 44px;
    display: inline-flex;
    align-items: center;
    gap: var(--space-2);
    padding: 0 var(--space-4);
    border-radius: 999px;
    border: 1px solid var(--line);
    background: color-mix(in srgb, var(--raised) 70%, transparent);
    color: var(--text);
    font: inherit;
    cursor: pointer;
    transition: transform var(--dur-quick) var(--ease-spring), border-color var(--dur-quick);
  }
  .chips button:active {
    transform: scale(0.94);
  }
  .chips button.on {
    border-color: var(--accent);
  }
  .swatch {
    width: 16px;
    height: 16px;
    border-radius: 50%;
    background: radial-gradient(circle at 30% 30%, var(--swatch-glow), var(--swatch) 70%);
    border: 1px solid var(--line);
  }
  .toggle {
    display: inline-flex;
    align-items: center;
    gap: var(--space-2);
    min-height: 44px;
    color: var(--muted);
    cursor: pointer;
  }
  .toggle input {
    width: 20px;
    height: 20px;
    accent-color: var(--accent);
  }

  .note {
    text-align: center;
    color: var(--muted);
    font-size: 0.95rem;
    margin: 0;
  }

  .rise {
    animation: rise var(--dur-calm) var(--ease-out) both;
    animation-delay: var(--d);
  }
  @keyframes rise {
    from {
      opacity: 0;
      transform: translateY(14px);
    }
  }
  @keyframes fade {
    from {
      opacity: 0;
    }
  }
</style>
