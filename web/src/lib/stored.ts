/** Whether this browser has stored anything at all: a session is one such
 *  thing, and lib/auth.tsx is who reads it. */
export function hasStored(): boolean {
  try {
    return localStorage.length > 0;
  } catch {
    return false;
  }
}
