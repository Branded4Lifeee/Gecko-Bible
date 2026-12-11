// Pages that search engines and link previews can read. The app is a single page,
// so for a chapter address the Worker puts the chapter's own text and a title,
// description and preview card into the page before it is sent; the app takes
// over from there. Also the site map. The text is the Berean Standard Bible (and
// the World English Bible for the Apocrypha), both public domain.

interface Env {
  ASSETS: Fetcher;
}
interface Book {
  id: number;
  code: string;
  name: string;
  chapters: number;
}
type RawVerse = [string, string | null, string, ...unknown[]];

const APP = '/StudyBible/';
const SITE = 'Branded 4 Life Study Bible';
const esc = (s: string) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const secure = (origin: string) => (/^http:\/\/(localhost|127\.)/.test(origin) ? origin : origin.replace(/^http:/, 'https:'));
const clip = (s: string, n: number) => (s.length <= n ? s : `${s.slice(0, n - 1).replace(/\s+\S*$/, '')}…`);

async function books(env: Env, origin: string): Promise<Book[] | null> {
  const r = await env.ASSETS.fetch(new Request(new URL(`${APP}data/books.json`, origin)));
  return r.ok ? ((await r.json()) as Book[]) : null;
}

/** The chapter's page with its text in it, or null where the address is not a chapter. */
export async function chapterPage(request: Request, env: Env): Promise<Response | null> {
  const url = new URL(request.url);
  const m = /^\/StudyBible\/read\/([a-z0-9]+)\/(\d+)(?:\/(\d+))?\/?$/i.exec(url.pathname);
  if (!m || request.method !== 'GET') return null;
  const list = await books(env, url.origin);
  const book = list?.find((b) => b.code.toLowerCase() === m[1].toLowerCase());
  const chapter = Number(m[2]);
  if (!book || chapter < 1 || chapter > book.chapters) return null;
  const textResponse = await env.ASSETS.fetch(new Request(new URL(`${APP}data/text/${book.id}.json`, url.origin)));
  if (!textResponse.ok) return null;
  const verses = ((await textResponse.json()) as RawVerse[][])[chapter - 1] ?? [];
  const numbered = verses.filter((v) => /^\d+/.test(v[0]) && v[2].trim());
  const verse = m[3] ? numbered.find((v) => parseInt(v[0], 10) === Number(m[3])) : undefined;
  const name = `${book.name} ${chapter}${verse ? `:${parseInt(verse[0], 10)}` : ''}`;
  const description = clip((verse ? verse[2] : numbered.slice(0, 4).map((v) => v[2]).join(' ')).replace(/\s+/g, ' ').trim(), 200);
  const canonical = `${secure(url.origin)}${APP}read/${book.code.toLowerCase()}/${chapter}`;
  const shell = await env.ASSETS.fetch(new Request(new URL(APP, url.origin), request));
  const body = `<main class="seo"><h1>${esc(book.name)} ${chapter}</h1>${numbered.map((v) => `<p><sup>${esc(v[0])}</sup> ${esc(v[2])}</p>`).join('')}<p>${chapter > 1 ? `<a href="${APP}read/${book.code.toLowerCase()}/${chapter - 1}">Previous chapter</a> ` : ''}${chapter < book.chapters ? `<a href="${APP}read/${book.code.toLowerCase()}/${chapter + 1}">Next chapter</a>` : ''}</p></main>`;
  const tags = [
    `<meta name="description" content="${esc(description)}">`,
    `<link rel="canonical" href="${esc(canonical)}">`,
    `<meta property="og:type" content="article">`,
    `<meta property="og:site_name" content="${SITE}">`,
    `<meta property="og:title" content="${esc(name)}">`,
    `<meta property="og:description" content="${esc(description)}">`,
    `<meta property="og:url" content="${esc(secure(url.origin) + url.pathname)}">`,
    `<meta name="twitter:card" content="summary">`,
    `<meta name="twitter:title" content="${esc(name)}">`,
    `<meta name="twitter:description" content="${esc(description)}">`,
  ].join('');
  const out = new HTMLRewriter()
    .on('title', { element: (e) => void e.setInnerContent(`${name} · ${SITE}`) })
    .on('meta[name="description"]', { element: (e) => void e.remove() })
    .on('head', { element: (e) => void e.append(tags, { html: true }) })
    .on('div#app', { element: (e) => void e.setInnerContent(body, { html: true }) })
    .transform(shell);
  const headers = new Headers(out.headers);
  headers.set('cache-control', 'public, max-age=300');
  return new Response(out.body, { status: 200, headers });
}

/** /StudyBible/sitemap.xml: every chapter. */
export async function sitemap(request: Request, env: Env): Promise<Response> {
  const origin = secure(new URL(request.url).origin);
  const list = (await books(env, origin)) ?? [];
  const urls = [`${origin}${APP}`];
  for (const b of list) for (let c = 1; c <= b.chapters; c++) urls.push(`${origin}${APP}read/${b.code.toLowerCase()}/${c}`);
  const xml = `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">${urls.map((u) => `<url><loc>${u}</loc></url>`).join('')}</urlset>`;
  return new Response(xml, { headers: { 'content-type': 'application/xml; charset=utf-8', 'cache-control': 'public, max-age=86400' } });
}

export function robots(request: Request): Response {
  const origin = secure(new URL(request.url).origin);
  return new Response(`User-agent: *\nAllow: /\nSitemap: ${origin}${APP}sitemap.xml\n`, { headers: { 'content-type': 'text/plain; charset=utf-8', 'cache-control': 'public, max-age=86400' } });
}
