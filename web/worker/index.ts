import { UK_COUNTRIES, isHeld, HELD_PATHS } from './region';
import { isAppPage } from './routes';
import { voice } from './voice';
import { groups } from './groups';
import { sync, type Env as SyncEnv } from './sync';
import { radio } from './radio';
import { chapterPage, sitemap, robots } from './seo';
import { embed, passage, today } from './verses';
import { ROOM_ID } from './together';
import { shares, sharePage } from './shares';

export { Room } from './room';

interface Env {
  ASSETS: Fetcher;
  FILES: R2Bucket;
  /** Reading rooms (worker/room.ts). Missing on a preview made before the first live publish with them. */
  ROOMS?: DurableObjectNamespace;
}

// The Android app in R2, kept current by .github/workflows/apk-to-r2.yml.
const APK_KEY = 'android/branded-4-life.apk';
const RELEASES = 'https://github.com/GhostKrampus/Gecko-Bible/releases/latest';

async function apk(request: Request, env: Env): Promise<Response> {
  if (request.method !== 'GET' && request.method !== 'HEAD') return new Response(null, { status: 405 });
  const object =
    request.method === 'HEAD'
      ? await env.FILES.head(APK_KEY)
      : await env.FILES.get(APK_KEY, { range: request.headers, onlyIf: request.headers });
  // Not copied yet: send people to the release page instead.
  if (!object) return Response.redirect(RELEASES, 302);
  const headers = new Headers();
  object.writeHttpMetadata(headers);
  headers.set('content-type', 'application/vnd.android.package-archive');
  headers.set('content-disposition', 'attachment; filename="branded-4-life.apk"');
  headers.set('etag', object.httpEtag);
  headers.set('accept-ranges', 'bytes');
  headers.set('cache-control', 'public, max-age=600');
  const body = 'body' in object ? (object as R2ObjectBody).body : null;
  if (!body) {
    headers.set('content-length', String(object.size));
    return new Response(null, { status: request.method === 'HEAD' ? 200 : 304, headers });
  }
  const range = object.range as { offset?: number; length?: number } | undefined;
  if (range && request.headers.has('range')) {
    const start = range.offset ?? 0;
    const length = range.length ?? object.size - start;
    headers.set('content-range', `bytes ${start}-${start + length - 1}/${object.size}`);
    headers.set('content-length', String(length));
    return new Response(body, { status: 206, headers });
  }
  headers.set('content-length', String(object.size));
  return new Response(body, { headers });
}

// The study Bible is at /StudyBible/; the landing page at /. Only the paths
// listed in wrangler.jsonc's run_worker_first come here; every other file is
// served straight from the static assets, which costs nothing.
const APP = '/StudyBible/';

const HELD_MESSAGE =
  'This translation is not offered in the United Kingdom. The rest of the app works as usual.';

export default {
  async fetch(request: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
    const url = new URL(request.url);
    const country = (request.cf?.country as string | undefined) ?? null;
    const path = url.pathname;

    if (path === '/download/android' || path === '/download/branded-4-life.apk') return apk(request, env);
    if (path.startsWith('/download/')) return new Response('Not found', { status: 404 });

    if (path === `${APP}api/region`) {
      const uk = !!country && UK_COUNTRIES.has(country.toUpperCase());
      return Response.json(
        { held: uk ? ['kjv'] : [], radio: !uk, country: country?.toUpperCase() ?? null },
        { headers: { 'cache-control': 'private, no-store' } },
      );
    }

    if (isHeld(path, country)) {
      return new Response(HELD_MESSAGE, {
        status: 451,
        headers: { 'content-type': 'text/plain; charset=utf-8', 'cache-control': 'private, no-store' },
      });
    }

    if (path.startsWith(`${APP}api/voice/`)) return voice(request, path.slice(`${APP}api/voice/`.length), ctx);
    if (path === `${APP}api/radio`) {
      if (country && UK_COUNTRIES.has(country.toUpperCase())) return Response.json({ error: 'Christian radio is not offered in the United Kingdom.' }, { status: 451 });
      return radio(request, url.searchParams.get('tag') ?? 'christian', ctx);
    }
    if (path === `${APP}api/today`) return today(request, env);
    if (path === `${APP}api/verse`) return passage(request, env);
    if (path === '/embed/verse' || path === '/embed/verse/') return embed(request, env);
    if (path.startsWith(`${APP}api/groups`)) return groups(request, path.slice(`${APP}api/groups`.length), env);
    if (path === `${APP}api/shares` || path.startsWith(`${APP}api/shares/`)) return shares(request, path.slice(`${APP}api/shares`.length), env as never);
    if (path.startsWith('/s/')) return sharePage(request, path.slice(3).replace(/\/$/, ''), env as never);
    if (path.startsWith(`${APP}api/together/`)) {
      const id = path.slice(`${APP}api/together/`.length);
      if (!ROOM_ID.test(id)) return new Response('Not found', { status: 404 });
      if (!env.ROOMS) return new Response('Reading together is not on this copy of the site yet.', { status: 503 });
      return env.ROOMS.get(env.ROOMS.idFromName(id)).fetch(request);
    }
    if (path.startsWith(`${APP}api/sync/`)) return sync(request, path.slice(`${APP}api/sync`.length), env as unknown as SyncEnv);
    if (path.startsWith(`${APP}api/`)) return new Response('Not found', { status: 404 });

    if (path === `${APP}sitemap.xml`) return sitemap(request, env);
    if (path === '/robots.txt') return robots(request);
    if (path.startsWith(`${APP}read/`)) {
      const page = await chapterPage(request, env);
      if (page) return page;
    }

    // The app's own addresses (a chapter, Yours) all open the app's page.
    if (isAppPage(path)) {
      return env.ASSETS.fetch(new Request(new URL(APP, url), request));
    }

    const response = await env.ASSETS.fetch(request);
    if (HELD_PATHS.some((p) => path.startsWith(p))) {
      // These answers depend on the reader's country, so shared caches must not keep them.
      const r = new Response(response.body, response);
      r.headers.set('cache-control', 'private, max-age=3600');
      r.headers.set('vary', 'cf-ipcountry');
      return r;
    }
    return response;
  },
} satisfies ExportedHandler<Env>;
