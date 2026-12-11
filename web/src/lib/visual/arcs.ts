// Every cross-reference, read from data/arcs.bin.gz (tool/make_arcs.py), and the
// drawing of them all as arcs over one line from Genesis to Revelation. A port
// of lib/connect/arc_data.dart. No page access here, so it runs in a worker.

export const ARC_KINDS = [
  { title: 'Old Testament to Old Testament', color: 0xe6bd62 },
  { title: 'New Testament to New Testament', color: 0x72aeff },
  { title: 'Old Testament to New Testament', color: 0xff8fa8 },
  { title: 'Apocrypha, either end', color: 0x5fdcae },
] as const;

export const ARC_BACKGROUND = 0x0b1330;
const HEIGHT_OF_HALF_SPAN = 0.6;

export interface ArcBook {
  code: string;
  name: string;
  section: string;
  /** Where the book begins on the line, counted in verses. */
  start: number;
  count: number;
  chapters: number[];
}

export interface ArcData {
  books: ArcBook[];
  verses: number;
  from: Uint16Array;
  to: Uint16Array;
  weight: Uint8Array;
  bookOf: Uint8Array;
  kinds: Uint8Array;
}

export async function unpack(bytes: Uint8Array): Promise<Uint8Array> {
  if (bytes[0] === 0x1f && bytes[1] === 0x8b) {
    return new Uint8Array(await new Response(new Blob([bytes as BlobPart]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer());
  }
  return bytes;
}

export function parseArcs(bytes: Uint8Array): ArcData {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  if (new TextDecoder().decode(bytes.subarray(0, 4)) !== 'GBA1') throw new Error('Not a link file');
  const headerLength = view.getUint32(4, true);
  const header = JSON.parse(new TextDecoder().decode(bytes.subarray(8, 8 + headerLength))) as {
    links: number;
    verses: number;
    books: [string, string, string, number, number, number[]][];
  };
  const count = header.links;
  const at = 8 + headerLength;
  const shorts = (offset: number) => {
    const list = new Uint16Array(count);
    for (let i = 0; i < count; i++) list[i] = view.getUint16(offset + 2 * i, true);
    return list;
  };
  const books = header.books.map(([code, name, section, start, n, chapters]) => ({ code, name, section, start, count: n, chapters }));
  const from = shorts(at);
  const to = shorts(at + 2 * count);
  const weight = bytes.slice(at + 4 * count, at + 5 * count);
  const bookOf = new Uint8Array(header.verses);
  books.forEach((b, i) => bookOf.fill(i, b.start, b.start + b.count));
  const side = (place: number) => {
    const s = books[bookOf[place]].section;
    return s === 'Old Testament' ? 0 : s === 'New Testament' ? 1 : 2;
  };
  const kinds = new Uint8Array(count);
  for (let i = 0; i < count; i++) {
    const a = side(from[i]);
    const b = side(to[i]);
    kinds[i] = a === 2 || b === 2 ? 3 : a !== b ? 2 : a === 0 ? 0 : 1;
  }
  return { books, verses: header.verses, from, to, weight, bookOf, kinds };
}

export function kindCounts(d: ArcData): number[] {
  const counts = [0, 0, 0, 0];
  for (const k of d.kinds) counts[k]++;
  return counts;
}

/** For one book: how many links begin or end in it, and with how many of them each book is at the other end. */
export function partners(d: ArcData, book: number): { total: number; others: number[] } {
  const others = new Array<number>(d.books.length).fill(0);
  let total = 0;
  for (let i = 0; i < d.from.length; i++) {
    const a = d.bookOf[d.from[i]];
    const b = d.bookOf[d.to[i]];
    if (a === book) {
      others[b]++;
      total++;
    } else if (b === book) {
      others[a]++;
      total++;
    }
  }
  return { total, others };
}

/**
 * Draws every link as an arc over the baseline, longer links higher, and
 * returns RGBA pixels. Where arcs overlap they build up, so crowded places glow.
 * With a highlight (a book's index) the links touching that book stand out.
 */
export function drawArcs(d: ArcData, width: number, height: number, highlight = -1): Uint8ClampedArray {
  const base = height - 4;
  const scale = width / d.verses;
  const density = ARC_KINDS.map(() => new Uint32Array(width * height));
  const step = 1.3;
  for (let i = 0; i < d.from.length; i++) {
    const a = d.from[i];
    const b = d.to[i];
    let w = d.weight[i];
    if (highlight >= 0 && d.bookOf[a] !== highlight && d.bookOf[b] !== highlight) w = (w >> 3) + 1;
    const cells = density[d.kinds[i]];
    const xa = (a + 0.5) * scale;
    const xb = (b + 0.5) * scale;
    const r = (xb - xa) / 2;
    if (r < 0.75) {
      cells[(base - 1) * width + Math.trunc(xa)] += w;
      continue;
    }
    const centre = xa + r;
    const high = r * HEIGHT_OF_HALF_SPAN;
    const turn = step / r;
    const cd = Math.cos(turn);
    const sd = Math.sin(turn);
    let c = -1;
    let s = 0;
    const steps = Math.ceil(Math.PI / turn);
    for (let n = 0; n <= steps; n++) {
      cells[(base - Math.trunc(high * s)) * width + Math.trunc(centre + r * c)] += w;
      const next = c * cd + s * sd;
      s = s * cd - c * sd;
      c = next;
    }
  }
  const pixels = new Uint8ClampedArray(width * height * 4);
  const back = [(ARC_BACKGROUND >> 16) & 255, (ARC_BACKGROUND >> 8) & 255, ARC_BACKGROUND & 255];
  const tint = ARC_KINDS.map((k) => [(k.color >> 16) & 255, (k.color >> 8) & 255, k.color & 255]);
  const total = new Uint32Array(width * height);
  const sample: number[] = [];
  for (let p = 0; p < width * height; p++) {
    let sum = 0;
    for (const cells of density) sum += cells[p];
    total[p] = sum;
    if (sum > 0 && p % 5 === 0) sample.push(sum);
  }
  sample.sort((x, y) => x - y);
  const top = sample.length ? sample[Math.trunc(sample.length * 0.985)] + 1 : 1;
  for (let p = 0; p < width * height; p++) {
    const sum = total[p];
    const o = p * 4;
    pixels[o + 3] = 255;
    if (sum === 0) {
      pixels[o] = back[0];
      pixels[o + 1] = back[1];
      pixels[o + 2] = back[2];
      continue;
    }
    const level = Math.min(1, Math.pow(sum / top, 0.5)) * 0.97 + 0.03;
    let red = 0;
    let green = 0;
    let blue = 0;
    for (let k = 0; k < tint.length; k++) {
      const share = density[k][p] / sum;
      red += tint[k][0] * share;
      green += tint[k][1] * share;
      blue += tint[k][2] * share;
    }
    pixels[o] = back[0] + (red - back[0]) * level;
    pixels[o + 1] = back[1] + (green - back[1]) * level;
    pixels[o + 2] = back[2] + (blue - back[2]) * level;
  }
  return pixels;
}
