// How the admin page says days and times.

export const DAY_MS = 86_400_000;

/** A UTC day (since 1970-01-01), short: "Sep 5". */
export function shortDay(epochDay: number): string {
  return new Date(epochDay * DAY_MS).toLocaleDateString(undefined, {
    month: "short",
    day: "numeric",
    timeZone: "UTC",
  });
}

/** "3d ago" for anything recent, a date past a month. */
export function ago(ms: number): string {
  if (ms <= 0) return "never";
  const days = Math.floor((Date.now() - ms) / DAY_MS);
  if (days <= 0) return "today";
  if (days === 1) return "yesterday";
  if (days < 30) return `${days}d ago`;
  return new Date(ms).toLocaleDateString(undefined, {
    month: "short",
    day: "numeric",
    year: "numeric",
  });
}

/** How long, short: "340ms", "2.4s", "1h 5m". */
export function formatMs(ms: number): string {
  if (ms < 1000) return `${Math.round(ms)}ms`;
  const s = ms / 1000;
  if (s < 60) return `${s.toFixed(s < 10 ? 1 : 0)}s`;
  const m = Math.floor(s / 60);
  if (m < 60) return `${m}m ${Math.round(s % 60)}s`;
  return `${Math.floor(m / 60)}h ${m % 60}m`;
}
