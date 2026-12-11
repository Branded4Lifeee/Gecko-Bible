// Verses for other websites: the verse of the day as a box any site can embed
// (/embed/verse, and /embed/verse.js from landing/ to put it in a page), and
// two small open JSON answers, today's verse and any passage, which the browser
// add-on (addon/) reads. The text is the Berean Standard Bible (World English
// Bible in the Apocrypha), both public domain, so it is offered everywhere.
import NAMES from '../addon/names.json';

/** The little of the static files binding used here. */
interface Env {
  ASSETS: { fetch(request: Request): Promise<Response> };
}
interface Book {
  id: number;
  code: string;
  name: string;
  section: string;
  chapters: number;
}
type RawVerse = [string, string | null, string, ...unknown[]];
/** [reference, text, book code, chapter, first verse], as data/daily.json. */
type DailyCard = [string, string, string, number, number];

const APP = '/StudyBible/';
const MOST_VERSES = 40;

const esc = (s: string) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const secure = (origin: string) => (/^http:\/\/(localhost|127\.)/.test(origin) ? origin : origin.replace(/^http:/, 'https:'));
const plain = (s: string) => s.toLowerCase().replace(/[\s.]/g, '');
const OPEN = { 'access-control-allow-origin': '*', 'access-control-allow-methods': 'GET, HEAD, OPTIONS' };

// Files read once per Worker and kept, as they never change within a version.
const loaded = new Map<string, Promise<unknown>>();
function data<T>(env: Env, origin: string, file: string): Promise<T | null> {
  const kept = loaded.get(file);
  if (kept) return kept as Promise<T | null>;
  const p = env.ASSETS.fetch(new Request(new URL(`${APP}data/${file}`, origin))).then((r: Response) => (r.ok ? (r.json() as Promise<unknown>) : null));
  loaded.set(file, p);
  // A failed read is tried again next time.
  p.then((v: unknown) => v === null && loaded.delete(file), () => loaded.delete(file));
  return p as Promise<T | null>;
}

// Book names -------------------------------------------------------------------

const NUMBERED: Record<string, string[]> = { '1': ['1', '1st', 'i', 'first'], '2': ['2', '2nd', 'ii', 'second'], '3': ['3', '3rd', 'iii', 'third'] };

/** Every way of writing a book name in addon/names.json, without spaces or dots, to its name in books.json. */
export const ALIASES: Map<string, string> = (() => {
  const map = new Map<string, string>();
  for (const [name, list] of Object.entries(NAMES as Record<string, string[]>)) {
    const n = /^([123]) (.+)$/.exec(name);
    for (const alias of [n ? n[2] : name, ...list]) {
      const keys = n ? NUMBERED[n[1]].map((p) => p + plain(alias)) : [plain(alias)];
      for (const k of keys) if (!map.has(k)) map.set(k, name);
    }
  }
  return map;
})();

export interface Wanted {
  book: Book;
  chapter: number;
  from: number | null;
  to: number | null;
}

/** "John 3:16", "1 Cor 13:4-7", "Ps 23", "Jude 3". Null where it is not a passage. */
export function parsePassage(text: string, books: Book[]): Wanted | null {
  const m = /^\s*(.*?[A-Za-z])\.?\s*(\d+)(?:\s*[:.]\s*(\d+)(?:\s*[-–—]\s*(\d+))?)?\s*$/.exec(text);
  if (!m) return null;
  const typed = plain(m[1]);
  const name = ALIASES.get(typed);
  const book =
    books.find((b) => b.name === name) ??
    books.find((b) => plain(b.name) === typed) ??
    (typed.length >= 3 ? books.find((b) => plain(b.name).startsWith(typed)) : undefined);
  if (!book) return null;
  let chapter = Number(m[2]);
  let from = m[3] ? Number(m[3]) : null;
  let to = m[4] ? Number(m[4]) : from;
  // "Jude 3" is verse 3 of a book with one chapter.
  if (from === null && book.chapters === 1 && chapter > 1) [from, to, chapter] = [chapter, chapter, 1];
  if (chapter < 1 || chapter > book.chapters) return null;
  if (from !== null && (from < 1 || (to ?? from) < from)) return null;
  return { book, chapter, from, to };
}

const translation = (book: Book) =>
  book.section === 'Old Testament' || book.section === 'New Testament' ? 'Berean Standard Bible' : book.section === 'Apocrypha' ? 'World English Bible' : '';

