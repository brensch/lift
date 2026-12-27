const RELOADED_KEY = "schlift_reloaded_at";

/** Code a page can't be drawn without, as it arrives. When it can't be
 *  fetched, that is most often a tab left open over a deploy, asking for a
 *  file the new build no longer has, and loading the page again gets the new
 *  one. Once a minute at most, so one that is truly missing can't keep
 *  reloading.
 *
 *  Only for code the page needs: an extra's failure (lib/use-is-admin.ts) is
 *  no reason to take the page away from someone using it. */
export function pageCode<T>(code: Promise<T>): Promise<T> {
  return code.catch((err: unknown) => {
    const last = Number(sessionStorage.getItem(RELOADED_KEY));
    if (Date.now() - last < 60_000) throw err;
    sessionStorage.setItem(RELOADED_KEY, String(Date.now()));
    window.location.reload();
    // Never settles: what is on screen stays until the new page is here.
    return new Promise<never>(() => {});
  });
}
