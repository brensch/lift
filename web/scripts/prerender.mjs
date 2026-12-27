// Gives every page its own file in dist/: /privacy is privacy.html, and any
// address that isn't a page is 404.html (deploy/Caddyfile serves them so).
// Each has its own title and description (store/listing.yaml, website_pages),
// and the pages there are to read have all their words in them, drawn by the
// site's own code (src/prerender.tsx). Writes sitemap.xml too.
// The rest are drawn by the browser, once their code is there: each asks for it
// with the page, not once the site's own script has run and asked in turn.
// Run after both of the build's `vite build`s.
import { readFileSync, rmSync, writeFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const SITE = "https://schlift.com";
/** The pages that say the same to everyone. The rest need the visitor. */
const TO_READ = new Set(["/", "/changes", "/privacy", "/delete-account", "*"]);

/** The code each of the others is drawn by, beyond what every page loads: its
 *  route's in src/App.tsx, and signing in where it needs it. */
const CODE = {
  "/login": ["src/lib/auth.tsx", "src/pages/login.tsx"],
  "/recover": ["src/lib/auth.tsx", "src/pages/recover.tsx"],
  "/dashboard": ["src/lib/auth.tsx", "src/pages/dashboard.tsx", "src/lib/dashboard-data.ts"],
  "/demo": ["src/pages/dashboard.tsx"],
  "/admin": ["src/lib/auth.tsx", "src/pages/admin.tsx"],
  "/connect": ["src/lib/auth.tsx", "src/pages/connect.tsx"],
};

const web = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const dist = resolve(web, "dist");
const { render } = await import(resolve(web, "dist-ssr/prerender.js"));
const read = (file) => JSON.parse(readFileSync(resolve(web, "src/generated", file), "utf8"));
const { pages, name } = read("content.json");
const latest = read("latest.json");
const template = readFileSync(resolve(dist, "index.html"), "utf8");

const manifestFile = resolve(dist, ".vite/manifest.json");
const manifest = JSON.parse(readFileSync(manifestFile, "utf8"));

/** The files `sources` are in, and all that those import. */
function filesOf(sources, found = new Set()) {
  for (const source of sources) {
    const chunk = manifest[source];
    if (!chunk) throw new Error(`${source} has no file of its own in the build`);
    if (found.has(chunk.file)) continue;
    found.add(chunk.file);
    filesOf(chunk.imports ?? [], found);
  }
  return found;
}
/** What every page loads already: index.html's own script. */
const everywhere = filesOf(["index.html"]);

const esc = (s) => s.replace(/&/g, "&amp;").replace(/"/g, "&quot;").replace(/</g, "&lt;");

/** `html` with the one match of `pattern` replaced: a tag that has gone from
 *  index.html fails the build. */
function put(html, pattern, replacement) {
  if (html.match(new RegExp(pattern, "g"))?.length !== 1) {
    throw new Error(`index.html should have one ${pattern}`);
  }
  return html.replace(pattern, () => replacement);
}

/** What the app is, for search engines, on the home page. */
const ABOUT = {
  "@context": "https://schema.org",
  "@type": "MobileApplication",
  name,
  alternateName: "Schlift",
  description: pages["/"].description,
  url: `${SITE}/`,
  image: `${SITE}/generated/icon-512.png`,
  applicationCategory: "HealthApplication",
  operatingSystem: "iOS, Android, watchOS, Wear OS",
  offers: { "@type": "Offer", price: "0", priceCurrency: "USD" },
  sameAs: [
    "https://apps.apple.com/us/app/schlift/id6761754276",
    "https://play.google.com/store/apps/details?id=com.brensch.schlift",
  ],
};

for (const [path, page] of Object.entries(pages)) {
  const [title, description] = [esc(page.title), esc(page.description)];
  let html = template;
  html = put(html, /<title>[^<]*<\/title>/, `<title>${title}</title>`);
  html = put(
    html,
    /<meta name="description"[^>]*>/,
    page.private
      ? '<meta name="robots" content="noindex" />'
      : `<meta name="description" content="${description}" />`,
  );
  html = put(
    html,
    /<link rel="canonical"[^>]*>/,
    page.private ? "" : `<link rel="canonical" href="${SITE}${path}" />`,
  );
  html = put(
    html,
    /<meta property="og:title"[^>]*>/,
    `<meta property="og:title" content="${title}" />`,
  );
  html = put(
    html,
    /<meta property="og:description"[^>]*>/,
    `<meta property="og:description" content="${description || esc(pages["/"].description)}" />`,
  );
  html = put(
    html,
    /<meta property="og:url"[^>]*>/,
    `<meta property="og:url" content="${SITE}${path === "*" ? "/" : path}" />`,
  );
  if (path === "/") {
    const about = JSON.stringify(ABOUT).replace(/</g, "\\u003c");
    html = put(html, /<\/head>/, `<script type="application/ld+json">${about}</script></head>`);
  }
  if (TO_READ.has(path)) {
    const body = await render(path === "*" ? "/404" : path);
    if (!/<h1\b/.test(body)) throw new Error(`${path} came out without its heading`);
    if (/<script\b/.test(body)) throw new Error(`${path} has a script in it, which the CSP stops`);
    html = put(html, /<div id="root"><\/div>/, `<div id="root" data-page="${path}">${body}</div>`);
  } else {
    const code = CODE[path];
    if (!code) throw new Error(`${path} is neither in TO_READ nor in CODE`);
    const links = [...filesOf(code)]
      .filter((file) => !everywhere.has(file))
      .map((file) => `<link rel="modulepreload" crossorigin href="/${file}">`);
    html = put(html, /<\/head>/, `${links.join("")}</head>`);
  }
  const file = path === "/" ? "index" : path === "*" ? "404" : path.slice(1);
  writeFileSync(resolve(dist, `${file}.html`), html);
}

const urls = Object.entries(pages)
  .filter(([, page]) => !page.private)
  .map(([path]) => {
    // Only the change log's date is known.
    const when = path === "/changes" && latest ? `<lastmod>${latest.date}</lastmod>` : "";
    return `  <url><loc>${SITE}${path}</loc>${when}</url>\n`;
  });
writeFileSync(
  resolve(dist, "sitemap.xml"),
  `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${urls.join("")}</urlset>\n`,
);
rmSync(resolve(web, "dist-ssr"), { recursive: true });
rmSync(dirname(manifestFile), { recursive: true });
console.log(`wrote ${Object.keys(pages).length} pages and the sitemap in dist`);
