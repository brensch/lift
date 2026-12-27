import { defineConfig, type Plugin } from "vite";
import react from "@vitejs/plugin-react";
import tailwindcss from "@tailwindcss/vite";
import path from "path";
import { readFileSync } from "node:fs";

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
        .replace(/%TITLE%/g, () => esc(c.pages["/"].title))
        .replace(/%DESCRIPTION%/g, () => esc(c.pages["/"].description));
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

export default defineConfig({
  plugins: [react(), tailwindcss(), listingHtml(), preloadFonts()],
  // Every asset its own file: the site's CSP (deploy/Caddyfile) allows no
  // font inside the stylesheet, and a picture there is fetched by everyone.
  // The manifest says which files a page's code is in (scripts/prerender.mjs).
  build: { assetsInlineLimit: 0, manifest: true },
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
