# Workout Lifecycle

This is where most of the system's complexity lives. A workout goes from a
*template* (an ordered exercise list, one of the program's workouts) to an
*active workout*, planned in full the moment it starts, to a *completed
workout*, which the next plan reads. Every rule and number on this page is
the account's program's; the figures given are the built-in program's.

All of it runs in the core (`core/`) on the phone: each step is an event in
the account's log, applied by `Account::apply` (`core/src/account.rs`), and
the server replays the same events with the same code when they sync. See
[local-first.md](local-first.md).

## The loop

```mermaid
graph LR
    tmpl["Template<br/>exercises only"] -->|"StartWorkout: plan each lift<br/>(estimated max, the program's sets),<br/>decisions recorded on the event"| active["Active workout"]
    active -->|"StartSet / CompleteSet<br/>EditCompletedSet, AdjustExerciseWeight<br/>(each weight change logged)"| active
    active -->|"EndWorkout"| done["Completed workout"]
    done -->|"the walk: every finished<br/>session, oldest first"| max["Estimated max<br/>per lift"]
    max --> tmpl
```

Nothing is stored between workouts but the workouts themselves (and the
user's overrides). When a workout starts, `core/src/plan.rs` walks each
lift's finished sessions to its estimated max and plans the lift from it
by the lift's progression. The estimated-max
rules, with their sources, are in
[`docs/plans/planned-at-start.md`](../plans/planned-at-start.md).

## The program

Every training rule is one JSON document the account holds, its
**program** (schema `schlift.program/v1`; types in
`core/src/program/mod.rs`):

| Part | Holds |
|---|---|
| `muscles` | The muscle groups the program counts, by `key`: name, short name, region, whether Home tracks it, its own `recovery_hours` and weekly `target` band (else the defaults in `recovery` and `volume`), and for one of the person's own its `parts` and permanent `id` (see [Muscle groups](#muscle-groups)) |
| `exercises` | Each lift by its `key` (`squat`, `bench_press`, or one the program adds): names, equipment (one of five kinds), `weights` (what one working set counts for each muscle it trains, by the muscle's key: 1 a whole set, 0.5 half), class, optionally its own progression, a description |
| `workouts` | The templates, in the user's order: `id`, name, exercise keys, `rotation` (in the rotation or a reserve), notes |
| `classes` | Per class: rep range, rest, warmups, the progression its lifts follow |
| `progressions` | Named rules, each of a kind (below) |
| `estimate`, `time_off`, `sets`, `costs`, `warmups`, `calibration`, `volume`, `recovery`, `rotation_check`, `end_of_exercise_rest_seconds`, `equipment` | Every number the planner reads: the Epley divisor and reserve, the time-off cuts, the sets per lift and the time costs, the warmup ladder, the ramp, the default weekly band, the default recovery window, the rotation check, steps, openers, bar and plates |

Stored, a program leaves out every field at its default, as events do
(`crate::skips`); an edit by path and a comparison of two programs write it
whole (`crate::with_defaults`).

What each field means is `core/programs/GUIDE.md`, written for whoever
writes one (an assistant reads it with `read_guide`). The built-in program
is `core/programs/default.json`, compiled in: every lift on
`estimated_max`, no workouts. An account plans by it until a `ProgramSet`
is recorded.

**Progression kinds.** Every one is a pure function of the lift's finished
sessions, its walked estimated max, the program and now; nothing is
stored between workouts.

| Kind | Sets | Reps and weight |
|---|---|---|
| `estimated_max` | `sets.per_lift` | from the walked max in the class's rep range (below) |
| `fixed` | given | given; never ramps |
| `linear` | given, or `sets.per_lift` | fixed reps; a step (or `increment_lb`) heavier after every rep hit, the same after a miss, `deload_factor` of it after `deload_after_fails` misses in a row |
| `double` | given, or `sets.per_lift` | reps climb one a session from `rep_low` to `rep_high` with every rep hit; past the top, a step heavier and back to `rep_low` |
| `cycle` | per step | one step a session, round and round: sets × reps at a fraction of the max |
| `formula` | an expression, or `sets.per_lift` | expressions over the last session, the max, days off and the like (`core/src/program/formula.rs`: deterministic f64, no loops, state, clock or I/O, limits on length and depth) |

For every kind, a loaded lift never done runs the calibration ramp first
(but `fixed`), a bodyweight one starts at the bottom of its range, and an
override is the next session exactly, the rule carrying on from it. A
rule that fails at plan time (a formula giving a non-finite or
out-of-range number) falls back to `estimated_max` with a `FALLBACK`
reason; a workout always starts.

**Validation** (`core/src/program/validate.rs`). `check` takes the
document alone: unknown fields are errors, names must resolve, numbers
must be in range, formulas must parse and give sane results on sample
histories. `validate_for_account` adds the account: a program may rename
an exercise but not drop one the account has history, overrides or
starting weights for. Each problem names its path
(`progressions.squat_lp.reps`) and is an error or a warning; nothing with
an error is recorded, and the server refuses a pushed `ProgramSet` that
doesn't check out.

**Who changes it.** The app's template editor, rotation drag, library
adds and onboarding are edits to the program's workouts (`ProgramEdited`,
applied to whatever program is current when it folds). Settings →
Program resets it to the built-in rules, or goes back to an earlier
program's, keeping the workouts and any of the program's own lifts they or
the history name. An assistant sets a
whole document over MCP (`ProgramSet`, author `mcp:<client>`), usually
after `simulate_program` (`core/src/simulate.rs`: the draft over each
recorded workout as of just before it, and forward N sessions through the
same API the app uses, every set done as an assumed effort; nothing is
recorded). See [local-first.md](local-first.md#the-program-in-the-log)
and [backend.md](backend.md#mcp-assistants).

**A workout keeps its program.** The start records the `rules` its sets
are laid out by, so a program set later, or placed
earlier by sync, never changes a workout already started.

### Muscle groups

A lift's `weights` name muscle groups, and a group is a set of **parts**: the
small muscles the figure is drawn from (`core/programs/muscle_parts.json`, one
list for everyone, `core/src/program/muscles.rs`). A part's id is permanent:
never renamed, removed or given to another muscle
(`core/tests/testdata/muscle_part_ids.txt` lists every one there has been). A
new part is an app release and a `MIN_APP_VERSION` bump before anything names
it, since an app refuses a group with a part it doesn't know.

The built-in groups' parts (`core/programs/muscle_groups.json`) are filled in
as a program is read and never stored; the app gets them in
`MuscleInfo.parts`, and the parts themselves in
`ListExercisesResponse.muscle_parts`.

**Not implemented yet:** that file has the sixteen groups the program will
count (the shoulders split into front and side delts, the lower back out of
the back). This core reads a program that has them, and one that calls the
list `muscle_groups`, but still writes `muscles` and the fourteen. A group's
`parts` and `id` are refused from assistants (`Call.muscle_groups`) until
`MIN_APP_VERSION` is `MUSCLE_GROUPS_FROM` (`src/server/support.rs`): an older
app drops them from a program it saves.

## Objects

```mermaid
graph TD
    W["Workout<br/>id, name, started_at_ms, ended_at_ms, session_id"]
    L["ExerciseLog (one per lift)<br/>decision + weight changes"]
    PS["ProposedSet<br/>what you should lift"]
    CS["CompletedSet<br/>what you did lift"]

    W -->|"in the order planned"| L
    W -->|"ordered by workout_order"| PS
    PS -->|"0..1"| CS
```

A workout is an ordered flat list of `ProposedSet`s; each set carries its
exercise. "The sets for one exercise" is a *derived* block (grouped by
exercise), computed where a card or sheet needs it — never stored. There is
no group or superset structure. A workout has each lift once.

Beside the sets, each lift has an `ExerciseLog`: the `ExerciseDecision` it
was laid out from (sets, reps, weight, rest, warmups, rep range, the max it
was planned from, its estimated seconds and the reasons), then
every `WeightChange` since. `block_sets` (`core/src/workout/planning/layout.rs`)
lays a decision out: the warmup ladder (heavy lifts) then the working sets,
or a calibration ramp's first rung.

## Planning a workout

`Planner` (`core/src/plan.rs`) gathers the account's history once and plans
any number of lifts at one moment, by the account's current program. It is
pure: the same program, history and time always give the same
decisions. Each decision names the progression it followed
(`progression`, `progression_kind`).

### Each lift's estimated max

Every lift has an **estimated max**, the most the user could lift once (for
a bodyweight lift a **rep max**, the most reps in one set). The **walk**
works it out from the lift's finished sessions in order
(`session_outcome` in `core/src/exercise_progress.rs` reduces a workout to
what each lift did). A set shows the Epley estimate (`estimate`: divisor
30) with one rep in reserve when it hit its target (none when it fell
short) and half a rep of fatigue for each set before it. Every lift is
walked, whatever its progression (`cycle` and `formula` read the max).

| Session | The max after it |
|---|---|
| every working rep hit | the higher of the max before and what the session shows with one more rep on every set |
| a rep missed | the most any working set shows, never more than the max before |
| stopped early | unchanged |
| a miss rushed | unchanged |

A session **stopped early** when working sets of that lift were left
undone: the lift was removed, or the workout ended first. A miss done
before the previous set's rest had run out is **rushed** (`rushed` on
`SessionOutcome`): excused, left out of the sets judged, and the max
holds; every set was still done, so it is not stopping early. A lighter
weight the user chose shows less than the max, so it holds it.

**Time off** comes from the gap between sessions (`time_off`): 21 days or
more since the lift was last done cuts the max to 90%, 42 or more to 80%. Inside the walk
it is the gap to the next session; at the start of a workout, the gap to
now, recorded in the decision (`TIME_OFF`).

An **override** (the template editor's sheet: a weight and reps, and
optionally sets; `SetOverride`) is converted to the max that prescribes it
and takes its place in the walk by time: a new starting point the sessions
after it build on. Until a session follows it, the lift is planned exactly
as set (the max from its sets, or from 5 when it names none, so it holds
for however many sets the plan gives). Reps of 0
removes it. A bodyweight lift can carry weight through an override.

A lift **never done** starts from its starting weight (imported history,
or an older app's strength slider at onboarding; else the program's
`calibration.typical_start_lb` for the person's body figure, "m" until they
pick one) and runs the calibration ramp (below). One set by hand skips the
ramp: its first session is working sets at what was set.
A bodyweight lift never done starts at the bottom of its range.

### Classes, sets, reps and weight

| Class | Lifts | Reps | Rest | Warmups |
|---|---|---|---|---|
| Heavy | barbell compounds | 5–8 | 3:00 | 40/55/70/85% ladder |
| Standard | every other loaded lift | 8–12 | 2:00 | none |
| Bodyweight | bodyweight lifts and core | 5–15 | 1:30 | none |

(The built-in program's `classes`; each exercise names its class.)

**Sets** for a lift whose rule names none are the program's
`sets.per_lift` (3 built in); sets a rule or an override names are kept as
they are (`allocate`). There is no time budget: the person does less when
short on time, or asks their assistant. Home shows each workout's
estimated length from the same costs.

When a lift in the workout is never done, its ramp has no set length, so
the card shows the calibration line (`copy.plan.calibration`) instead of
its length; the ramp is still costed as a lead-in for the other
lifts' sets.

What things cost (`costs`, read into `Costs`): a working set 40 s plus its class's rest, a
heavy lift's warmups 4 minutes, moving between lifts 2 minutes — or the
user's own medians over the last four weeks once there are ten samples of a
kind, learned from set timestamps. A lift's `estimated_seconds` is its own
share: its sets, its warmups or ramp, and the move to it.

**Reps and weight**, under `estimated_max`, **come from the max** (`choose`): stay at the last weight
for as many reps as the max covers there; past the top of the range, one
weight step up; short of the bottom, the heaviest weight the max covers at
the bottom; with no last weight (after the ramp, an override, time off),
the heaviest weight the max covers at the bottom. Other kinds give their
own (above). Weights snap to what can be loaded (`core/src/program/loading.rs`:
plate maths on the program's bar and plates, the equipment's steps, never
under the empty bar).

### The decision and its reasons

Each `ExerciseDecision` carries its `reasons`. The first compares the plan
with the lift's last session, in the terms the user sees — the weight and
reps — whenever there is a last session to compare with (not after an
override, or when the last session was a ramp alone):

| Reason | When |
|---|---|
| `WEIGHT_UP` / `WEIGHT_DOWN` | Heavier or lighter than last time (`before`, `after`: the weights) |
| `REPS_UP` / `REPS_DOWN` | The same weight, more or fewer reps |
| `SAME_AS_LAST` | The same weight and reps |

with its `cause`: every rep hit (`HIT`), a rep missed (`MISSED`), stopped
early (`STOPPED_EARLY`), a rushed miss (`RUSHED`), time off (`TIME_OFF`),
or the number of sets (`SETS`, when last time's number of sets would have
moved the plan another way — more sets making it lighter, say — or when
the max held after stopping early or a rushed miss and the plan moved
anyway, which only the sets can have done), and last time's reps and sets
beside this plan's. The steps that set the max follow, in the order they
applied:

| Reason | When |
|---|---|
| `MAX_UP` | Every rep last time: the max nudged up |
| `MAX_FROM_MISS` | A missed set reset the max to what it showed (names the set) |
| `HELD` | Stopped early or a rushed miss (`cause` says which), or the user lowered the weight |
| `TIME_OFF` | 3 or 6 weeks away: the max cut (days off) |
| `FIRST_TIME` | Never done: the ramp finds the max |
| `USER_SET` | The user's own weight and reps, from when they set it |
| `RULE` | The lift follows a progression other than `estimated_max`: `rule` names it, `text` is its note |
| `DELOAD` | `count` sessions in a row with a miss: the weight cut (`before`, `after`) |
| `CYCLE_STEP` | A cycle's step `count` of `of`; `after` is the fraction of the max |
| `FALLBACK` | The lift's rule couldn't plan it (`text` says why): planned from the estimated max instead |

Screens lead with the comparison, so the line beside a weight says why
that weight moved; a `HELD` max is not shown beside a weight that moved
(`app/lib/logic/plan_text.dart`).

Home, the template editor and the exercise page show the same decisions:
`GetHome` plans every lift of the program (`plans`, each lift on its own) and every
template (`template_plans`, with the workout's estimated length and the
longest it gets) at now,
exactly as a start at that moment would record them.
The template editor plans the list on screen the same way
(`GetTemplatePlan`), so a saved template reads as its Home card does.

## Picking a workout: the rotation and the suggestion

Every template (a workout of the program) is either in the **rotation**
(`rotation` in the program, `WorkoutTemplate.in_rotation` in the API) or in
the **reserves**.
The workouts picked at onboarding start in rotation; a library template
added from the Manage sheet goes into the rotation (`AddLibraryTemplates`
with `in_rotation`; without it, in the reserves), and one the user makes
starts in the reserves. The template editor's switch and the Home card's
menu move a template between the two through `SaveTemplate`; the Manage
sheet's drag does it with the order in one `ReorderTemplates`
(`rotation_count`: the first that many of the list are the rotation, the
rest to the reserves). Each is recorded as a `ProgramEdited`. Home shows
the rotation's chips and the reserves', each in the user's order, under
their own section labels.

`GetHome` suggests one rotation template (`core/src/volume/suggest.rs`,
`suggest_template`), fresh each time from history, never stored:

1. A muscle has **recovered** when its window has passed since the start
   of the last workout that trained it, a lift counting at least
   `recovery.min_credit` (half a set) for it (`core/src/recovery.rs`; the
   muscle's `recovery_hours`, else `recovery.default_hours`: built in 48 h
   for chest, back, traps, the legs and glutes, 36 h for shoulders and arms,
   24 h for calves and core). Home's recovery chips read the same.
2. A template whose first lift's main muscle (the one its `weights` count
   most) is still recovering is left out.
3. A template's score is the sum, over the tracked muscles it trains that
   have recovered, of how much of each one's gap to the low end of its
   weekly band (its `target`, else `volume.target_low`: 10 hard sets) one
   pass through it closes (`rotation_check.sets_per_lift` sets a lift,
   counted by `weights`). Groups that share parts count once, by the one
   that adds more (`Program::counted_once`); the built-in ones share none.
4. Every template within 20% of the best score is tied (`volume.tie_fraction`). The tie goes to
   the template started least recently (never started first).
5. When no template left in scores above 0, the suggestion is the one
   started least recently (the **fallback**). When every rotation
   template is left out, it is the one whose first lift's muscle recovers
   soonest (`first_lift_recovering`).

Reserves are never suggested; with nothing in rotation there is no
suggestion. The answer is structured (`SuggestionReason`): the suggested
template's rested muscles that are behind (sets this week, target), the
muscles the rotation trains that are behind but still recovering (hours
left), whether it is the fallback, and the first lift's muscle when every
template was left out. Home words it under the template's name
(`app/lib/logic/rotation_text.dart`).

The score adds muscles up, so a short template whose muscles a bigger one
also trains (StrongLifts A inside Full Body, StrongLifts B beside Lower)
seldom comes within 20% of it and can go weeks unsuggested; the rotation
check's overlap warning names a pair that shares most of its lifts.

`GetHome` also checks the rotation (`core/src/rotation.rs`,
`RotationCheck`, the program's `rotation_check`): one lap of it, each
template once at three working sets a lift, counted as the week is (by
each lift's `weights`). Three sets a
lift, not the planner's, so the check describes the rotation and not this
week's history. It warns of a **gap** (a muscle nothing in
rotation trains) and an **overlap** (two templates sharing over 70% of the
smaller one's lifts). One template is a rotation too.
Its **additions** name, for each reserve and each library entry the
user does not have, the tracked muscles its lifts train (at least
`recovery.min_credit` of a set) that the lap trains none of (one adding nothing is not listed). The Manage sheet shows
the lap's sets per muscle on Home's bars under a line saying what they
are, then a line for an overlap; the gap is not worded on its
own, each reserve's and library entry's row says what it would add
instead ("Trains calves and core, which you don't have.").

## Starting a workout

```mermaid
sequenceDiagram
    participant App as WorkoutProvider
    participant N as app/native (core)
    participant A as Account

    App->>N: GetHome(utc_offset_seconds)
    N->>A: View::home → Planner
    A-->>App: templates, template_plans (each lift's<br/>decision + reasons, estimated length),<br/>volume, recovery, suggestion + reason,<br/>rotation check

    App->>N: StartWorkout(template_id)
    N->>N: Call::start_workout: exercises (the template's),<br/>Planner::workout → decisions
    N->>A: record Event{start_workout + decisions,<br/>rules}
    A->>A: apply: lay out each decision<br/>(warmup ladder, working sets, or a rung),<br/>start each lift's log, set active_workout_id
    N->>N: append the event to the file
    A-->>App: StartWorkoutResponse (sets, exercise_logs)
```

The decisions are made once, when the event is recorded, and the event
carries them. Folding it lays the sets out from the decisions alone; it
never runs the planner, so a change to the rules never changes a workout
already started, and the server's replay builds exactly the phone's
workout. A start or an add that names a lift without its decision is
refused.

The workout's id is the event's id, and every set id derives from it
(`core/src/ids.rs`). A start with an explicit `exercises` list (the "empty
workout" path) is planned the same way. Mid-workout changes go through the
four per-exercise ops: `AddExercises` (the added lifts planned; the
lifts still in it keep their decisions), `AdjustExerciseWeight`, `RemoveExercise`, `ReorderExercises`.

## During the workout

### Set state machine

A set is pending, lifting, done or cancelled (an exercise removed
mid-workout). There is no status enum: state is derived from which rows
exist and from the workout's one lifting marker (`Workout.lifting_set_id` /
`lifting_started_at_ms`).

On the phone a set is a **circle** with a number in it: tap the up-next
circle to start the set, tap it again when it is done (every rep), and once
more for each rep missed. The tap after zero undoes the set. A calibration
rung stops at zero instead, since what it appended hangs off it.

```mermaid
stateDiagram-v2
    [*] --> Pending: laid out from the decision
    Pending --> Lifting: StartSet<br/>(sets the workout's lifting marker)
    Lifting --> Done: CompleteSet<br/>(inserts CompletedSet: started_at_ms, ended_at_ms, rest_until_ms; clears the marker)
    Pending --> Done: CompleteSet<br/>(never started: started_at_ms = 0)
    Done --> Done: EditCompletedSet<br/>(a tap per missed rep; rest recomputed)
    Pending --> Cancelled: RemoveExercise<br/>(its undone sets, soft delete)
    Done --> Pending: DeleteCompletedSet<br/>(the tap after zero)
    Done --> [*]
    Cancelled --> [*]
```

| State | How you detect it |
|---|---|
| Pending | `ProposedSet` exists, `cancelled = 0`, no matching `CompletedSet` |
| Lifting | `Workout.lifting_set_id` names it and it isn't done |
| Done | Matching `CompletedSet` |
| Cancelled | `ProposedSet.cancelled = 1` |

The workout's state comes from the lifting marker, then from one moment —
when the last set was done — and that set's rest:

| State | When | Timer |
|---|---|---|
| **Ready** | No set done yet: the first set is up | none |
| **Lifting** | A set is started and not done | counts up from `lifting_started_at_ms` (orange) |
| **Resting** | The last done set's rest is still running | counts down to `rest_until_ms` (blue) |
| **Yapping** | That rest has run out; the next set isn't started | counts up from `rest_until_ms` (pink) |
| **All done** | Nothing left to do | none |

The reducer's `workout_state_snapshot` derives this. A snapshot is one
instant, so when the rest it shows runs out `WorkoutProvider` asks the core
again (`_reloadWhenRestEnds`), and resting turns into yapping on the device
clock. The snapshot keeps `rest_until_ms` through yapping so the count-up
survives a reload. The summary splits the time between sets three ways
(`compute_workout_summary`): `lifting_ms` from each start to its Done,
`resting_ms` for the set's rest, `yapping_ms` from the rest's end
to the next set's start. The completed screen shows them, and the
heart-rate chart shades yapping pink.

Any set can be done in any order, and warmups are never removed. An
undone warmup is behind you (`is_passed_warmup`) once it is skipped —
"Skip" on the warmup row sends `SkipWarmups`, which sets
`ProposedSet.skipped` on the exercise's undone warmups — or once one of the
exercise's working sets is done. They stay in the plan, but nothing waits
on them: they are not up next, they don't keep the exercise open (the last
working set still gets the short end-of-exercise rest), and they don't hold
the workout off ALL_DONE. Up next (`compute_next_up_set`) is the first open
set in plan order: the order is the person's (they drag exercises into it),
so whatever is on top is next.

### Changing it, undoing it, and matching the programme

Every change to the workout under way is an `EditLive` request
(`core/src/api/live_edits`): a list of `LiveEdit`s in one vocabulary, made
together or not at all. The app's lift and set pages (`logic/set_form.dart`),
and an assistant's `edit_workout`, send the same ones. `check` answers without
writing.

What a person changes as they lift is for that workout only. An assistant can
ask for `keep` as well: the core then also works out what the changes mean for
the workout's template (`keep.rs`) and records that as an ordinary programme
edit, all of it under the one Accept.

**Undo.** `GetWorkoutResponse.last_change` (`api/last_change.rs`) is the last
change made in the app, by its events, for as long as the workout can be
worked out again without them (`Account::without`); then it is unset, and the
row under Add exercise goes. `RevertChange` records `ChangeReverted`, and the
change before it is the next one offered. An accepted change from someone
else is not offered, and neither is anything under it.

**Matching.** Save workout asks once, with `MatchProgram`, whether the
programme's workout is to be like this one. `live_edits/matched.rs` reads what
the person changed from the workout's events, each once however often it
moved, and puts it through the same keeper as `keep`. Not matched: what the
planner moved by itself, lifts with nothing done, sets left undone, and one
set's weight. A workout ended on the watch is not asked about.

What is new since 26.52.4 (pace, seconds for one lift, other styles of rep, a
template's own settings written from a workout) is behind `Call.set_options`:
the server turns it on once `MIN_APP_VERSION` is 26.52.4, tells the app in
`GetUserResponse.set_options`, and the phone's store remembers it.

### A set done at a pace

A set with `rep_ms` starts with a 3 s count-in, then rep *n* is due at
`start + 3 s + n × rep_ms`, always worked out from the start (`logic/pace.dart`,
and `Pace.kt` and `Pace.swift` on the watches). A tap logs the reps due by then,
rounded at half a rep; one that would log none takes the start back: a
`SetsPlanned` that takes the set out and puts it back. The app ticks and keeps
the screen on (`services/pace_cues.dart`), unless a watch says it is buzzing
that set.

### The weight log

Each lift's log records every change to its weight, with its cause:

| Cause | Made by |
|---|---|
| `USER_ADJUST` | The user changed it, on the phone or the watch (`AdjustExerciseWeight`, or a weight typed during the ramp) |
| `CALIBRATION_STEP` | The ramp's next rung (lighter after a rung too heavy) |
| `CALIBRATION_SETTLED` | The ramp done: the working weight set |
| `CORRECTION` | A logged set fixed (`EditCompletedSet` with a different weight) |

Weight never drops during a workout on its own. Someone who misses reps
rests and tries again; someone who is cooked lowers the weight.

Each exercise's header shows what it's set to (weight × reps) and a pencil
for its sheet. Changing weight or reps there applies to the rest of this
workout only (`AdjustExerciseWeight`, with `target_reps`); the next plan
walks what was actually lifted. An exercise already in the workout can't be
added again.

The live workout page lists every exercise full width, its sets as circles
in two rows, labelled down the left edge: WARMUP, ending in "Skip" while
any is open, and WORKING. A warmup behind you shows as a dash and can still
be done. When a lift comes up its reason is shown. Up next is always the
rule above, computed by the core; the way to do a different set is to start
it (the lifting marker is the account's record of the choice). Unfinished
exercises drag into a new order. The banner under it has no buttons: a
status box per partner (three in view, the rest scroll) and yours at the
bottom. During an account's first workout a line on top says what to tap
next (`FirstWorkout`, per account on the device).

### The calibration ramp

A loaded lift never done is planned as a ramp (`decision.calibration`),
under any progression but `fixed`: one 5-rep rung
(`ProposedSet.calibration = 1`) at 60% of its starting weight, never under
the equipment's opener. The numbers are the program's `calibration`
(`reps`, `start_fraction`, `rung_factor`, `max_rungs`, `too_heavy_reps`,
`step_down`, `max_jump_fraction`, the three answers' reserves), as the
workout's recorded `rules` have them. Its Done decides what is appended
straight after it (`would_append`):

- every rep → the next rung, about 10% heavier (at least one step),
  logged `CALIBRATION_STEP`;
- too heavy, fewer than `too_heavy_reps` (3) reps → not a max (0 reps
  would make the max the weight, 1–2 is a guess): the next rung
  `step_down` (0.8) of the weight lifted, snapped down to what
  loads and at least one step lighter, never under the lightest load (the
  empty bar, or one step) and never back at or under the heaviest rung
  this ramp did in full (at least a step over it, so after a full rung it
  splits the gap; `planning::stepped_down_calibration_weight`). Logged
  `CALIBRATION_STEP` with `after < before`; no question. With nothing
  loadable left between, the ramp settles: from that full rung (its
  answer's reserve, or one), or with no full rung (a too-heavy empty bar)
  from the too-heavy rung itself as below;
- 3–4 reps, or the sixth rung → the decision's working sets, at the
  weight and reps the max that rung shows gives (a missed rung is a set to
  failure), logged `CALIBRATION_SETTLED`. A sixth rung too heavy is read
  as best it can be: a set to failure of at least one rep,
  `shown_max(weight, max(reps, 1), 0)`.

A rung done with every rep (not the sixth) asks how it went:
`GetWorkoutResponse.rung_question_set_id` names it while the question is
open (it is the latest done set, unanswered, nothing pending for its lift
but the rung it appended, nothing being lifted). The phone asks in the
banner, in place of weight × reps (`QuickQuestion`: Easy, Perfect, Hard,
and the set's own circle), and the watch shows the same as buttons (`WearQuestion`,
answered with `AnswerQuestionIntent`); there is no dialog. The phone turns the word into
the core's answer (`WorkoutProvider.answerQuick`):

- Easy → `AnswerRung` 5+ (kept on the done set as `reps_left`, a reserve of
  8): the pending rung is re-planned, the heaviest loadable weight `w` with
  `w × (1 + 6/30) ≤ shown_max(weight, 5, reserve)` (a rep in reserve on
  five), never under the usual rung, `CALIBRATION_STEP`;
- Perfect → `AnswerRung` just right: the ramp ends there with the working
  sets at the weight just lifted (its max is the one they take,
  `Estimate::max_needed`; more reps than the rung's make it lighter),
  `CALIBRATION_SETTLED`;
- Hard → `AnswerRung` 0–1 (a reserve of 0.5): the ramp ends there, the
  working sets from `shown_max(weight, 5, 0.5)`, as a miss's,
  `CALIBRATION_SETTLED`;
- the circle (`QUICK_ANSWER_ONE_LESS`) → a rep off per tap, as a done
  circle's tap: a miss, which settles or steps down as any miss does. The
  miss closes the question, and the banner shows the set as any set just
  done (below). It stops at zero;
- no answer (another set started or done) → the usual rung is appended
  then (`ramp::pass_over_question`), so the lift can still be finished.

Apps before 26.51.8 also asked after a set with an effort target, so the
core still folds the `EffortAnswered` they recorded, as it reads 2–4 and
`AnswerRung.jump_lb` (a specific jump), which the app no longer sends.

A lift's last set, when every rep of the lift was hit, asks how the lift
went (`GetWorkoutResponse.lift_question`), with the same three words. What
an answer does is the programme's alone: its `answers` setting gives each
one a number of steps of the lift's own progression (the defaults are easy
2, perfect 1, hard 0), or a formula reads `last.answer`. The setting is kept
on the lift's decision as the workout starts, so a later change to the
programme changes no session already done. A lift whose programme says
`"none"`, or has nothing an answer could move (a deload, a fixed weight, a
cycle), doesn't ask, and one with a missed rep doesn't either: the
programme's own rule for a miss decides.

`LiftAnswered` keeps the answer on the lift's log, and may be given again
until the workout ends; no answer is perfect. `GetWorkoutResponse.next_times`
is what each finished lift would be given if the workout ended now
(`Planner::after`). The banner shows it for five seconds after an answer
(`WorkoutProvider.told`), the watch does too (`WearTold`), and it stays under
the lift's name, where a tap brings the answers back. The question holds
nothing up: it goes once the rest is over, unless nothing is next.

A scheme step's `on_miss` (`ProposedSet.on_miss`, from `PlannedSet`) acts
when one of its sets is done short of its reps (not a warmup or a ramp
set): the rest after it is `on_miss.rest_seconds` if given (never less
than its usual rest), and the lift's
sets still to do are marked `miss_from` it and lightened by `fraction`
(the weight before kept in `weight_before_miss`, logged
`WEIGHT_CHANGE_CAUSE_MISS`) or dropped (`stop`: cancelled). The set edited
back to every rep, or undone, puts them back (any done since stay done).
It's folded from the set facts alone (`reducer::apply_on_miss`), so the
phone and the server agree. The line under the lift says what it did.

Any set just done stays in the banner a moment (`WorkoutProvider.askingSetId`,
`oneLessWindow`, five seconds): its circle, with a ring counting down, where
a tap takes a rep off (adds one to as many as you can) instead of starting
the next set, and each tap starts the ring again. When it runs out, or a set
is started, the banner goes on to the next set. The exercise list's circles
have no window: they already move on.

An answer to any other set, or once the question is closed, is a no-op. A
rung corrected to a miss drops its answer, jump included. The walk's ramp
max (`plan::ramp_max`) is the rung that ended it, never a too-heavy one:
the first 3–4 miss (no reserve), or else the last rung that was not too
heavy, with its answer's reserve (one rep unanswered or jumped); only
when the last rung is too heavy and is the sixth, or no other rung was
fair, does the too-heavy rung give it (at least one rep, no reserve).

Tapping a rep off a rung settles it again while what it appended is still
untouched (`resettle_rung`), by the same rules: a too-heavy rung corrected
to 3 or more settles or climbs, a 3–4 rung corrected under 3 steps down; undoing a rung takes back what it appended
the same way. Six rungs is the most a lift gets, however they were done. Typing a weight while a rung is pending (the
first-time dialog's "Test me from X", or the weight sheet) moves that rung
to it: the ramp goes on from there, and the reps decide where it stops. Rungs count as warmups for volume and summaries; the walk reads the
ramp to give the lift its first max.

## Every change is an event

`WorkoutProvider` holds no rules. Each action is one call into the core,
and what's on screen is the core's answer:

```mermaid
sequenceDiagram
    participant U as User
    participant P as WorkoutProvider
    participant C as core (Call)
    participant R as reducer

    U->>P: tap a set
    P->>C: AppendWorkoutMutations([CompleteSet])
    C->>C: record Event{workout: mutation}
    C->>R: apply_complete_set_to_active(copy of the workout)
    R-->>C: ok (or an error: nothing changes)
    C-->>P: workout_state (GetWorkoutResponse)
    P->>P: show it, notifyListeners()
```

`Account::change_workout` changes a copy of the workout and puts it back
only if the whole mutation applied, so an event is all or nothing. A batch
(`AppendWorkoutMutations` with several) records one event per mutation; one
that can't apply is skipped and the rest still land.

```mermaid
graph LR
    m["WorkoutMutation oneof"] --> t1["StartSet → apply_start_set_to_active"]
    m --> t2["CompleteSet → apply_complete_set_to_active<br/>(a rung settles)"]
    m --> t3["EditCompletedSet → apply_edit_completed_set_to_active"]
    m --> t4["DeleteCompletedSet → apply_delete_completed_set_to_active"]
    m --> t6["SkipWarmups → apply_skip_warmups_to_active"]
    m --> t13["AnswerRung → apply_answer_rung_to_active<br/>(the rung settles again)"]
    m --> t14["AnswerLift → apply_answer_lift_to_active<br/>(kept on the lift's log)"]
    m --> t7["AddExercises → apply_add_exercises<br/>(recorded decisions)"]
    m --> t8["AdjustExerciseWeight → apply_adjust_exercise_weight"]
    m --> t9["RemoveExercise → apply_remove_exercise"]
    m --> t10["ReorderExercises → apply_reorder_exercises"]
    m --> t11["SetSession → workout.session_id"]
    m --> t12["EndWorkout → ended_at_ms"]
```

Times are unix ms. They come from the event (`at_ms`, the phone's clock
when it was made), or from the request where it carries one
(`CompleteSetRequest.completed_at_ms`, a watch tap's time on the phone's
clock). The fold never reads a clock.

## Ending a workout

```mermaid
sequenceDiagram
    participant App as WorkoutProvider
    participant A as Account (core)
    participant S as Server

    App->>A: EndWorkout(workout_id)
    alt already ended
        A-->>App: no change
    else
        A->>A: ended_at_ms = the request's or event time,<br/>clear active_workout_id
        A-->>App: the finished workout
    end
    App->>A: GetWorkout: the summary<br/>(per lift: decision, reasons, changes, max after)
    Note over App,S: later, over Sync
    App->>S: the EndWorkout event
    S->>S: replay → the same account
    alt caller in a session
        S->>S: end_session (left_at_ms stamped,<br/>still on show)
    end
```

Ending changes nothing but the workout's end: the session becomes part of
the history the next plan walks. The end is decided when it is recorded
(`trimmed_end`, `core/src/api/workouts.rs`): when End was tapped, but no later than
the last set's end plus that set's rest, five minutes at most
(`END_AFTER_LAST_SET_MS`). A workout left running after the training
stops where the training did; one with no set done ends when End was
tapped. The start always counts, from the tap on Start. Heart rate outside
the workout, before its start or after its end, is left out when it is
recorded.

A workout's end can be moved earlier afterwards (`WorkoutEndMoved`, not
an RPC: a correction, for one left running long before ending existed),
and a workout thrown away (`WorkoutDiscarded`, "Discard workout" in the app,
under way or from its summary) is gone from the account. An `EndWorkout` on a workout that already
has an `ended_at_ms` changes nothing; the fuzzer checks that a re-fired end
changes no plan.

The summary shows, per lift, what was planned and why, the weight changes,
and the max after the session (the walk through it).

On the server, ending stamps the member's `left_at_ms` and `ended_at_ms`, so
they stay on show a while (`SHOWN_FOR_MS`); from then on partners get only
what comes late of that workout, never the next. Partners' phones fold their
status from their workout's events: with no workout under way it is the
last one to end since they joined, so partners keep seeing the finished
workout rather than an empty slot.

## Crash recovery

A write is in the account file before the app is answered. On a restart the
phone folds the file's log back into the account, and `GetActiveWorkout`
answers from it. Nothing depends on the network: an app killed mid-set
reopens on the same set, synced or not.

## Where the logic lives

| Concern | File |
|---|---|
| The program: its types, the built-in one, lookups (class, progression, muscles) | `core/src/program/mod.rs`, `core/programs/default.json` |
| What a program means, field by field | `core/programs/GUIDE.md` |
| Checking a program, with paths | `core/src/program/validate.rs`, a file a part in `core/src/program/validate/` |
| The formula language | `core/src/program/formula.rs` |
| Plate snapping, steps, openers | `core/src/program/loading.rs` |
| The plan: the walk, time off, overrides, each progression kind, set allocation, reasons | `core/src/plan.rs`, `core/src/plan/` |
| A draft program over history and forward | `core/src/simulate.rs` |
| What a session says about a lift (hit, missed, stopped early, rushed) | `core/src/exercise_progress.rs` |
| Laying out decisions, warmups, working sets | `core/src/workout/planning/layout.rs` |
| The weight of a ramp's next rung | `core/src/workout/planning/rungs.rs` |
| The per-exercise ops | `core/src/workout/planning.rs` |
| Grouping lifts | `core/src/workout/planning/groups.rs` |
| State transitions, rests, the weight log entries | `core/src/workout/reducer.rs` |
| What a done calibration rung appends | `core/src/workout/reducer/ramp.rs` |
| "How many more could you have done?" and its answers | `core/src/workout/reducer/questions.rs` |
| The workout's state, the set up next | `core/src/workout/reducer/state.rs` |
| Next-up-set derivation | `core/src/progress.rs` |
| Weekly hard sets per muscle | `core/src/volume.rs` |
| The suggestion, and those after it | `core/src/volume/suggest.rs` |
| Per-muscle recovery windows | `core/src/recovery.rs` |
| The rotation check | `core/src/rotation.rs` |
| Events, start, add, end, overrides, programs set and edited | `core/src/account.rs` |
| The RPCs the app calls; Home's plans | `core/src/api.rs`, `core/src/api/` |
| Showing it | `app/lib/providers/workout_provider.dart` (no rules) |
