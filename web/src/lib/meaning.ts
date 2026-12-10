// Finds verses whose meaning is close to a few words, without the words being
// the same. A port of lib/data/meaning.dart: everything is read from
// meaning.bin (made by tool/build_meaning.py) and worked out in the browser;
// nothing typed leaves it.
//
// A word is split into pieces, each piece has a list of numbers, and a phrase
// is the average of its pieces. Each verse had its average worked out when the
// file was made, so a search is one pass over them.
import { at } from './base';

export interface MeaningHit {
  book: number;
  chapter: number;
  verse: number;
  score: number;
}

/** Paragraphs worked out ahead of a search, one phrase each. */
export interface MeaningDocs {
  vectors: Int8Array;
  /** What each phrase was multiplied by; 0 where it has no known word. */
  weights: Float64Array;
}

const PLACE_SIZE = 5;
const LONGEST_WORD = 100;

export class MeaningIndex {
  readonly verses: number;
  private constructor(
    readonly dims: number,
    readonly scale: number,
    private readonly vocabulary: Map<string, number>,
    private readonly pieces: Int8Array,
    private readonly places: Uint8Array,
    private readonly vectors: Int8Array,
  ) {
    this.verses = Math.floor(places.length / PLACE_SIZE);
  }

  static read(bytes: Uint8Array): MeaningIndex {
    const head = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
    if (bytes.length < 32 || new TextDecoder().decode(bytes.subarray(0, 4)) !== 'GMNG') throw new Error('Not a meaning file');
    const version = head.getUint32(4, true);
    const dims = head.getUint32(8, true);
    const tokens = head.getUint32(12, true);
    const verses = head.getUint32(16, true);
    const vocabBytes = head.getUint32(20, true);
    const scale = head.getFloat32(24, true);
    if (version !== 1 || dims === 0 || dims > 512) throw new Error('A meaning file this version cannot read');
    let at = 28;
    const words = new TextDecoder().decode(bytes.subarray(at, at + vocabBytes)).split('\n');
    at += vocabBytes;
    if (words.length !== tokens) throw new Error('Damaged meaning file');
    const pieces = new Int8Array(bytes.buffer, bytes.byteOffset + at, tokens * dims);
    at += tokens * dims;
    const places = new Uint8Array(bytes.buffer, bytes.byteOffset + at, verses * PLACE_SIZE);
    at += verses * PLACE_SIZE;
    const vectors = new Int8Array(bytes.buffer, bytes.byteOffset + at, verses * dims);
    return new MeaningIndex(dims, scale, new Map(words.map((w, i) => [w, i])), pieces, places, vectors);
  }

  /**
   * The ids of the word pieces of [text], as the model cuts it up: lower case,
   * accents dropped, punctuation on its own. A word with no pieces in the list
   * is left out.
   */
  pieceIds(text: string): number[] {
    const ids: number[] = [];
    for (const word of words(text)) {
      const found = this.cut(word);
      if (found) ids.push(...found);
    }
    return ids;
  }

  private cut(word: number[]): number[] | null {
    if (word.length > LONGEST_WORD) return null;
    const found: number[] = [];
    let start = 0;
    while (start < word.length) {
      let end = word.length;
      let id: number | undefined;
      while (start < end) {
        const piece = String.fromCodePoint(...word.slice(start, end));
        id = this.vocabulary.get(start > 0 ? `##${piece}` : piece);
        if (id !== undefined) break;
        end--;
      }
      if (id === undefined) return null;
      found.push(id);
      start = end;
    }
    return found;
  }

  /**
   * [text] as a phrase: the average of its word pieces, made a length of one
   * and kept as small whole numbers so that comparing is quick, with the number
   * it was multiplied by. Null where no word of it is known.
   */
  private phrase(text: string): [Int32Array, number] | null {
    const ids = this.pieceIds(text);
    if (!ids.length) return null;
    const dims = this.dims;
    const sum = new Float64Array(dims);
    for (const id of ids) {
      const from = id * dims;
      for (let d = 0; d < dims; d++) sum[d] += this.pieces[from + d];
    }
    let length = 0;
    for (const v of sum) length += v * v;
    if (length === 0) return null;
    const unit = 1 / Math.sqrt(length);
    let biggest = 0;
    for (const v of sum) biggest = Math.max(biggest, Math.abs(v * unit));
    const weight = 127 / biggest;
    const phrase = new Int32Array(dims);
    // Dart's round() goes away from zero at a half; Math.round goes up.
    for (let d = 0; d < dims; d++) {
      const x = sum[d] * unit * weight;
      phrase[d] = Math.sign(x) * Math.round(Math.abs(x));
    }
    return [phrase, weight];
  }