// The JSON answers ----------------------------------------------------------------

function json(body: unknown, status = 200, maxAge = 86400): Response {
  return Response.json(body, { status, headers: { ...OPEN, 'cache-control': status === 200 ? `public, max-age=${maxAge}` : 'public, max-age=300' } });
}

/** Days since 1970 at UTC; the reader's own day is worked out in their browser. */
const utcDay = () => Math.floor(Date.now() / 86_400_000);

function card(c: DailyCard, origin: string, day: number) {
  const [ref, text, code, chapter, verse] = c;
  return { day, reference: ref, text, link: `${origin}${APP}read/${code.toLowerCase()}/${chapter}/${verse}`, translation: 'Berean Standard Bible' };
}

/** GET /StudyBible/api/today[?day=n]: the verse of the day; n is days since 1970 by the reader's clock. */
export async function today(request: Request, env: Env): Promise<Response> {
  if (request.method === 'OPTIONS') return new Response(null, { headers: OPEN });
  const url = new URL(request.url);
  const daily = await data<DailyCard[]>(env, url.origin, 'daily.json');
  if (!daily?.length) return json({ error: 'The verses of the day are missing.' }, 503);
  const asked = url.searchParams.get('day');
  const day = asked && /^\d{1,6}$/.test(asked) ? Number(asked) : utcDay();
  return json(card(daily[day % daily.length], secure(url.origin), day), 200, asked ? 86400 : 600);
}

/** GET /StudyBible/api/verse?ref=John 3:16-18: the passage, up to 40 verses. */
export async function passage(request: Request, env: Env): Promise<Response> {
  if (request.method === 'OPTIONS') return new Response(null, { headers: OPEN });
  const url = new URL(request.url);
  const origin = secure(url.origin);
  const ref = (url.searchParams.get('ref') ?? '').slice(0, 80);
  const books = await data<Book[]>(env, url.origin, 'books.json');
  const wanted = books && parsePassage(ref, books);
  if (!wanted) return json({ error: 'That is not a passage this Bible knows.' }, 404);
  const { book, chapter } = wanted;
  const chapters = await data<RawVerse[][]>(env, url.origin, `text/${book.id}.json`);
  const numbered = (chapters?.[chapter - 1] ?? []).filter((v) => /^\d+/.test(v[0]) && v[2].trim());
  const from = wanted.from ?? 1;
  const to = Math.min(wanted.to ?? numbered.length, from + MOST_VERSES - 1);
  const verses = numbered.map((v) => [parseInt(v[0], 10), v[2].replace(/\s+/g, ' ').trim()] as [number, string]).filter(([n]) => n >= from && n <= to);
  if (!verses.length) return json({ error: 'That verse is not in this chapter.' }, 404);
  const last = verses[verses.length - 1][0];
  const name = book.name === 'Song' ? 'Song of Songs' : book.name === 'Psalms' ? 'Psalm' : book.name;
  const verse = `${from}${last > from ? `–${last}` : ''}`;
  const reference = wanted.from === null ? `${name} ${chapter}` : book.chapters === 1 ? `${name} ${verse}` : `${name} ${chapter}:${verse}`;
  return json({
    reference,
    text: verses.map(([, t]) => t).join(' '),
    verses,
    more: (wanted.to ?? numbered.length) > to,
    link: `${origin}${APP}read/${book.code.toLowerCase()}/${chapter}${wanted.from ? `/${from}` : ''}`,
    translation: translation(book),
  });
}

// The embedded box -----------------------------------------------------------------

const LOOKS: Record<string, { bg: string; text: string; soft: string; accent: string; line: string; glow: string }> = {
  fire: { bg: '#0a0604', text: '#f6ecdc', soft: '#d9c6ab', accent: '#f3c46a', line: '#4a2a16', glow: 'rgb(255 122 26 / 0.28)' },
  light: { bg: '#fffdf8', text: '#231a12', soft: '#5f4d3c', accent: '#a4400c', line: '#e6d9c6', glow: 'rgb(255 122 26 / 0.10)' },
  sepia: { bg: '#f4ead5', text: '#3b2b1a', soft: '#6b5640', accent: '#9a3d0c', line: '#dbc9a6', glow: 'rgb(255 122 26 / 0.10)' },
  dark: { bg: '#17171a', text: '#eeeae2', soft: '#b9b3a8', accent: '#f3c46a', line: '#34343a', glow: 'rgb(255 122 26 / 0.14)' },
};

