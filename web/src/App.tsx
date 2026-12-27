import { lazy, Suspense, useState, type ReactNode } from "react";
import { Navigate, Routes, Route, useLocation } from "react-router-dom";
import { AuthContext, type AuthContextValue } from "@/lib/auth-context";
import { Layout } from "@/components/layout";
import { HomePage } from "@/pages/home";
import { NotFoundPage } from "@/pages/not-found";
import { hasStored } from "@/lib/stored";

// The landing page is all a first visitor downloads. Every other page, and
// signing in with the API client it needs, is fetched when it is opened.
const AuthProvider = lazy(() => import("@/lib/auth").then((m) => ({ default: m.AuthProvider })));
const PrivacyPage = lazy(() => import("@/pages/privacy").then((m) => ({ default: m.PrivacyPage })));
const ChangesPage = lazy(() => import("@/pages/changes").then((m) => ({ default: m.ChangesPage })));
const DeleteAccountPage = lazy(() =>
  import("@/pages/delete-account").then((m) => ({ default: m.DeleteAccountPage })),
);
const LoginPage = lazy(() => import("@/pages/login").then((m) => ({ default: m.LoginPage })));
const RecoverPage = lazy(() => import("@/pages/recover").then((m) => ({ default: m.RecoverPage })));
const DashboardPage = lazy(() =>
  import("@/pages/dashboard").then((m) => ({ default: m.DashboardPage })),
);
const AdminPage = lazy(() => import("@/pages/admin").then((m) => ({ default: m.AdminPage })));
const ConnectPage = lazy(() => import("@/pages/connect").then((m) => ({ default: m.ConnectPage })));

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
 *  build's, which writes pages out ahead of time (prerender.tsx). */
export default function App() {
  return (
    <>
      {/* One boundary, always there: following a link keeps the page you're
          on until the next one has arrived whole. */}
      <Suspense fallback={null}>
        <Session>
          <Routes>
            <Route element={<Layout />}>
              <Route path="/" element={<HomePage />} />
              <Route path="/privacy" element={<PrivacyPage />} />
              <Route path="/changes" element={<ChangesPage />} />
              <Route path="/delete-account" element={<DeleteAccountPage />} />
              <Route path="/login" element={<LoginPage />} />
              <Route path="/recover" element={<RecoverPage />} />
              <Route path="/dashboard" element={<DashboardPage key="live" />} />
              <Route path="/demo" element={<DashboardPage key="demo" demo />} />
              <Route path="/admin" element={<AdminPage />} />
              <Route path="/connect" element={<ConnectPage />} />
              {/* Once a page of its own, now the home page's. */}
              <Route path="/bot" element={<Navigate to="/" replace />} />
              <Route path="*" element={<NotFoundPage />} />
            </Route>
          </Routes>
        </Session>
      </Suspense>
    </>
  );
}