  /** Works out the phrase of each of [texts], to be searched with [rankDocs]. */
  embedAll(texts: string[]): MeaningDocs {
    const dims = this.dims;
    const docs = { vectors: new Int8Array(texts.length * dims), weights: new Float64Array(texts.length) };
    texts.forEach((t, row) => {
      const made = this.phrase(t);
      if (!made) return;
      docs.weights[row] = made[1];
      docs.vectors.set(made[0], row * dims);
    });
    return docs;
  }

  /** The rows of [docs] closest in meaning to [query] as [row, closeness], closest first, only those closer than [least]. */
  rankDocs(query: string, docs: MeaningDocs, limit = 5, least = 0.45): [number, number][] {
    const made = this.phrase(query);
    if (!made) return [];
    const [phrase, weight] = made;
    const dims = this.dims;
    const found: [number, number][] = [];
    for (let row = 0; row < docs.weights.length; row++) {
      if (docs.weights[row] === 0) continue;
      let dot = 0;
      for (let d = 0; d < dims; d++) dot += phrase[d] * docs.vectors[row * dims + d];
      const score = dot / (weight * docs.weights[row]);
      if (score >= least) found.push([row, score]);
    }
    found.sort((a, b) => b[1] - a[1]);
    return found.slice(0, limit);
  }

  /**
   * The verses closest in meaning to [query], closest first. [allow] says which
   * books may be used. Only verses closer than [least] are returned, so a
   * phrase that means nothing here finds nothing.
   */
  find(query: string, limit = 12, allow?: ((book: number) => boolean) | null, least = 0.45): MeaningHit[] {
    const made = this.phrase(query);
    if (!made) return [];
    const [phrase, weight] = made;
    const dims = this.dims;
    // A stored verse is a length of `scale`; the phrase is `weight` times one.
    const cosine = 1 / (this.scale * weight);
    const places = this.places;
    const vectors = this.vectors;
    const best: [number, number][] = [];
    let floor = least;
    for (let row = 0; row < this.verses; row++) {
      if (allow && !allow(places[row * PLACE_SIZE])) continue;
      let dot = 0;
      const from = row * dims;
      for (let d = 0; d < dims; d++) dot += phrase[d] * vectors[from + d];
      const score = dot * cosine;
      if (score < floor) continue;
      let at = best.length;
      while (at > 0 && best[at - 1][0] < score) at--;
      if (at >= limit) continue;
      best.splice(at, 0, [score, row]);
      if (best.length > limit) best.pop();
      if (best.length === limit) floor = Math.max(floor, best[best.length - 1][0]);
    }
    return best.map(([score, row]) => {
      const p = row * PLACE_SIZE;
      return { book: places[p], chapter: places[p + 1] | (places[p + 2] << 8), verse: places[p + 3] | (places[p + 4] << 8), score };
    });
  }
}

const ACCENTED = 'ÀÁÂÃÄÅÇÈÉÊËÌÍÎÏÑÒÓÔÕÖÙÚÛÜÝàáâãäåçèéêëìíîïñòóôõöùúûüýÿĀāĂăĄąĆćĈĉĊċČčĎďĒēĔĕĖėĘęĚěĜĝĞğĠġĢģĤĥĨĩĪīĬĭĮįİĴĵĶķĹĺĻļĽľŃńŅņŇňŌōŎŏŐőŔŕŖŗŘřŚśŜŝŞşŠšŢţŤťŨũŪūŬŭŮůŰűŲųŴŵŶŷŸŹźŻżŽžƠơƯưǍǎǏǐǑǒǓǔǕǖǗǘǙǚǛǜǞǟǠǡǦǧǨǩǪǫǬǭǰǴǵǸǹǺǻȀȁȂȃȄȅȆȇȈȉȊȋȌȍȎȏȐȑȒȓȔȕȖȗȘșȚțȞȟȦȧȨȩȪȫȬȭȮȯȰȱȲȳḀḁḂḃḄḅḆḇḈḉḊḋḌḍḎḏḐḑḒḓḔḕḖḗḘḙḚḛḜḝḞḟḠḡḢḣḤḥḦḧḨḩḪḫḬḭḮḯḰḱḲḳḴḵḶḷḸḹḺḻḼḽḾḿṀṁṂṃṄṅṆṇṈṉṊṋṌṍṎṏṐṑṒṓṔṕṖṗṘṙṚṛṜṝṞṟṠṡṢṣṤṥṦṧṨṩṪṫṬṭṮṯṰṱṲṳṴṵṶṷṸṹṺṻṼṽṾṿẀẁẂẃẄẅẆẇẈẉẊẋẌẍẎẏẐẑẒẓẔẕẖẗẘẙẠạẢảẤấẦầẨẩẪẫẬậẮắẰằẲẳẴẵẶặẸẹẺẻẼẽẾếỀềỂểỄễỆệỈỉỊịỌọỎỏỐốỒồỔổỖỗỘộỚớỜờỞởỠỡỢợỤụỦủỨứỪừỬửỮữỰựỲỳỴỵỶỷỸỹ';
const PLAIN = 'AAAAAACEEEEIIIINOOOOOUUUUYaaaaaaceeeeiiiinooooouuuuyyAaAaAaCcCcCcCcDdEeEeEeEeEeGgGgGgGgHhIiIiIiIiIJjKkLlLlLlNnNnNnOoOoOoRrRrRrSsSsSsSsTtTtUuUuUuUuUuUuWwYyYZzZzZzOoUuAaIiOoUuUuUuUuUuAaAaGgKkOoOojGgNnAaAaAaEeEeIiIiOoOoRrRrUuUuSsTtHhAaEeOoOoOoOoYyAaBbBbBbCcDdDdDdDdDdEeEeEeEeEeFfGgHhHhHhHhHhIiIiKkKkKkLlLlLlLlMmMmMmNnNnNnNnOoOoOoOoPpPpRrRrRrRrSsSsSsSsSsTtTtTtTtUuUuUuUuUuVvVvWwWwWwWwWwXxXxYyZzZzZzhtwyAaAaAaAaAaAaAaAaAaAaAaAaEeEeEeEeEeEeEeEeIiIiOoOoOoOoOoOoOoOoOoOoOoOoUuUuUuUuUuUuUuYyYyYyYy';

