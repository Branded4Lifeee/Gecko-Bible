<script lang="ts">
  // A sheet that rises from the bottom on phones and sits centred on wide
  // screens. Built on <dialog>, so focus, Escape and the screen reader work.
  import type { Snippet } from 'svelte';

  let { open = $bindable(false), label, docked = false, children }: { open: boolean; label: string; docked?: boolean; children: Snippet } = $props();
  // On a wide screen a docked sheet sits beside the text instead of over it, so the
  // reader can keep reading and pick another verse while it is open.
  const wide = () => docked && typeof matchMedia !== 'undefined' && matchMedia('(min-width: 1200px)').matches;
  let desk = $state(false);
  let dialog: HTMLDialogElement;

  $effect(() => {
    if (open && !dialog.open) {
      desk = wide();
      // Moved out of the page so that its fixed place is the window's, whatever the text around it does.
      if (desk) {
        document.body.appendChild(dialog);
        dialog.show();
      }
      else dialog.showModal();
    } else if (!open && dialog.open) dialog.close();
    document.documentElement.toggleAttribute('data-desk', open && desk);
    return () => document.documentElement.removeAttribute('data-desk');
  });
</script>

<dialog
  class:desk
  bind:this={dialog}
  onkeydown={(e) => e.key === 'Escape' && desk && (open = false)}
  aria-label={label}
  onclose={() => (open = false)}
  onclick={(e) => {
    if (e.target === dialog) open = false;
  }}
>
  <div class="body">
    <div class="grip" aria-hidden="true"></div>
    {@render children()}
  </div>
</dialog>

<style>
  dialog {
    padding: 0;
    border: none;
    background: transparent;
    color: var(--text);
    max-width: min(640px, 100vw);
    width: 100%;
    max-height: 88dvh;
    margin: auto auto 0;
    overflow: visible;
  }
  @media (min-width: 720px) {
    dialog {
      margin: auto;
    }
  }
  dialog::backdrop {
    background: rgb(0 0 0 / 0.45);
    backdrop-filter: blur(3px);
    animation: fade var(--dur-calm) var(--ease-out);
  }
  .body {
    background: var(--raised);
    border: 1px solid var(--line);
    border-bottom: none;
    border-radius: 22px 22px 0 0;
    padding: var(--space-3) var(--space-5) max(var(--space-5), env(safe-area-inset-bottom));
    max-height: 88dvh;
    overflow-y: auto;
    overscroll-behavior: contain;
    animation: rise-sheet var(--dur-calm) var(--ease-spring);
  }
  @media (min-width: 720px) {
    .body {
      border-radius: 22px;
      border-bottom: 1px solid var(--line);
    }
  }
  dialog.desk {
    position: fixed;
    inset: 64px 0 0 auto;
    margin: 0;
    width: 480px;
    max-width: 480px;
    max-height: none;
    z-index: 30;
  }
  dialog.desk .body {
    height: 100%;
    max-height: none;
    border-radius: 0;
    border-bottom: 1px solid var(--line);
    animation: none;
  }
  dialog.desk .grip {
    display: none;
  }
  .grip {
    width: 40px;
    height: 4px;
    border-radius: 2px;
    background: var(--line);
    margin: 0 auto var(--space-4);
  }
  @keyframes rise-sheet {
    from {
      transform: translateY(40%);
      opacity: 0;
    }
  }
  @keyframes fade {
    from {
      opacity: 0;
    }
  }
</style>
