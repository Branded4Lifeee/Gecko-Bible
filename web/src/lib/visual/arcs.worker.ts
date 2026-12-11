// Reads and draws the arcs away from the page, so scrolling stays smooth.
import { drawArcs, parseArcs, unpack, type ArcData } from './arcs';

let data: ArcData | null = null;

self.onmessage = async (e: MessageEvent<{ kind: 'load'; url: string } | { kind: 'draw'; width: number; height: number; highlight: number; turn: number }>) => {
  const m = e.data;
  try {
    if (m.kind === 'load') {
      const r = await fetch(m.url);
      if (!r.ok) throw new Error(`arcs: ${r.status}`);
      data = parseArcs(await unpack(new Uint8Array(await r.arrayBuffer())));
      // The page keeps its own copy for the book strip and the counts.
      postMessage({ kind: 'loaded', data });
    } else if (data) {
      const pixels = drawArcs(data, m.width, m.height, m.highlight);
      (postMessage as (msg: unknown, transfer: Transferable[]) => void)({ kind: 'drawn', pixels, width: m.width, height: m.height, turn: m.turn }, [pixels.buffer]);
    }
  } catch (err) {
    postMessage({ kind: 'failed', message: String(err) });
  }
};
