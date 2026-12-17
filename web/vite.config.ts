import { defineConfig, type Plugin } from "vite";
import react from "@vitejs/plugin-react";
import tailwindcss from "@tailwindcss/vite";
import path from "path";
import { readdirSync, readFileSync, writeFileSync } from "node:fs";
import { brotliCompressSync, constants, gzipSync } from "node:zlib";

// index.html placeholders come from the same generated content as the page
// (scripts/sync-content.mjs runs before dev and build).
function listingHtml() {
  return {
    name: "listing-html",
    transformIndexHtml(html: string) {
      const c = JSON.parse(
        readFileSync(path.resolve(__dirname, "src/generated/content.json"), "utf8"),
      );
      const esc = (s: string) =>
        String(s).replace(/&/g, "&amp;").replace(/"/g, "&quot;").replace(/</g, "&lt;");
      return html
        .replace(/%NAME%/g, esc(c.name))
        .replace(/%TAGLINE%/g, esc(c.tagline))
        .replace(/%PROMO%/g, esc(c.promotionalText));
    },
  };
}

// The fonts the top of the landing page is set in, asked for with the page
// rather than once the stylesheet and the script have run.
const FIRST_FONTS = ["SpaceMono-Bold-wordmark", "DMSans-Regular", "DMSans-SemiBold", "DMSans-Bold"];

function preloadFonts(): Plugin {
  return {
    name: "preload-fonts",
    transformIndexHtml: {
      order: "post",
      handler(_html, { bundle }) {
        const files = Object.keys(bundle ?? {});
        return FIRST_FONTS.flatMap((font) => {
          // <font>-<hash>.woff2; the hash is 8 long, so never <font>-ext-….
          const file = files.find((f) => new RegExp(`/${font}-[\\w-]{8}\\.woff2$`).test(f));
          if (!file) return [];
          return {
            tag: "link",
            attrs: {
              rel: "preload",
              as: "font",
              type: "font/woff2",
              href: `/${file}`,
              crossorigin: "",
            },
            injectTo: "head" as const,
          };
        });
      },
    },
  };
}

// Text compressed once, as small as it goes, beside each file: Caddy serves
// these (deploy/Caddyfile, `precompressed`) instead of compressing the same
// bytes for every visitor.
function precompress(): Plugin {
  let out = "";
  return {
    name: "precompress",
    apply: "build",
    configResolved(config) {
      out = path.resolve(config.root, config.build.outDir);
    },
    closeBundle() {
      for (const name of readdirSync(out, { recursive: true, encoding: "utf8" })) {
        if (!/\.(html|js|css|svg)$/.test(name)) continue;
        const file = path.join(out, name);
        const text = readFileSync(file);
        writeFileSync(`${file}.gz`, gzipSync(text, { level: 9 }));
        writeFileSync(
          `${file}.br`,
          brotliCompressSync(text, { params: { [constants.BROTLI_PARAM_QUALITY]: 11 } }),
        );
      }
    },
  };
}

export default defineConfig({
  plugins: [react(), tailwindcss(), listingHtml(), preloadFonts(), precompress()],
  // Every asset its own file: the site's CSP (deploy/Caddyfile) allows no
  // font inside the stylesheet, and a picture there is fetched by everyone.
  build: { assetsInlineLimit: 0 },
  resolve: {
    alias: {
      "@": path.resolve(__dirname, "./src"),
    },
  },
  server: {
    proxy: {
      // gRPC-Web service calls
      "/workout.v1.": {
        target: "http://127.0.0.1:50051",
        changeOrigin: true,
      },
      // Health check + assetlinks
      "/api": {
        target: "http://127.0.0.1:50051",
        changeOrigin: true,
      },
      "/.well-known": {
        target: "http://127.0.0.1:50051",
        changeOrigin: true,
      },
    },
  },
});
