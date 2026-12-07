// The app's muscle tracker, redrawn with a contrived week: the Home
// screen's "Muscles worked, last 7 days" panel (app/lib/screens/home/
// home_screen.dart, _WeekCell and _MuscleGrid). The muscles three to a row,
// each a small name over a thin bar of the sets done against the 10–20
// band: green inside it, grey under, red over. A muscle still recovering
// shows the hours left beside its name; the suggested workout's muscles are
// named in orange and the rest step back.

const TRACK_MAX = 24;
const LOW = 10;
const HIGH = 20;

/** [muscle, sets this week, hours still recovering, trained by the suggested workout] */
const WEEK: [string, number, number, boolean][] = [
  ["Chest", 3, 0, false],
  ["Back", 12, 24, false],
  ["Traps", 6, 0, false],
  ["Delts", 10.5, 12, false],
  ["Rear delts", 4, 0, false],
  ["Biceps", 4.5, 0, false],
  ["Triceps", 7.5, 12, false],
  ["Quads", 6, 0, true],
  ["Hams", 13.5, 0, true],
  ["Glutes", 18, 0, true],
  ["Adductors", 3, 0, true],
  ["Calves", 0, 0, true],
  ["Core", 1.5, 0, true],
];

const share = (sets: number) => `${(Math.min(sets, TRACK_MAX) / TRACK_MAX) * 100}%`;

export function MuscleTracker() {
  return (
    <div
      role="img"
      aria-label="The app's muscle tracker: sets done in the last seven days for each muscle group against its target range, with the legs picked out as what the suggested workout trains next."
      className="border border-border rounded-md bg-surface overflow-hidden select-none"
    >
      <div className="bg-band px-4 py-2.5 text-sm font-semibold text-muted">
        Muscles worked, last 7 days
      </div>
      <div className="grid grid-cols-3 gap-x-3.5 gap-y-2.5 px-4 py-4">
        {WEEK.map(([muscle, sets, hours, targeted]) => {
          const inBand = sets >= LOW && sets <= HIGH;
          const fill =
            sets > HIGH
              ? "var(--color-danger)"
              : inBand
                ? "var(--color-ok)"
                : "var(--color-border)";
          return (
            <div key={muscle} style={{ opacity: targeted ? 1 : 0.45 }}>
              <div className="flex items-baseline gap-1 text-[13px] font-bold leading-tight">
                <span
                  className="flex-1 truncate"
                  style={{ color: targeted ? "var(--color-primary)" : "var(--color-text)" }}
                >
                  {muscle}
                </span>
                {hours > 0 && (
                  <span
                    className="font-extrabold [font-variant-numeric:tabular-nums]"
                    style={{ color: targeted ? "var(--color-primary)" : "var(--color-muted)" }}
                  >
                    {hours}h
                  </span>
                )}
              </div>
              <span className="relative mt-1 block h-[5px] rounded-sm bg-border/35">
                {/* The 10–20 band, tinted, and the tick at its floor. */}
                <span
                  className="absolute inset-y-0 bg-ok/10"
                  style={{ left: share(LOW), width: share(HIGH - LOW) }}
                />
                <span
                  className="absolute inset-y-0 left-0 rounded-sm"
                  style={{ width: share(sets), background: fill }}
                />
                <span
                  className="absolute inset-y-0 w-0.5 bg-text/30"
                  style={{ left: `calc(${share(LOW)} - 1px)` }}
                />
              </span>
            </div>
          );
        })}
      </div>
    </div>
  );
}
