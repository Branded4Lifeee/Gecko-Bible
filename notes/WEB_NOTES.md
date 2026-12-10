# Web version: where it stands

## Done
- Step 0: `web/` (Svelte 5, Vite), the aurora backdrop, the four looks, the UK gate Worker, the limits check, tests (Vitest), and `.github/workflows/web.yml` to publish to Cloudflare.

- Step 1 (first part): `tool/build_web_data.py` exports all 232 books (52,771 verses) and the seven translations into 695 JSON files (51.5 MiB plain, largest Psalms at 613 KiB), run in CI before the tests. The reader: `/read/<code>/<chapter>` addresses, the book and chapter sheet, the reading display sheet (look, focus, text size, typeface, line spacing, original on or off, another translation), swipe and arrow keys between chapters with View Transitions, last place remembered. `tests/data.test.ts` checks the exported data.

- Step 1 (second part): poetry set in lines with indents, room above stanzas, footnote letters that open notes (layout.db, ported from lib/data/layout.dart in `web/src/lib/layout.ts`, tested), Doré's 100 engravings above the verses they picture (with a full view), the 16 skipped verses noted with the King James or, where it is held back, Murdock's Peshitta, and each book's short introduction and date above chapter 1. Display sheet gained Engravings and Footnotes switches.

- Step 2 (first part): saving on the device. `web/src/lib/user/store.ts` keeps marks, chapters read, lists, memory verses, path steps and plan values in IndexedDB, one transaction per change, with a BroadcastChannel so other tabs refresh (each write touches only its own record, so tabs cannot overwrite each other). `backup.ts` reads and writes the Android backup format exactly (`geckoBible: 1`); restore checks the whole file first and writes in one transaction, after taking a snapshot. Daily snapshots (last 7) in the browser. `navigator.storage.persist()` is asked for and its answer shown. Optional auto-updated backup file (File System Access API, Chrome and Edge). Reader: tap a verse for highlight (the app's 4 colours), bookmark, note with folder, learn by heart, copy; "Mark as read", and chapters count as read after 20 s and reaching the end. "Yours" page: counts, backups (file, text, paste), reminders, automatic copies, notes and highlights. Tests in `tests/user.test.ts` (fake-indexeddb): restoring an Android backup writes the same back, twice adds nothing twice, a damaged file changes nothing.
- Plans in backups: plan keys are kept as they are, since the web app has no plans yet; when plans arrive, filter days against each plan's length as restoreBackup does.

- Share codes: `web/src/lib/user/share.ts` reads and writes `gecko-study:` codes and files exactly as lib/data/study_share.dart; every ready-made study on docs/studies.html opens with nothing skipped (tests/share.test.ts). Yours: open a study (also from a link ending in `#gecko-study:...`), reading lists, share a list or notes (share sheet or copy).
- Addresses (owner's choice, 2026-12-10): the landing page is at `/` (web/landing/), the study Bible at `/StudyBible/` (vite `base`, `web/src/lib/base.ts`; output in dist/StudyBible). Chapters are `/StudyBible/read/<code>/<chapter>`, Yours is `/StudyBible/mine`; those go through the Worker, which answers with the app's page. `/studybible` in any case is sent on by the landing 404 page. The owner is buying branded4life.net; once it is in the Cloudflare account, add `"routes": [{ "pattern": "branded4life.net", "custom_domain": true }, { "pattern": "www.branded4life.net", "custom_domain": true }]` to web/wrangler.jsonc. Notes saved in the browser stay with the address they were made at (browsers keep data per site), so tell readers on workers.dev to save a backup before moving.

- Android download: `.github/workflows/apk-to-r2.yml` copies the latest release's APK into the R2 bucket `branded-4-life-files` (`android/branded-4-life.apk`, with `android/latest.json` naming the tag) after each Build on main, on a release, daily and by hand. The Worker serves it at `/download/android` (resumable downloads; before the first copy it sends people to the GitHub release page). The landing page links there. The Website workflow creates the bucket before publishing, since the Worker binds it.
- Domain: branded4life.net and www are Worker custom domains (web/wrangler.jsonc `routes`). Email is at IONOS; its MX and TXT records live in Cloudflare DNS.
- GitHub rule (owner): no mention of Claude or Anthropic in commits, branches or pull requests. Work on the `website` branch; commit as GhostKrampus <GhostKrampus@users.noreply.github.com>.
- Search (Step 3): a Search tab (`/StudyBible/search`, `web/src/lib/Search.svelte`, `search.ts`, `feelings.ts`) with what lib/search_screen.dart has: go to a typed reference, books, feelings with their passages, the urgent help card with the app's helplines (country from Cloudflare, else the browser language), people and places (tap opens the first verse naming them), your notes, Easton's and Smith's dictionaries, and verses with the same rules as find() (each word at a word start, whole words and the phrase rank first, scope chips). Verses come from a word index made by the build (`search/`); `tests/search.test.ts` checks it finds the same verses in the same order as reading every verse. With a phrase spread over more than 40 books it finds the same verses but cannot rank the exact phrase first ("Best 200 of about N").
- Finding by meaning: `web/src/lib/meaning.ts` ports lib/data/meaning.dart and reads assets/meaning.bin, which the build gzips to data/meaning.bin.gz (7.7 MB). It is fetched only once the reader taps "Also find verses close in meaning", then every search uses it (a localStorage flag remembers this). Lower case goes letter by letter as in Dart, so a final capital sigma becomes σ. `tests/meaning.test.ts` checks the app's fixture (word pieces and the best verses).
- Search gaps: names and dictionary entries by meaning, stories told side by side (needs the compare page), a page for each person or place.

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
