import { lazy, useState, type ReactNode } from "react";
import { Navigate, Routes, Route, useLocation } from "react-router-dom";
import { AuthContext, type AuthContextValue } from "@/lib/auth-context";
import { Layout } from "@/components/layout";
import { HomePage } from "@/pages/home";
import { NotFoundPage } from "@/pages/not-found";
import { pageCode } from "@/lib/page-code";
import { hasStored } from "@/lib/stored";

// The landing page is all a first visitor downloads. Every other page, and
// signing in with the API client it needs, is fetched when it is opened.
const AuthProvider = lazy(() =>
  pageCode(import("@/lib/auth")).then((m) => ({ default: m.AuthProvider })),
);
const PrivacyPage = lazy(() =>
  pageCode(import("@/pages/privacy")).then((m) => ({ default: m.PrivacyPage })),
);
const ChangesPage = lazy(() =>
  pageCode(import("@/pages/changes")).then((m) => ({ default: m.ChangesPage })),
);
const DeleteAccountPage = lazy(() =>
  pageCode(import("@/pages/delete-account")).then((m) => ({ default: m.DeleteAccountPage })),
);
const LoginPage = lazy(() =>
  pageCode(import("@/pages/login")).then((m) => ({ default: m.LoginPage })),
);
const RecoverPage = lazy(() =>
  pageCode(import("@/pages/recover")).then((m) => ({ default: m.RecoverPage })),
);
// Your own dashboard loads your training as soon as it is drawn, so the code
// for that comes with the page. The demo calls nothing, and does without.
const DashboardPage = lazy(() =>
  pageCode(Promise.all([import("@/pages/dashboard"), import("@/lib/dashboard-data")])).then(
    ([m]) => ({ default: m.DashboardPage }),
  ),
);
const DemoPage = lazy(() =>
  pageCode(import("@/pages/dashboard")).then((m) => ({ default: m.DashboardPage })),
);
const AdminPage = lazy(() =>
  pageCode(import("@/pages/admin")).then((m) => ({ default: m.AdminPage })),
);
const ConnectPage = lazy(() =>
  pageCode(import("@/pages/connect")).then((m) => ({ default: m.ConnectPage })),
);

/** Pages that only read: for a visitor who isn't signed in, they need none of
 *  the sign-in code. */
const READING_PAGES = new Set(["/", "/privacy", "/changes", "/demo"]);

const SIGNED_OUT: AuthContextValue = {
  user: null,
  loading: false,
  login: () => Promise.reject(new Error("Sign in from /login.")),
  logout: () => Promise.resolve(),
};

/** Who is signed in. Once a page has needed the real answer it stays. */
function Session({ children }: { children: ReactNode }) {
  const { pathname } = useLocation();
  const [needed, setNeeded] = useState(() => hasStored() || !READING_PAGES.has(pathname));
  if (!needed && !READING_PAGES.has(pathname)) setNeeded(true);
  return needed ? (
    <AuthProvider>{children}</AuthProvider>
  ) : (
    <AuthContext value={SIGNED_OUT}>{children}</AuthContext>
  );
}

/** The site, inside whichever router: the browser's (main.tsx), or the
 *  build's, which writes pages out ahead of time (prerender.tsx).
 *
 *  No Suspense round it. The router moves between pages in a transition, so
 *  the page you're on stays until the next one's code is here. And the first
 *  page is drawn as soon as its code is: after an empty fallback React holds
 *  the page back for 300 ms. */
export default function App() {
  return (
    <Session>
      <Routes>
        <Route element={<Layout />}>
          <Route path="/" element={<HomePage />} />
          <Route path="/privacy" element={<PrivacyPage />} />
          <Route path="/changes" element={<ChangesPage />} />
          <Route path="/delete-account" element={<DeleteAccountPage />} />
          <Route path="/login" element={<LoginPage />} />
          <Route path="/recover" element={<RecoverPage />} />
          <Route path="/dashboard" element={<DashboardPage />} />
          <Route path="/demo" element={<DemoPage demo />} />
          <Route path="/admin" element={<AdminPage />} />
          <Route path="/connect" element={<ConnectPage />} />
          {/* Once a page of its own, now the home page's. */}
          <Route path="/bot" element={<Navigate to="/" replace />} />
          <Route path="*" element={<NotFoundPage />} />
        </Route>
      </Routes>
    </Session>
  );
}
