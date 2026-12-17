# Schlift — website

The React + Vite site: the landing page (`/`), the signed-in dashboard (`/dashboard`) and its demo (`/demo`),
the admin page (`/admin`), and the privacy and delete-account pages the stores
link to.

`npm run dev` and `npm run build` first run `scripts/sync-content.mjs`, which
copies the store listing, the template library, the latest release notes and
the screenshots out of the repo, so the site says what the store says.

The landing page is what a visitor downloads; every other page, and the API
client, is fetched when it is opened (`src/App.tsx`). Its pictures and fonts
are small copies in `src/assets/`, made by `make web-assets` and committed.
After a build, `scripts/precompress.mjs` writes a `.br` and a `.gz` beside each
text file, for Caddy.

See [`docs/makefile.md`](../docs/makefile.md) for running it against a local
backend and [`docs/linting.md`](../docs/linting.md) for its checks.