const space = (c: number) => c === 0x20 || c === 0x09 || c === 0x0a || c === 0x0d || c === 0xa0 || c === 0x1680 || (c >= 0x2000 && c <= 0x200a) || c === 0x202f || c === 0x205f || c === 0x3000;
const control = (c: number) =>
  c < 0x20 || (c >= 0x7f && c < 0xa0) || (c >= 0x200b && c <= 0x200f) || (c >= 0x202a && c <= 0x202e) || (c >= 0x2060 && c <= 0x2064) || c === 0xfeff || c === 0xad;
const punctuation = (c: number) =>
  (c >= 33 && c <= 47) ||
  (c >= 58 && c <= 64) ||
  (c >= 91 && c <= 96) ||
  (c >= 123 && c <= 126) ||
  c === 0xa1 || c === 0xa7 || c === 0xab || c === 0xb6 || c === 0xb7 || c === 0xbb || c === 0xbf ||
  (c >= 0x2010 && c <= 0x2027) ||
  (c >= 0x2030 && c <= 0x205e) ||
  (c >= 0x3001 && c <= 0x3003) ||
  (c >= 0x3008 && c <= 0x3011) ||
  (c >= 0xff01 && c <= 0xff0f);
const chinese = (c: number) => (c >= 0x4e00 && c <= 0x9fff) || (c >= 0x3400 && c <= 0x4dbf) || (c >= 0x20000 && c <= 0x2a6df) || (c >= 0xf900 && c <= 0xfaff);

/** [text] cut into words, each as code points: lower case, accents dropped, punctuation alone. */
function* words(text: string): Generator<number[]> {
  let word: number[] = [];
  for (const ch of dartLower(text)) {
    let code = ch.codePointAt(0)!;
    if (space(code)) {
      if (word.length) yield word;
      word = [];
      continue;
    }
    if (code === 0 || code === 0xfffd || control(code)) continue;
    // A mark on its own, as in text with the accent as a separate letter.
    if (code >= 0x300 && code <= 0x36f) continue;
    const plain = code < 0x10000 ? ACCENTED.indexOf(String.fromCharCode(code)) : -1;
    if (plain >= 0) code = PLAIN.charCodeAt(plain);
    if (punctuation(code) || chinese(code)) {
      if (word.length) yield word;
      word = [];
      yield [code];
      continue;
    }
    word.push(code);
  }
  if (word.length) yield word;
}

/**
 * Lower case as Dart does it: letter by letter, so a capital sigma at the end
 * of a word is σ, not the ς that JavaScript's toLowerCase gives.
 */
const dartLower = (text: string) => Array.from(text, (ch) => ch.toLowerCase()).join('');

let shared: Promise<MeaningIndex | null> | null = null;
const KEPT = 'b4l.meaning';

/** Whether the file has been fetched on this device before, so it comes from the browser's store. */
export const meaningKept = () => localStorage.getItem(KEPT) === '1';

/** The one copy kept while the page is open; null where the file cannot be read. */
export function meaningIndex(): Promise<MeaningIndex | null> {
  shared ??= (async () => {
    const r = await fetch(at('data/meaning.bin.gz'));
    if (!r.ok) throw new Error(`meaning: ${r.status}`);
    let bytes = new Uint8Array(await r.arrayBuffer());
    // Unpacked here, unless the server already sent it unpacked.
    if (bytes[0] === 0x1f && bytes[1] === 0x8b) {
      bytes = new Uint8Array(await new Response(new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer());
    }
    const index = MeaningIndex.read(bytes);
    localStorage.setItem(KEPT, '1');
    return index;
  })().catch(() => {
    shared = null;
    return null;
  });
  return shared;
}
