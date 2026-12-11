// Readings, served from this site so the browser talks to no one else
// (lib/voice/voices.dart, voice_store.dart): people's recordings from
// openbible.com, and the computer voices and every voice's timings from the
// app's GitHub releases. Each answer is kept in Cloudflare's cache.

const RELEASES = 'https://github.com/GhostKrampus/Gecko-Bible/releases/download';

// The books people recorded, in order, with the short names the recordings use.
const RECORDED: Record<string, string> = {
  GEN: 'Gen', EXO: 'Exo', LEV: 'Lev', NUM: 'Num', DEU: 'Deu', JOS: 'Jos', JDG: 'Jdg', RUT: 'Rut', '1SA': '1Sa', '2SA': '2Sa',
  '1KI': '1Ki', '2KI': '2Ki', '1CH': '1Ch', '2CH': '2Ch', EZR: 'Ezr', NEH: 'Neh', EST: 'Est', JOB: 'Job', PSA: 'Psa', PRO: 'Pro',
  ECC: 'Ecc', SNG: 'Sng', ISA: 'Isa', JER: 'Jer', LAM: 'Lam', EZK: 'Ezk', DAN: 'Dan', HOS: 'Hos', JOL: 'Jol', AMO: 'Amo',
  OBA: 'Oba', JON: 'Jon', MIC: 'Mic', NAM: 'Nam', HAB: 'Hab', ZEP: 'Zep', HAG: 'Hag', ZEC: 'Zec', MAL: 'Mal', MAT: 'Mat',
  MRK: 'Mrk', LUK: 'Luk', JHN: 'Jhn', ACT: 'Act', ROM: 'Rom', '1CO': '1Co', '2CO': '2Co', GAL: 'Gal', EPH: 'Eph', PHP: 'Php',
  COL: 'Col', '1TH': '1Th', '2TH': '2Th', '1TI': '1Ti', '2TI': '2Ti', TIT: 'Tts', PHM: 'Phm', HEB: 'Heb', JAS: 'Jas', '1PE': '1Pe',
  '2PE': '2Pe', '1JN': '1Jn', '2JN': '2Jn', '3JN': '3Jn', JUD: 'Jud', REV: 'Rev',
};
const PEOPLE = new Set(['hays', 'souer', 'gilbert']);
const COMPUTERS = new Set(['af_heart', 'af_bella', 'bf_emma', 'am_michael']);

type Index = { v: number; books: Record<string, { asset: string; chapters: Record<string, [number, number, number, string]> }> };

function recording(voice: string, code: string, chapter: number): string {
  const number = Object.keys(RECORDED).indexOf(code) + 1;
  const end = voice === 'hays' ? '_H' : voice === 'gilbert' ? '_G' : '';
  const pad = (n: number, w: number) => String(n).padStart(w, '0');
  return `https://openbible.com/audio/${voice}/BSB_${pad(number, 2)}_${RECORDED[code]}_${pad(chapter, 3)}${end}.mp3`;
}

async function fromCache(key: string, make: () => Promise<Response | null>, ctx: ExecutionContext): Promise<Response | null> {
  const cache = caches.default;
  const request = new Request(`https://voice.cache/${key}`);
  const hit = await cache.match(request);
  if (hit) return hit;
  const made = await make();
  if (made?.ok) ctx.waitUntil(cache.put(request, made.clone()));
  return made;
}

async function index(voice: string, ctx: ExecutionContext): Promise<Index | null> {
  const r = await fromCache(`${voice}/index.json`, async () => {
    const got = await fetch(`${RELEASES}/audio-${voice}/index.json`);
    return got.ok ? new Response(got.body, { headers: { 'cache-control': 'public, max-age=86400' } }) : null;
  }, ctx);
  return r ? ((await r.json()) as Index) : null;
}

