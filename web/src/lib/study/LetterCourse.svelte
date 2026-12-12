<script lang="ts">
  import { t as tr } from '../i18n/index.svelte';
  // The letters course: one letter at a time, with its sound, traced by finger
  // over a faint copy, then a quick check of the name. Where the reader got to
  // is kept (kv `letters.<lang>`). Same steps as lib/study/letter_course.dart.
  import { onMount, untrack } from 'svelte';
  import { getValue, setValue } from '../user/store';
  import { saving } from '../user/status.svelte';
  import { canSpeak, say } from '../speech';
  import { coverage, choices, TRACED } from '../letters';

  type Letter = [string, string, string, string, string, string, string, string];
  let { letters, hebrew, back }: { letters: Letter[]; hebrew: boolean; back: () => void } = $props();

  const key = $derived(`letters.${hebrew ? 'hebrew' : 'greek'}`);
  let index = $state(0);
  let stage: 'trace' | 'check' | 'done' = $state('trace');
  let traced = $state(0);
  let picked: string | null = $state(null);
  $effect(() => {
    const k = key;
    const count = letters.length;
    untrack(() =>
      getValue<number>(k).then((n) => {
        if (typeof n === 'number' && n > 0) {
          index = Math.min(n, count - 1);
          if (n >= count) stage = 'done';
        }
      }),
    );
  });

  const letter = $derived(letters[index]);
  // Greek is traced in small letters, as the New Testament is printed.
  const shape = $derived(hebrew ? letter[0] : letter[1] || letter[0]);
  const lang = $derived(hebrew ? 'he' : 'el');
  const names = $derived(letters.map((l) => l[2]));

  let canvas: HTMLCanvasElement | undefined = $state();
  let drawing = false;
  let lastPoint: [number, number] | null = null;
  const SIZE = 280;

  function font() {
    return `${hebrew ? 200 : 210}px ${hebrew ? "'Noto Serif Hebrew'" : "'Spectral'"}, serif`;
  }
  function paintGuide() {
    const c = canvas?.getContext('2d');
    if (!c || !canvas) return;
    const ratio = canvas.width / SIZE;
    c.setTransform(1, 0, 0, 1, 0, 0);
    c.clearRect(0, 0, canvas.width, canvas.height);
    c.scale(ratio, ratio);
    c.fillStyle = getComputedStyle(canvas).getPropertyValue('--guide') || 'rgba(220,179,106,0.22)';
    c.font = font();
    c.textAlign = 'center';
    c.textBaseline = 'middle';
    c.fillText(shape, SIZE / 2, SIZE / 2 + 8);
  }
  // The letter's own pixels, drawn the same way in solid, to measure against.
  let letterAlpha: Uint8ClampedArray | null = null;
  let strokes: HTMLCanvasElement | null = null;
  function reset() {
    traced = 0;
    picked = null;
    if (!canvas) return;
    const ratio = Math.min(2, window.devicePixelRatio || 1);
    canvas.width = canvas.height = SIZE * ratio;
    paintGuide();
    const solid = document.createElement('canvas');
    solid.width = solid.height = SIZE;
    const s = solid.getContext('2d')!;
    s.font = font();
    s.textAlign = 'center';
    s.textBaseline = 'middle';
    s.fillText(shape, SIZE / 2, SIZE / 2 + 8);
    letterAlpha = s.getImageData(0, 0, SIZE, SIZE).data;
    strokes = document.createElement('canvas');
    strokes.width = strokes.height = SIZE;
  }
  $effect(() => {
    void shape;
    void canvas;
    if (stage === 'trace') document.fonts.load(font()).catch(() => {}).then(reset);
  });

  function point(e: PointerEvent): [number, number] {
    const r = canvas!.getBoundingClientRect();
    return [((e.clientX - r.left) / r.width) * SIZE, ((e.clientY - r.top) / r.height) * SIZE];
  }
  function line(from: [number, number], to: [number, number]) {
    for (const [c, width, colour] of [
      [canvas!.getContext('2d')!, 14, getComputedStyle(canvas!).getPropertyValue('--ink') || '#dcb36a'],
      [strokes!.getContext('2d')!, 26, '#000'],
    ] as const) {
      c.strokeStyle = colour;
      c.lineWidth = width;
      c.lineCap = c.lineJoin = 'round';
      c.beginPath();
      c.moveTo(...from);
      c.lineTo(...to);
      c.stroke();
    }
  }
  function down(e: PointerEvent) {
    if (!strokes) return;
    drawing = true;
    canvas!.setPointerCapture(e.pointerId);
    lastPoint = point(e);
    line(lastPoint, lastPoint);
  }
  function move(e: PointerEvent) {
    if (!drawing || !lastPoint) return;
    const p = point(e);
    line(lastPoint, p);
    lastPoint = p;
  }
  function up() {
    if (!drawing) return;
    drawing = false;
    lastPoint = null;
    if (letterAlpha && strokes) traced = coverage(letterAlpha, strokes.getContext('2d')!.getImageData(0, 0, SIZE, SIZE).data, 4);
  }

  function hear() {
    void say(letter[0], lang, 0.8).then(() => say(letter[5], lang, 0.8));
  }
  function check() {
    stage = 'check';
    picked = null;
  }
  async function next() {
    const n = index + 1;
    await saving(setValue(key, n));
    if (n >= letters.length) {
      stage = 'done';
      return;
    }
    index = n;
    stage = 'trace';
  }
  async function again() {
    index = 0;
    stage = 'trace';
    await saving(setValue(key, 0));
  }
  onMount(() => () => {
    drawing = false;
  });
