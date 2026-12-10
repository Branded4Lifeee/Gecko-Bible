# Web version: decisions

Read with WEB_HANDOFF (the brief) and notes/WEB_NOTES.md (where the work stands).

## Stack
Svelte 5 with Vite, TypeScript, static output in `web/dist`, installable as a PWA. Svelte compiles to small plain JavaScript (the first build's script is about 20 KB gzipped) and has transitions and springs built in, which suits a text-first app with heavy motion. Flutter web was ruled out: it draws on a canvas, so text is hard to select, search and translate, and the first download is several megabytes. No UI or animation library is used yet; motion is CSS (View Transitions, spring easing), WebGL2 for backdrops (the app's aurora shader is ported in `web/src/lib/Aurora.svelte`) and Canvas for big drawings.

## Hosting
Cloudflare Workers with static assets (route B in the brief): `.github/workflows/web.yml` builds, tests and runs `wrangler deploy` on pushes to main, and `wrangler versions upload --preview-alias <branch>` on other branches, so every branch gets a preview address. The Worker (`web/worker/index.ts`) only runs for `/data/kjv/*`, `/data/held/*` and `/api/*` (`run_worker_first`); everything else is served as plain static files, free and unlimited. It answers 451 for the King James in the UK and its dependencies (list in `web/worker/region.ts`, one place). D1 and R2 are not used yet; they are for the optional encrypted sync and large picture packs.

## Data format (to be confirmed in step 1)
Chunked JSON per book and per layer in `web/public/data/`, made by `tool/build_web_data.py` from the app's databases, never edited by hand. Cloudflare compresses JSON on the way out, so files are stored plain. The build fails if a file passes 24 MiB or the site passes 18,000 files (`web/scripts/check-limits.mjs`). Search format still to be measured: a prebuilt sharded word index in JSON versus SQLite in WebAssembly.

## Looks
Design tokens in `web/src/lib/themes.ts` with the app's four looks (Dark, Light, Sepia, Woodsy). The layout never names a colour, so the chosen design concept becomes a change of tokens and layout. A test checks text contrast in every look.
