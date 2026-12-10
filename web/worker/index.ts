import { UK_COUNTRIES, isHeld, HELD_PATHS } from './region';

interface Env {
  ASSETS: Fetcher;
}

// The study Bible is at /StudyBible/; the landing page at /. Only the paths
// listed in wrangler.jsonc's run_worker_first come here; every other file is
// served straight from the static assets, which costs nothing.
const APP = '/StudyBible/';

const HELD_MESSAGE =
  'This translation is not offered in the United Kingdom. The rest of the app works as usual.';

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);
    const country = (request.cf?.country as string | undefined) ?? null;
    const path = url.pathname;

    if (path === `${APP}api/region`) {
      const uk = !!country && UK_COUNTRIES.has(country.toUpperCase());
      return Response.json(
        { held: uk ? ['kjv'] : [], radio: !uk },
        { headers: { 'cache-control': 'private, no-store' } },
      );
    }

    if (isHeld(path, country)) {
      return new Response(HELD_MESSAGE, {
        status: 451,
        headers: { 'content-type': 'text/plain; charset=utf-8', 'cache-control': 'private, no-store' },
      });
    }

    if (path.startsWith(`${APP}api/`)) return new Response('Not found', { status: 404 });

    // The app's own addresses (a chapter, Yours) all open the app's page.
    if (path.startsWith(`${APP}read/`) || path === `${APP}mine` || path.startsWith(`${APP}mine/`)) {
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