</script>

<button class="back" onclick={back}>‹ {tr('Learn Hebrew and Greek')}</button>
<h1>{hebrew ? tr('Hebrew letters, one at a time') : tr('Greek letters, one at a time')}</h1>
{#if stage === 'done'}
  <p class="intro">{tr('You have met all {n} letters. Practise the words next, or go through the letters again.', { n: letters.length })}</p>
  <div class="chips"><button class="on" onclick={back}>{tr('Done')}</button><button onclick={again}>{tr('Start again')}</button></div>
{:else}
  <p class="quiet">{tr('Letter {n} of {all}', { n: index + 1, all: letters.length })}</p>
  <div class="bar" aria-hidden="true"><span style="width: {(index / letters.length) * 100}%"></span></div>
  {#if stage === 'trace'}
    <div class="about">
      <p class="mark" lang={lang}>{letter[0]}{#if letter[1] && !hebrew}&nbsp;{letter[1]}{/if}</p>
      <div>
        <p class="name">{letter[2]}</p>
        <p class="quiet">{letter[3]}</p>
        {#if letter[1] && hebrew}<p class="quiet">{tr('At the end of a word it is written')} <span lang="he" class="he">{letter[1]}</span>.</p>{/if}
        <p class="ex"><span lang={lang} class:he={hebrew}>{letter[5]}</span> <i>{letter[6]}</i> · {letter[7]}</p>
        {#if canSpeak}<button class="link" onclick={hear}>{tr('Hear it')}</button>{/if}
      </div>
    </div>
    <p class="quiet">{hebrew ? tr('Trace the letter with your finger. Hebrew letters are written from the top, right to left.') : tr('Trace the letter with your finger.')}</p>
    <canvas
      bind:this={canvas}
      class="trace"
      class:good={traced >= TRACED}
      aria-label={tr('Trace the letter {name}', { name: letter[2] })}
      onpointerdown={down}
      onpointermove={move}
      onpointerup={up}
      onpointercancel={up}
    ></canvas>
    <div class="chips two">
      <button onclick={reset}>{tr('Clear')}</button>
      <button class="on" onclick={check}>{traced >= TRACED ? tr('Well traced. Next') : tr('Next')}</button>
    </div>
  {:else}
    <p class="intro">{tr('Which letter is this?')}</p>
    <p class="mark big" lang={lang}>{shape}</p>
    <div class="answers">
      {#each choices(names, index) as name (name)}
        <button
          class:right={picked !== null && name === letter[2]}
          class:wrong={picked === name && name !== letter[2]}
          disabled={picked !== null}
          onclick={() => (picked = name)}>{name}</button
        >
      {/each}
    </div>
    {#if picked !== null}
      <p class="quiet" role="status">{picked === letter[2] ? tr('Right.') : tr('It is {name}.', { name: letter[2] })}</p>
      <div class="chips"><button class="on wide" onclick={next}>{index + 1 >= letters.length ? tr('Finish') : tr('Next letter')}</button></div>
    {/if}
  {/if}
{/if}

<style>
  .bar { height: 3px; border-radius: 3px; background: var(--line); overflow: hidden; margin: var(--space-2) 0 var(--space-4); }
  .bar span { display: block; height: 100%; background: var(--accent); transition: width var(--dur-calm) var(--ease-out); }
  .about { display: flex; gap: var(--space-4); align-items: center; }
  .about p { margin: 0 0 var(--space-1); }
  .mark { font-size: 3.4rem; line-height: 1.1; margin: 0; color: var(--accent); font-family: 'Noto Serif Hebrew', var(--reading-font); }
  .mark.big { font-size: 5rem; text-align: center; margin: var(--space-3) 0; }
  .name { font-size: 1.3rem; font-weight: 600; }
  .he { font-family: 'Noto Serif Hebrew', serif; }
  .ex { font-size: 0.92rem; }
  .trace { --guide: color-mix(in srgb, var(--accent) 24%, transparent); --ink: var(--accent); display: block; width: min(100%, 280px); aspect-ratio: 1; margin: var(--space-2) auto var(--space-3); border: 1px solid var(--line); border-radius: 24px; background: var(--surface); touch-action: none; cursor: crosshair; transition: border-color var(--dur-quick); }
  .trace.good { border-color: var(--accent); }
  .answers { display: grid; grid-template-columns: 1fr 1fr; gap: var(--space-2); }
  .answers button { min-height: 52px; border-radius: 999px; border: 1px solid var(--line); background: var(--surface); color: var(--text); font: inherit; cursor: pointer; }
  .answers .right { border-color: var(--accent); color: var(--accent); }
  .answers .wrong { opacity: 0.5; text-decoration: line-through; }
  .chips .wide { flex: 1; min-height: 52px; }
  .two button { flex: 1; min-height: 52px; }
</style>
