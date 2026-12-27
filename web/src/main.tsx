import { StrictMode } from "react";
import { createRoot, hydrateRoot } from "react-dom/client";
import { BrowserRouter } from "react-router-dom";
import "./index.css";
import App from "./App.tsx";
import { hasStored } from "./lib/stored.ts";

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
