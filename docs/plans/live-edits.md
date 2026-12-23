# Changing a workout while it's under way

**Status: design, under review.** Ships in 26.52.4.

What the owner asked for, in their words: "everything should be able to be
added in realtime to a workout"; "can't you propose multiple changes at
once?"; "when you make a change to the workout it can't include the change to
the programme if you want it to. like i'm changing this workout for good
including this and all future workouts"; "5 sets but with a timer on each rep
to stay consistent"; "the tempo thing can go". And: editing must be truly
easy, by hand and through an assistant. Assistants' feedback is in §7.

## 1. Where it stands

- The core already accepts one `ChangeProposed` with several `ops` (programme
  first, then the workout under way: `Call::accept_change`), all or nothing,
  and later workout changes can name sets earlier ones make (`NewSets`).
- The MCP server sends one op at a time (`people::propose`), checks
  `edit_workout` against the programme as it is, and never tells assistants
  the new sets' names.
- A set in a workout can become AMRAP, never timed, on an interval or paced;
  those come only from the programme (`schemes`, `measure`).
- On the phone: a lift's page (`weight_adjust_sheet.dart`: weight, reps, sets,
  rest) and a set's page (`set_edit_sheet.dart`: weight, reps, rest, AMRAP).
  Nothing there reaches the programme.

## 2. One vocabulary for a set

| Field | Means |
|---|---|
| `weight_lb` | the weight |
| `reps` / `seconds` / `metres` | one of them: what the set counts, and its number |
| `amrap` | as many as they can; the number is the least |
| `rest_seconds` | after it |
| `every_seconds` | the next set starts this long after this one started (10 to 600) |
| `rep_seconds` | the pace: one rep every this many seconds (1 to 30, halves allowed); reps only |
| `style` | `"pulse"` or `"one_and_quarter"`; left out: whole reps |

The same words in `edit_workout`, in a programme's scheme `steps`, and (for
`sets`, `reps`, `rest_seconds`, `rep_seconds`) in settings.

### edit_workout

```jsonc
{ "user": "me",
  "keep": true,                       // from now on; default false: just today
  "changes": [
    { "add": "push_up", "sets": 1, "reps": 10, "amrap": true },
    { "adjust": "squat", "sets": 5, "reps": 5, "weight_lb": 225, "rep_seconds": 4 },
    { "add": "plank", "sets": [ { "seconds": 30 }, { "seconds": 30, "amrap": true } ] },
    { "set": "bench_press:last", "amrap": true } ],
  "edits": [ ] }                      // programme edits, made first (a new lift, say)
```

- `add` takes one key with the fields above, or the list of keys as today.
  `sets` is a number (all alike) or a list, one object a set.
- `adjust` takes the same fields, for the lift's working sets still to do.
- `set` takes an id, or `<lift>:<n>` / `<lift>:last` (its nth working set,
  counting done ones), which also names sets this same call adds.
- `edits`: as `set_program`'s, so a lift that isn't in the programme yet can be
  made and added in one call. `set_program` gains `weights`
  (`[{"lift","weight_lb","reps","sets"}]`), sent in the same change: starting
  weights for new lifts.
- `keep` may also be given on one change, over the call's.
- One `ChangeProposed`, one Accept. The card lists every line under two
  headings: *This workout* and *From now on, in <workout>*.

## 3. How it's stored: no new fact, no rewrite

- `SetPlan`/`SetPlanned`/`ProposedSet`/`PlannedSet` gain `measure`,
  `every_seconds` (where missing), `rep_seconds`, `style`. Additive.
- An add with its own sets is recorded as today's two facts: `ExercisesAdded`
  (the planner's decision with the given number of sets, weight and warmups;
  a weight given means no ramp) then `SetsPlanned` for what is particular to
  each set. An older app lays out the same sets with the same ids; it only
  doesn't show a pace or a clock.
- `adjust` is `ExerciseAdjusted` plus `SetsPlanned`.
- A never-done loaded lift added without a weight ramps, and refuses per-set
  fields with "give weight_lb".
- **What history reads:** a set whose `measure` isn't its lift's own (a timed
  squat), or is `pulse`, counts for volume, never for the max, the
  progression, hits and misses, records or achievements.
