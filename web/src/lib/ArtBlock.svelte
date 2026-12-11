<script lang="ts">
  import type { Engraving } from './data';
  import { at } from './base';
  let { art }: { art: Engraving } = $props();
  let big: HTMLDialogElement;
  // The sharp copy (the app's "Get the sharp copy"), served by the site when it has it.
  const sharp = $derived(at(`data/pictures/art/${String(art.n).padStart(3, '0')}.webp`));
  let failed = $state(false);
</script>

<figure class="art">
  <button onclick={() => big.showModal()} aria-label="See “{art.title}” whole">
    <img src={at(`data/${art.image}`)} alt="" loading="lazy" decoding="async" />
  </button>
  <figcaption>
    <span class="title">{art.title}</span>
    <span class="by">{art.passage} · Engraving by Gustave Doré</span>
  </figcaption>
</figure>

<dialog bind:this={big} aria-label={art.title} onclick={() => big.close()}>
  <img src={failed ? at(`data/${art.image}`) : sharp} alt={art.title} onerror={() => (failed = true)} />
  <p>{art.title} <span>{art.passage} · Gustave Doré</span></p>
</dialog>

<style>
  .art {
    margin: var(--space-6) 0 var(--space-5);
    display: grid;
    grid-template-columns: 96px 1fr;
    gap: var(--space-4);
    align-items: center;
  }
  .art button {
    padding: 0;
    border: none;
    background: none;
    cursor: zoom-in;
    border-radius: 10px;
    overflow: hidden;
    aspect-ratio: 4 / 5;
    box-shadow: 0 10px 30px -12px rgb(0 0 0 / 0.6);
    transition: transform var(--dur-quick) var(--ease-spring);
  }
  .art button:active {
    transform: scale(0.96) rotate(-1deg);
  }
  .art img {
    width: 100%;
    height: 100%;
    object-fit: cover;
    display: block;
    filter: sepia(0.25) contrast(1.05);
  }
  figcaption {
    display: grid;
    gap: var(--space-1);
  }
  .title {
    font-family: var(--heading-font), serif;
    font-weight: 600;
    font-size: 1.05rem;
  }
  .by {
    color: var(--muted);
    font-size: 0.85rem;
  }
  dialog {
    border: none;
    padding: var(--space-4);
    background: transparent;
    max-width: min(720px, 96vw);
    max-height: 96dvh;
    cursor: zoom-out;
    color: #f4f0e4;
    text-align: center;
  }
  dialog::backdrop {
    background: rgb(0 0 0 / 0.85);
    backdrop-filter: blur(6px);
  }
  dialog img {
    max-width: 100%;
    max-height: 82dvh;
    border-radius: 8px;
    animation: grow var(--dur-calm) var(--ease-spring);
  }
  dialog p {
    margin: var(--space-3) 0 0;
    font-family: Spectral, serif;
  }
  dialog span {
    display: block;
    color: #a7b1d3;
    font-size: 0.85rem;
  }
  @keyframes grow {
    from {
      transform: scale(0.8);
      opacity: 0;
    }
  }
</style>