/** The sound and timing bytes of one chapter from a voice's release. */
async function packed(voice: string, code: string, chapter: number, ctx: ExecutionContext): Promise<{ sound: ArrayBuffer; times: ArrayBuffer } | null> {
  const list = await index(voice, ctx);
  const book = list?.books[code];
  const entry = book?.chapters[String(chapter)];
  if (!book || !entry || !/^[A-Z0-9]+\.pack$/.test(book.asset)) return null;
  const [offset, soundLength, timesLength] = entry;
  const r = await fetch(`${RELEASES}/audio-${voice}/${book.asset}`, { headers: { range: `bytes=${offset}-${offset + soundLength + timesLength - 1}` } });
  if (r.status !== 206) return null;
  const bytes = await r.arrayBuffer();
  return { sound: bytes.slice(0, soundLength), times: bytes.slice(soundLength) };
}

/** Answers a Range request from bytes held whole, as Safari needs for audio. */
function ranged(request: Request, bytes: ArrayBuffer, type: string): Response {
  const headers = new Headers({ 'content-type': type, 'accept-ranges': 'bytes', 'cache-control': 'public, max-age=2592000' });
  const m = /^bytes=(\d*)-(\d*)$/.exec(request.headers.get('range') ?? '');
  if (m && (m[1] || m[2])) {
    const size = bytes.byteLength;
    let start = m[1] ? Number(m[1]) : size - Number(m[2]);
    let end = m[1] && m[2] ? Number(m[2]) : size - 1;
    start = Math.max(0, start);
    end = Math.min(end, size - 1);
    if (start > end) return new Response(null, { status: 416, headers: { 'content-range': `bytes */${size}` } });
    headers.set('content-range', `bytes ${start}-${end}/${size}`);
    headers.set('content-length', String(end - start + 1));
    return new Response(bytes.slice(start, end + 1), { status: 206, headers });
  }
  headers.set('content-length', String(bytes.byteLength));
  return new Response(bytes, { headers });
}

/** /StudyBible/api/voice/<voice>/<BOOK>/<chapter>.<mp3|ogg|times> */
export async function voice(request: Request, rest: string, ctx: ExecutionContext): Promise<Response> {
  const m = /^([a-z_]+)\/([A-Z0-9]{3})\/(\d{1,3})\.(mp3|ogg|times)$/.exec(rest);
  if (!m) return new Response('Not found', { status: 404 });
  const [, who, code, chapterText, kind] = m;
  const chapter = Number(chapterText);
  const notFound = () => new Response("That reading isn't ready yet.", { status: 404, headers: { 'cache-control': 'public, max-age=3600' } });

  if (kind === 'mp3') {
    if (!PEOPLE.has(who) || !RECORDED[code]) return notFound();
    const r = await fromCache(`${who}/${code}/${chapter}.mp3`, async () => {
      const got = await fetch(recording(who, code, chapter));
      return got.ok ? new Response(got.body, { headers: { 'content-type': 'audio/mpeg' } }) : null;
    }, ctx);
    return r ? ranged(request, await r.arrayBuffer(), 'audio/mpeg') : notFound();
  }
  if (!PEOPLE.has(who) && !COMPUTERS.has(who)) return notFound();
  if (kind === 'ogg' && !COMPUTERS.has(who)) return notFound();
  const r = await fromCache(`${who}/${code}/${chapter}.${kind}`, async () => {
    const got = await packed(who, code, chapter, ctx);
    if (!got) return null;
    // Keep the other half too, so the second request is quick.
    const other = kind === 'ogg' ? 'times' : 'ogg';
    if (COMPUTERS.has(who)) ctx.waitUntil(caches.default.put(new Request(`https://voice.cache/${who}/${code}/${chapter}.${other}`), new Response(kind === 'ogg' ? got.times : got.sound)));
    return new Response(kind === 'ogg' ? got.sound : got.times);
  }, ctx);
  if (!r) return notFound();
  if (kind === 'times') return new Response(await r.arrayBuffer(), { headers: { 'content-type': 'application/gzip', 'cache-control': 'public, max-age=2592000' } });
  return ranged(request, await r.arrayBuffer(), 'audio/ogg');
}
