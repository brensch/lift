// Draws a page to HTML at build time (scripts/prerender.mjs), so that what
// it says is in the file itself: most of what reads the web for search
// engines and AI doesn't run the site's script.
import { StrictMode } from "react";
import { prerender } from "react-dom/static.edge";
import { StaticRouter } from "react-router-dom";
import App from "./App.tsx";

export async function render(path: string): Promise<string> {
  // Not thrown from inside onError: React would draw the page again, for ever.
  const errors: unknown[] = [];
  const { prelude } = await prerender(
    <StrictMode>
      <StaticRouter location={path}>
        <App />
      </StaticRouter>
    </StrictMode>,
    {
      // All in its place: a page sent in parts is put together by a script
      // inside it, which the site's CSP doesn't let run.
      progressiveChunkSize: Infinity,
      onError: (error) => {
        errors.push(error);
      },
    },
  );
  const html = await new Response(prelude).text();
  if (errors.length > 0) throw new AggregateError(errors, `${path} could not be drawn`);
  return html;
}
