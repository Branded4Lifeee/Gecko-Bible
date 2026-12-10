import { UK_COUNTRIES, isHeld } from './region';

interface Env {
  ASSETS: Fetcher;
}

const HELD_MESSAGE =
  'This translation is not offered in the United Kingdom. The rest of the app works as usual.';

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);
    const country = (request.cf?.country as string | undefined) ?? null;

    if (url.pathname === '/api/region') {
      const uk = !!country && UK_COUNTRIES.has(country.toUpperCase());
      return Response.json(
        { held: uk ? ['kjv'] : [], radio: !uk },
        { headers: { 'cache-control': 'private, no-store' } },
      );
    }

    if (isHeld(url.pathname, country)) {
      return new Response(HELD_MESSAGE, {
        status: 451,
        headers: { 'content-type': 'text/plain; charset=utf-8', 'cache-control': 'private, no-store' },
      });
    }

    if (url.pathname.startsWith('/api/')) {
      return new Response('Not found', { status: 404 });
    }

    const response = await env.ASSETS.fetch(request);
    if (url.pathname.startsWith('/data/kjv/') || url.pathname.startsWith('/data/held/')) {
      // These answers depend on the reader's country, so shared caches must not keep them.
      const r = new Response(response.body, response);
      r.headers.set('cache-control', 'private, max-age=3600');
      r.headers.set('vary', 'cf-ipcountry');
      return r;
    }
    return response;
  },
} satisfies ExportedHandler<Env>;
