import type { AuthFailureReason } from "../gen/workout/v1/auth_pb.ts";

/** A passkey step that failed in a way the browser has no error for. */
export class CeremonyError extends Error {
  readonly reason: keyof typeof AuthFailureReason;

  constructor(message: string, reason: keyof typeof AuthFailureReason) {
    super(message);
    this.reason = reason;
  }
}

/**
 * Why the browser's half of a passkey ceremony failed, in the server's fixed
 * reasons and never the browser's words, which could hold anything.
 */
export function failureReason(err: unknown): keyof typeof AuthFailureReason {
  if (err instanceof CeremonyError) return err.reason;
  if (!(err instanceof DOMException)) return "OTHER";
  switch (err.name) {
    // Also what a browser says when no passkey was there to offer: it won't
    // tell a page which.
    case "NotAllowedError":
    case "AbortError":
      return "CANCELLED";
    case "TimeoutError":
      return "TIMEOUT";
    case "NotSupportedError":
      return "UNSUPPORTED";
    default:
      return "PLATFORM_ERROR";
  }
}

/**
 * Runs the browser's half of a ceremony. Failing there, the server would see
 * a start and no finish, so `report` tells it why, best effort: the error
 * goes on to the caller either way, without waiting for it.
 */
export async function reportingFailure<T>(
  report: (reason: keyof typeof AuthFailureReason) => Promise<unknown>,
  ceremony: () => Promise<T>,
): Promise<T> {
  try {
    return await ceremony();
  } catch (err) {
    report(failureReason(err)).catch(() => {});
    throw err;
  }
}
