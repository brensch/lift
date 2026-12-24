import { useEffect } from "react";
import { pageHead } from "@/content";

/** Keeps the tab's title, and what the page says of itself, in step with the
 *  page as links are followed. The first page's came with its HTML
 *  (scripts/prerender.mjs). */
export function usePageHead(path: string) {
  useEffect(() => {
    const { title, description } = pageHead(path);
    document.title = title;
    document.querySelector('meta[name="description"]')?.setAttribute("content", description);
    document
      .querySelector('link[rel="canonical"]')
      ?.setAttribute("href", `https://schlift.com${path}`);
  }, [path]);
}
