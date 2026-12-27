import { createGrpcWebTransport } from "@connectrpc/connect-web";
import { createClient } from "@connectrpc/connect";
import { AuthFailureReason, AuthService } from "@/gen/workout/v1/auth_pb";

// Only the calls signing in needs are here. Each service's messages are code of
// their own, so a page's other calls have a file each (admin-client.ts and the
// like), fetched with that page.
export const transport = createGrpcWebTransport({
  // The build, writing pages out, calls nothing.
  baseUrl: typeof window === "undefined" ? "" : window.location.origin,
  // An analytics label only: lets the server split sign-in attempts by platform.
  interceptors: [
    (next) => (req) => {
      req.header.set("x-platform", "web");
      return next(req);
    },
  ],
});

export const authClient = createClient(AuthService, transport);

export function authHeaders(token: string) {
  return { headers: { "x-session-token": token } };
}

/** Why the passkey ceremony `attemptId` died in the browser. */
export function reportFailure(attemptId: string, reason: keyof typeof AuthFailureReason) {
  return authClient.reportAuthFailure({ attemptId, reason: AuthFailureReason[reason] });
}
