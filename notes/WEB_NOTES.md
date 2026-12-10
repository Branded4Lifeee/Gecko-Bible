# Web version: where it stands

## Done
- Step 0: `web/` (Svelte 5, Vite), the aurora backdrop, the four looks, the UK gate Worker, the limits check, tests (Vitest), and `.github/workflows/web.yml` to publish to Cloudflare.

- Step 1 (first part): `tool/build_web_data.py` exports all 232 books (52,771 verses) and the seven translations into 695 JSON files (51.5 MiB plain, largest Psalms at 613 KiB), run in CI before the tests. The reader: `/read/<code>/<chapter>` addresses, the book and chapter sheet, the reading display sheet (look, focus, text size, typeface, line spacing, original on or off, another translation), swipe and arrow keys between chapters with View Transitions, last place remembered. `tests/data.test.ts` checks the exported data.

- Step 1 (second part): poetry set in lines with indents, room above stanzas, footnote letters that open notes (layout.db, ported from lib/data/layout.dart in `web/src/lib/layout.ts`, tested), Doré's 100 engravings above the verses they picture (with a full view), the 16 skipped verses noted with the King James or, where it is held back, Murdock's Peshitta, and each book's short introduction and date above chapter 1. Display sheet gained Engravings and Footnotes switches.

## One-time setup on a phone (owner)
1. In the Cloudflare dashboard open Manage account > Account API tokens (or My profile > API tokens), Create token, pick the "Edit Cloudflare Workers" template, Create, and copy the token.
2. Copy the Account ID from the Workers and Pages overview page (right side, or the account menu).
3. On GitHub open the repository > Settings > Secrets and variables > Actions > New repository secret. Add `CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID`.
4. Re-run the latest "Website" workflow (Actions tab > Website > Re-run). The address appears in the run's summary.

## Not done
- Step 1: chapter map of places, pronunciation guides, large engravings (only 24 are large in the app; the rest come from the art download), the Peshitta as a reading text. Fonts are still TTF (convert to WOFF2 in the build). Greek uses the system serif, as the app does.
- Steps 2 onward (see the brief's order of work).

## To check on a phone
- Swiping between chapters, and the page turn animation (Chrome and Safari 18+ have View Transitions; Firefox gets a plain swap).
- Hebrew line breaks in long Psalms.

## Running it
`cd web && npm ci && npm run dev` (copies fonts and icons from `assets/` and `docs/site/img/`). `npm test`, `npm run check`, `npm run build`.
