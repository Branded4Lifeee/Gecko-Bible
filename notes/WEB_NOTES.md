# Web version: where it stands

## Done
- Step 0: `web/` (Svelte 5, Vite), the aurora backdrop, the four looks, the UK gate Worker, the limits check, tests (Vitest), and `.github/workflows/web.yml` to publish to Cloudflare.

## One-time setup on a phone (owner)
1. In the Cloudflare dashboard open Manage account > Account API tokens (or My profile > API tokens), Create token, pick the "Edit Cloudflare Workers" template, Create, and copy the token.
2. Copy the Account ID from the Workers and Pages overview page (right side, or the account menu).
3. On GitHub open the repository > Settings > Secrets and variables > Actions > New repository secret. Add `CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID`.
4. Re-run the latest "Website" workflow (Actions tab > Website > Re-run). The address appears in the run's summary.

## Not done
- Everything from step 1 on (see the brief's order of work).

## Running it
`cd web && npm ci && npm run dev` (copies fonts and icons from `assets/` and `docs/site/img/`). `npm test`, `npm run check`, `npm run build`.