/** GET /embed/verse?look=fire|light|sepia|dark&header=off&align=center: a page made to sit in an iframe. */
export async function embed(request: Request, env: Env): Promise<Response> {
  const url = new URL(request.url);
  const origin = secure(url.origin);
  const daily = await data<DailyCard[]>(env, url.origin, 'daily.json');
  if (!daily?.length) return new Response('The verses of the day are missing.', { status: 503 });
  const lookName = url.searchParams.get('look') ?? 'fire';
  const look = LOOKS[lookName] ?? LOOKS.fire;
  const header = url.searchParams.get('header') !== 'off';
  const center = url.searchParams.get('align') === 'center';
  const day = utcDay();
  // Yesterday, today and tomorrow by UTC; the page shows the one for the reader's own date.
  const near = [day - 1, day, day + 1].map((d) => card(daily[d % daily.length], origin, d));
  const shown = near[1];
  const font = (file: string, weight: number) => `@font-face{font-family:Spectral;src:url('${APP}fonts/${file}') format('truetype');font-weight:${weight};font-display:swap}`;
  const html = `<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Verse of the day · Branded 4 Life</title><meta name="robots" content="noindex">
<style>${font('Spectral-Regular.ttf', 400)}${font('Spectral-SemiBold.ttf', 600)}
*{box-sizing:border-box}html,body{margin:0;background:transparent}
.box{position:relative;overflow:hidden;background:${look.bg};color:${look.text};border:1px solid ${look.line};border-radius:16px;padding:18px 20px 14px;font-family:Spectral,Georgia,serif;${center ? 'text-align:center;' : ''}}
.box::before{content:'';position:absolute;inset:-40% -20% auto;height:120%;background:radial-gradient(50% 40% at 50% 0%,${look.glow},transparent 70%);pointer-events:none}
.top{position:relative;display:flex;align-items:center;gap:10px;margin-bottom:10px;font:600 .8rem/1.2 system-ui,sans-serif;letter-spacing:.06em;text-transform:uppercase;color:${look.soft};${center ? 'justify-content:center;' : ''}}
.top img{width:28px;height:28px;border-radius:50%}
blockquote{position:relative;margin:0;font-size:1.2rem;line-height:1.5}
.ref{position:relative;display:block;margin-top:8px;font-weight:600;color:${look.accent};text-decoration:none}
.ref:hover{text-decoration:underline}
.foot{position:relative;margin-top:12px;padding-top:10px;border-top:1px solid ${look.line};font:.8rem/1.4 system-ui,sans-serif;color:${look.soft}}
.foot a{color:inherit}
</style></head><body>
<div class="box">
${header ? `<div class="top"><img src="${APP}brand/mark.webp" alt="" width="28" height="28">Verse of the day</div>` : ''}
<blockquote id="t">${esc(shown.text)}</blockquote>
<a class="ref" id="r" href="${esc(shown.link)}" target="_blank" rel="noopener">${esc(shown.reference)}</a>
<div class="foot"><a href="${origin}/" target="_blank" rel="noopener">Branded 4 Life Study Bible</a>: free for everyone, always.</div>
</div>
<script>
(function(){
  var near=${JSON.stringify(near).replace(/</g, '\\u003c')};
  var now=new Date(), mine=Math.floor((now.getTime()-now.getTimezoneOffset()*60000)/86400000);
  var c=near.filter(function(x){return x.day===mine})[0];
  if(c){document.getElementById('t').textContent=c.text;var r=document.getElementById('r');r.textContent=c.reference;r.href=c.link;}
  function tell(){parent.postMessage({b4lVerseHeight:Math.ceil(document.querySelector('.box').getBoundingClientRect().height)+2},'*');}
  tell();addEventListener('load',tell);
  if(window.ResizeObserver)new ResizeObserver(tell).observe(document.body);
  if(document.fonts)document.fonts.ready.then(tell);
})();
</script>
</body></html>`;
  return new Response(html, {
    headers: {
      'content-type': 'text/html; charset=utf-8',
      // Short, so a new day shows soon; the page itself picks the reader's own date.
      'cache-control': 'public, max-age=900',
      'content-security-policy': "default-src 'none'; img-src 'self'; font-src 'self'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; frame-ancestors *",
      'referrer-policy': 'no-referrer',
    },
  });
}
