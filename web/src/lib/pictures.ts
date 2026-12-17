// The synced pictures (scripts/sync-content.mjs), by file name, at the
// addresses the build gives them.
const URLS = import.meta.glob<string>("../generated/pictures/*", {
  eager: true,
  query: "?url",
  import: "default",
});

export function pictureUrl(file: string): string {
  return URLS[`../generated/pictures/${file}`];
}

/** The Android status bar drawn over a phone capture's empty top. */
export const STATUS_BAR = pictureUrl("status_android.svg");
