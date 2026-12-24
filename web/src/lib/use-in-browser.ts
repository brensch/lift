import { useSyncExternalStore } from "react";

const never = () => () => {};

/** Something only the browser knows, `before` it is known: in the HTML the
 *  build writes, and while the page is taking that over. */
export function useInBrowser<T extends string | boolean>(read: () => T, before: T): T {
  return useSyncExternalStore(never, read, () => before);
}
