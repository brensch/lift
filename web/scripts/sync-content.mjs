// Pulls everything the landing page says and shows out of the repo, so the
// site can never drift from the store listing. Nothing is parsed out of
// prose: the YAML holds typed pieces and this passes them through.
//   store/listing.yaml           -> src/generated/content.json
//   app/copy.yaml                -> the same (the bot section's words, which
//                                   are the app's setup's)
//   changes/<version>.md         -> src/generated/latest.json (the newest
//                                   release, for the home page) and
//                                   changelog.json (all, for /changes)
//   store/screenshots/raw/*.png  -> src/generated/pictures/, as the small
//   store/screenshots/features/     copies in src/assets/pictures
//   public/dashboard-preview.png    (scripts/web_assets.py)
//   store/art/status_android.svg -> src/generated/pictures/ (over the
//                                   screenshots' status bar band)
//   marketing/schlift-square-512 -> public/generated/icon-512.png (apple-touch-icon)
//   marketing/feature_graphic    -> public/generated/og.png
// Runs before `vite dev` and `vite build` (see package.json). Generated
// paths are gitignored.
import { createHash } from "node:crypto";
import { readFileSync, writeFileSync, mkdirSync, copyFileSync, readdirSync, rmSync } from "node:fs";
import { basename, resolve, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { parse } from "yaml";

const here = dirname(fileURLToPath(import.meta.url));
const repo = resolve(here, "..", "..");
const web = resolve(here, "..");

const listing = parse(readFileSync(resolve(repo, "store/listing.yaml"), "utf8"));
// The bot section says what the app's setup says.
const bot = parse(readFileSync(resolve(repo, "app/copy.yaml"), "utf8")).onboarding.bot;

// A feature's picture, as the store framer names it
// (scripts/frame_store_screenshots.py, feature_slug).
const featureSlug = (label) =>
  label
    .toLowerCase()
    .replace(/[^a-z0-9]/g, "_")
    .replace(/^_+|_+$/g, "");
const features = listing.other_features?.items ?? [];

// The change log: every release and everything that changed in it, newest
// first (changes/<version>.md: its date, then one `- ` line per change; see
// scripts/changes.py). next.md, what hasn't shipped, is not shown.
const changesDir = resolve(repo, "changes");
const byVersion = (a, b) => {
  const pa = a.split(".").map(Number),
    pb = b.split(".").map(Number);
  for (let i = 0; i < 3; i++) if (pa[i] !== pb[i]) return pb[i] - pa[i];
  return 0;
};
const changelog = readdirSync(changesDir)
  .filter((f) => /^\d+\.\d+\.\d+\.md$/.test(f))
  .map((f) => f.replace(/\.md$/, ""))
  .sort(byVersion)
  .map((version) => {
    const [date, ...rest] = readFileSync(resolve(changesDir, `${version}.md`), "utf8")
      .trim()
      .split("\n");
    return {
      version,
      date: date.trim(),
      changes: rest.filter((l) => l.startsWith("- ")).map((l) => l.slice(2).trim()),
    };
  });

const shots = (listing.screenshots ?? []).filter((s) => s.file);

const gen = resolve(web, "public/generated");
mkdirSync(gen, { recursive: true });
// Pictures are imported from here (src/components/picture.tsx), so each is
// served under a name with its hash in it and can be cached for good.
const pictures = resolve(web, "src/generated/pictures");
rmSync(pictures, { recursive: true, force: true });
mkdirSync(pictures, { recursive: true });
const small = resolve(web, "src/assets/pictures");
const made = JSON.parse(readFileSync(resolve(small, "pictures.json"), "utf8"));

/** A picture by its path in the repo: its size, and the files to serve it
 *  from. Its small copies if they were made from it as it is now, else the
 *  picture itself, big but never out of date. */
function picture(path) {
  const bytes = readFileSync(resolve(repo, path));
  // A PNG's width and height, at their fixed place in its first chunk.
  const [width, height] = [bytes.readUInt32BE(16), bytes.readUInt32BE(20)];
  const copies = made[path];
  if (copies?.sha256 === createHash("sha256").update(bytes).digest("hex")) {
    for (const file of copies.files.flatMap((f) => [f.file, f.avif])) {
      copyFileSync(resolve(small, file), resolve(pictures, file));
    }
    return { width, height, files: copies.files };
  }
  console.warn(`${path} has no small copies of it as it is now: run \`make web-assets\``);
  copyFileSync(resolve(repo, path), resolve(pictures, basename(path)));
  return { width, height, files: [{ file: basename(path), width }] };
}

const content = {
  name: listing.name,
  tagline: listing.tagline,
  promotionalText: listing.promotional_text,
  // Typed pieces, straight from the YAML. The stores get them composed into
  // one description (scripts/check_store_text.py); the site gets them as is.
  testimonialsHeading: listing.testimonials_heading ?? "",
  testimonials: (listing.testimonials ?? []).map((t) => ({
    quote: String(t.quote),
    name: String(t.name),
  })),
  otherFeatures: {
    heading: listing.other_features?.heading ?? "",
    items: features.map((i) => ({
      label: String(i.label),
      text: String(i.text),
      picture: picture(`store/screenshots/features/${featureSlug(String(i.label))}.png`),
    })),
    more: (listing.other_features?.more ?? []).map((line) =>
      String(line).replace("{watches}", listing.watch_names?.website ?? "watch"),
    ),
  },
  website: {
    ...listing.website,
    bot_heading: bot.title,
    bot_text: `${bot.body}\n\n${listing.website.bot_more}`,
    bot_claude: bot.add_to_claude,
    bot_claude_free: bot.claude_free,
    bot_other: bot.other_ai,
    bot_other_note: bot.other_ai_note,
  },
  pages: Object.fromEntries(
    Object.entries(listing.website_pages).map(([path, page]) => [
      path,
      {
        title: String(page.title ?? listing.name),
        description: String(page.description ?? ""),
        private: page.private === true,
      },
    ]),
  ),
  botDemo: {
    title: String(listing.bot_demo?.title ?? ""),
    messages: (listing.bot_demo?.messages ?? []).map((m) =>
      m.tool
        ? { kind: "tool", tool: String(m.tool), text: String(m.text ?? "") }
        : m.you
          ? { kind: "you", text: String(m.you) }
          : { kind: "bot", text: String(m.bot ?? "") },
    ),
  },
  // The store's slides that are a capture; the drawn ones (words, a chat, a
  // grid of features) are only for the stores.
  screenshots: shots.map((s) => ({
    picture: picture(`store/screenshots/raw/${s.file}`),
    // A watch slide's Apple Watch capture, which the site shows under it.
    applePicture: s.apple_file ? picture(`store/screenshots/raw/${s.apple_file}`) : null,
    title: s.site_title ?? s.title,
    subtitle: s.subtitle ?? "",
    device: s.device ?? "phone",
  })),
  dashboard: picture("web/public/dashboard-preview.png"),
};

const write = (file, value) =>
  writeFileSync(resolve(web, "src/generated", file), JSON.stringify(value, null, 2) + "\n");
write("content.json", content);
write("latest.json", changelog[0] ?? null);
write("changelog.json", changelog);

copyFileSync(
  resolve(repo, "store/art/status_android.svg"),
  resolve(pictures, "status_android.svg"),
);
copyFileSync(resolve(repo, "marketing/schlift-square-512.png"), resolve(gen, "icon-512.png"));

// Tab favicon: the app icon (scripts/render_brand.py), same geometry on its
// 100 grid: the end of a loaded bar, plates stepping up toward the middle,
// each drawn under the heavier one after it. Opaque, so it reads the same on
// light and dark tabs.
const favicon = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">
<rect width="100" height="100" fill="#DBDAD2"/>
<rect x="14" y="47" width="52" height="6" rx="1" fill="#111111"/><rect x="60" y="48" width="40" height="4" fill="#111111"/>
<rect x="22" y="41" width="5" height="18" rx="1.5" fill="#111111"/><rect x="26.7" y="35" width="7.3" height="30" rx="1.5" fill="#111111"/>
<rect x="33.7" y="23" width="9.3" height="54" rx="1.5" fill="#FF4F00"/>
<rect x="42.7" y="15" width="10.3" height="70" rx="1.5" fill="#111111"/><rect x="52.7" y="15" width="10.3" height="70" rx="1.5" fill="#111111"/>
</svg>
`;
writeFileSync(resolve(gen, "favicon.svg"), favicon);
copyFileSync(resolve(repo, "marketing/feature_graphic.png"), resolve(gen, "og.png"));
console.log(
  `synced listing (${content.screenshots.length} slides, ${changelog.length} releases, latest ${changelog[0]?.version ?? "none"}) into web/src/generated + web/public/generated`,
);
