# Schlift — website

The React + Vite site: the landing page (`/`), the signed-in dashboard (`/dashboard`) and its demo (`/demo`),
the admin page (`/admin`), and the privacy and delete-account pages the stores
link to.

`bun run dev` and `bun run build` first run `scripts/sync-content.mjs`, which
copies the store listing, the template library, the latest release notes and
the screenshots out of the repo, so the site says what the store says.

The landing page is what a visitor downloads; every other page, and the API
client, is fetched when it is opened (`src/App.tsx`). Its pictures and fonts
are small copies in `src/assets/`, made by `make web-assets` and committed.
The build writes each page to a file of its own (`scripts/prerender.mjs`), with
its title and description from `website_pages` in `store/listing.yaml` and, for
the pages that say the same to everyone, all of its words: search engines and AI
mostly don't run the site's script. The browser then takes that page over
(`src/main.tsx`), so what it draws first must match what the build drew: read
anything only the browser knows through `useInBrowser`. A new page needs a route
in `src/App.tsx` and an entry in `website_pages`, or it is a 404.
After that, `scripts/precompress.mjs` writes a `.br` and a `.gz` beside each
text file, for Caddy.

See [`docs/makefile.md`](../docs/makefile.md) for running it against a local
backend and [`docs/linting.md`](../docs/linting.md) for its checks.
