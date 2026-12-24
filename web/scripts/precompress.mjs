// Compresses the built site's text once, as small as it goes: a .br and a .gz
// beside each file in dist/. Caddy serves these (deploy/Caddyfile,
// `precompressed`) instead of compressing the same bytes for every visitor,
// and compresses a file itself when they aren't there.
// Run after `vite build` and scripts/prerender.mjs.
import { readdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { brotliCompressSync, constants, gzipSync } from "node:zlib";

const dist = resolve(dirname(fileURLToPath(import.meta.url)), "..", "dist");
const texts = readdirSync(dist, { recursive: true, encoding: "utf8" }).filter((name) =>
  /\.(html|js|css|svg|txt|xml)$/.test(name),
);
for (const name of texts) {
  const file = resolve(dist, name);
  const text = readFileSync(file);
  writeFileSync(`${file}.gz`, gzipSync(text, { level: 9 }));
  writeFileSync(
    `${file}.br`,
    brotliCompressSync(text, { params: { [constants.BROTLI_PARAM_QUALITY]: 11 } }),
  );
}
console.log(`compressed ${texts.length} files in dist`);