- `tempo`: gone from the app, the API, the guide and what is planned. Its
  proto fields stay on the wire, unread and unwritten, so nothing stored
  changes.

## 4. "From now on"

One function in the core, `keep(workout, lifts)`, used by the phone and the
API: it reads **the workout as the changes left it** and writes what differs
into the programme, for the workout they're doing only.

- Added / removed / reordered / grouped lifts: `workouts[t].exercises`,
  `groups`.
- A lift's sets, reps, rest, pace: `workouts[t].lifts.<lift>`. Sets that aren't
  all alike, or are AMRAP, timed or on an interval, become a scheme (an
  identical one already there is reused, else `<lift>_<workout>`).
- A weight they gave: the lift's weight set by hand (as the next-numbers sheet
  does), which is the lift's everywhere; the card says so.
- Never kept, because they are about today: logging, starting, undoing,
  answering, notes, skipping, the rest running now, the end. Asked to keep
  one of those: refused with why, in the API; not offered on the phone.
- A workout started from no template (or one since deleted): nothing to keep
  it in; the API says to make a workout first, the phone doesn't offer it.
- A progression that gives its own sets or reps (`cycle`, `formula`) can't
  keep them: refused, naming the progression.
- If a phase is running, `workouts[t].lifts` still wins over it, by the
  existing order of settings.

On the phone: every page with Save (a lift, a set, adding lifts) has one
two-way choice above the button, **Just today | From now on**, default just
today. Removing, reordering and grouping apply today; the page that saves the
workout at the end lists such changes with one switch, *Keep for next time*.

## 5. Pacing, on the phone and watches

- Start: a three-second count-in in the circle (3, 2, 1), then the circle
  counts reps as each is done: rep *n* is done at `lead + n × rep_seconds`.
- Each rep: a tick and a light buzz; the last: the rest-end cue. The band's
  clock counts the whole set down and drains.
- It stops at the target. An AMRAP keeps counting past it until tapped.
- A tap before the end logs the reps done so far, as a timed set does now.
- The watch gets `lifting_rep_seconds` and counts and buzzes by itself.
- Ticks sound only with the app on screen; on the watch they buzz as long as
  the workout session runs.

## 6. The set's page

Weight as now. Then one row *Reps | Seconds* (metres only for a lift that
counts them), its number, and rest. Below, three quiet rows that open in
place: *As many as you can*, *Pace* (off, or seconds a rep), *Start every*
(off, or seconds). A lift's page has the same, for all its sets to do.

## 7. From assistants' feedback

| Asked for | Doing |
|---|---|
| Starting weights with a new programme | `set_program`'s `weights`, one Accept (§2) |
| The ramp stops near 95 lb; six rungs aren't enough | `calibration.five_plus_factor` (1.35; 1 where a programme or a stored workout lacks it): after "5+", the next rung is at least that much heavier. The simulated lifter answers rungs as its given max would |
| Come back from recent weights, not the old peak | formula variables `recent.weight`, `recent.reps` (heaviest in the last 28 days) and `max_now` (the max after `time_off`); `linear`/`double` coming back to an old way are cut by `time_off` since that way was last done |
| A set count for a workout, not per lift | `workouts[x].settings`: over every lift in it, under `workouts[x].lifts` |
| Bands | `equipment: "band"`: no plates, steps by reps like bodyweight. An installed app can't read a new value here, so the server refuses it until `MIN_APP_VERSION` is 26.52.4 |
| Link easier and harder versions of a lift | `exercises[x].easier` / `harder`: a key each. In a workout, the lift's page offers *Easier: Incline Push-Up* / *Harder: Decline Push-Up*, which swaps it (with the same just today / from now on) |
| 1¼ reps, pulses | `style` on a set or step (§2) |

## 8. Getting it out

Old app, new server: fine (all additive; `band` gated). New app, old server: a
push with the new fields would be stored without them, so **the server goes
first**. Then each store as soon as it approves. `MIN_APP_VERSION` goes to
26.52.4 when both are live, because an older app that edits the programme
writes it back without the fields it doesn't know.
