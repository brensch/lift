import { StrictMode } from "react";
import { createRoot } from "react-dom/client";
import "./index.css";
import App from "./App.tsx";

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

createRoot(document.getElementById("root")!).render(
  <StrictMode>
    <App />
  </StrictMode>,
);
