// Christian radio: the stations list comes from Radio Browser (radio-browser.info),
// asked here on the server so that the reader's device only ever talks to this
// site and to the station it chooses. Not offered in the United Kingdom, as in the app.

export interface Station {
  id: string;
  name: string;
  url: string;
  tags: string[];
  country: string;
  bitrate: number;
  votes: number;
}

const TAGS = new Set(['christian', 'gospel', 'worship', 'praise', 'hymn', 'ccm', 'jesus', 'holy hip']);
const OTHER_FAITHS = ['islam', 'quran', 'muslim', 'buddh', 'hindu', 'sikh', 'jewish', 'mormon'];
const TALK = ['talk', 'news', 'sport', 'politic'];
const MUSIC = ['music', 'gospel', 'worship', 'praise', 'hymn', 'ccm', 'rock', 'pop', 'hip', 'choir', 'song'];

/** Keeps the stations that are working, secure, music, and Christian; one of each. */
export function tidy(entries: unknown): Station[] {
  if (!Array.isArray(entries)) return [];
  const seen = new Set<string>();
  const out: Station[] = [];
  const stations = entries.filter((e): e is Record<string, unknown> => !!e && typeof e === 'object');
  stations.sort((a, b) => Number(b.clickcount ?? 0) - Number(a.clickcount ?? 0));
  for (const e of stations) {
    const text = (k: string) => (typeof e[k] === 'string' ? (e[k] as string).trim() : '');
    const url = text('url_resolved') || text('url');
    let https = false;
    try {
      https = new URL(url).protocol === 'https:';
    } catch {
      https = false;
    }
    const id = text('stationuuid');
    const name = text('name').replace(/\s+/g, ' ');
    if (!https || !id || !name) continue;
    if ('lastcheckok' in e && Number(e.lastcheckok) !== 1) continue;
    if (text('codec').toUpperCase().includes('H.26')) continue;
    const tags = text('tags').toLowerCase().split(',').map((t) => t.trim()).filter(Boolean);
    const holds = (words: string[]) => tags.some((t) => words.some((w) => t.includes(w)));
    if (holds(OTHER_FAITHS)) continue;
    if (holds(TALK) && !holds(MUSIC)) continue;
    const marks = [id, url, name.toLowerCase()];
    if (marks.some((m) => seen.has(m))) continue;
    marks.forEach((m) => seen.add(m));
    out.push({ id, name, url, tags: tags.slice(0, 6), country: text('countrycode').toUpperCase(), bitrate: Number(e.bitrate) || 0, votes: Number(e.clickcount) || 0 });
  }
  return out;
}

const SERVERS = ['de1.api.radio-browser.info', 'nl1.api.radio-browser.info', 'at1.api.radio-browser.info'];

/** Answers /StudyBible/api/radio?tag=… with up to 300 stations. */
export async function radio(request: Request, tag: string, ctx: { waitUntil(p: Promise<unknown>): void }): Promise<Response> {
  if (request.method !== 'GET') return new Response(null, { status: 405 });
  if (!TAGS.has(tag)) return Response.json({ error: 'Unknown kind of station' }, { status: 400 });
  const key = new Request(`https://radio.cache/${encodeURIComponent(tag)}`);
  const cache = (caches as unknown as { default: Cache }).default;
  const hit = await cache.match(key);
  if (hit) return hit;
  for (const server of SERVERS) {
    try {
      const r = await fetch(`https://${server}/json/stations/search?tag=${encodeURIComponent(tag)}&hidebroken=true&order=clickcount&reverse=true&limit=600`, {
        headers: { 'user-agent': 'Branded4Life' },
        signal: AbortSignal.timeout(8000),
      });
      if (!r.ok) continue;
      const stations = tidy(await r.json()).slice(0, 300);
      const answer = Response.json({ stations }, { headers: { 'cache-control': 'public, max-age=3600' } });
      ctx.waitUntil(cache.put(key, answer.clone()));
      return answer;
    } catch {
      /* the next server */
    }
  }
  return Response.json({ error: 'The station directory did not answer.' }, { status: 502 });
}
