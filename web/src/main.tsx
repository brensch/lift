import { StrictMode } from "react";
import { createRoot, hydrateRoot } from "react-dom/client";
import { BrowserRouter } from "react-router-dom";
import "./index.css";
import App from "./App.tsx";
import { hasStored } from "./lib/stored.ts";

// A page's code that can't be fetched is most often a tab left open over a
// deploy, asking for a file the new build no longer has. Loading the page
// again gets the new one. Once a minute at most, so one that is truly missing
// can't keep reloading.
const RELOADED_KEY = "schlift_reloaded_at";
window.addEventListener("vite:preloadError", (event) => {
  const last = Number(sessionStorage.getItem(RELOADED_KEY));
  if (Date.now() - last < 60_000) return;
  sessionStorage.setItem(RELOADED_KEY, String(Date.now()));
  event.preventDefault();
  window.location.reload();
});

const root = document.getElementById("root")!;
const page = (
  <StrictMode>
    <BrowserRouter>
      <App />
    </BrowserRouter>
  </StrictMode>
);
// A page the build wrote out (scripts/prerender.mjs) is taken over as it is.
// It was written for someone signed out, at one address: for anyone else, or
// anywhere else, the page is drawn afresh.
if (root.dataset.page === window.location.pathname && !hasStored()) hydrateRoot(root, page);
else createRoot(root).render(page);
