# Testing

The rules live in one place, the Rust core, so that is where most of the
testing is. Each layer catches something the others cannot.

```mermaid
graph TD
    A["Core unit tests<br/>the program, the plan, session outcomes, volume, reducer"] --> B["Core API tests<br/>core/tests/api/ — the app's calls end to end"]
    B --> C["Invariant fuzzer<br/>core/examples/fuzz.rs — randomised sequences"]
    B --> D["Server + store tests<br/>sync, multiplayer, deletion, the phone's file"]
    B --> E["Dart tests<br/>providers against the host build of the core"]
    D --> F["E2E scenarios<br/>headless Linux app + backend + API peers"]
```

```bash
cargo test --workspace --all-targets   # core + server
make test-app                          # host build of app/native, then flutter test
make fuzz-api                          # randomised sequences, random seed
make fuzz-api-ci                       # the fixed-seed run CI uses
make e2e                               # e2e scenarios, side by side
```

## Core unit tests — the engine

Pure and fast, inline in their modules under `core/src/`:

- `plan/tests.rs` — the walk and the plan: a set's Epley estimate with reserve
  and fatigue, a hit nudging the max a rep up, stepping up past the top of
  the range, a miss resetting the max to what the sets showed, a lowered
  weight and stopping early holding it, time off after a hit, a lift never
  done, the missed rung giving the max, an override as a new start,
  bodyweight rep maxes, rounding down giving an extra rep before a plate;
  the set allocation (`sets.per_lift` unless a rule or override names
  sets) and learned timings replacing the defaults at ten samples; and each progression kind: `linear` adding a
  step, holding and deloading (and after time off), `double` climbing reps
  then weight, `fixed`, `cycle` stepping by session, `formula` planning
  from its expressions and a failing one falling back, and a lift never
  done ramping under any rule.
- `exercise_progress.rs` — what a session says about a lift: sets in the
  order done and judged by their own targets, a rushed miss or an undone
  working set stopping it early, rungs apart and warmups left out.
- `program/tests.rs`, `program/formula.rs` — the built-in program is valid
  and round-trips; an unknown field is an error; names resolve and numbers
  are in range; a custom exercise checks out; formulas are checked before
  they are set, follow precedence, use variables, functions and lets, and
  name their mistakes; a program keeps what the account used; the guide
  covers every field of the document.
- `volume.rs` — the 7-day window, a set counting its lift's `weights`, and the
  suggestion: recovered muscles only, a template whose first lift is
  recovering left out (and the one back soonest when every one is), the
  20% tie and the least recent, the fallback, reserves left out.
- `rotation.rs` — the rotation check: each warning (gap, overlap, too
  few), the sets a lap counts, and what a reserve or library entry
  would add (the tracked muscles the lap misses).
- `workout/reducer/`, `workout/planning/` — set transitions, rest,
  calibration rungs (climb, settle, re-settle) and the weight log entries
  they make; warmup ladders.
- `template_library.rs`, `onboarding.rs`, `progress.rs`, `recovery.rs`,
  `weight_units.rs`.

## Core API tests — the seams between calls

`core/tests/api/` drives the account through `Call` and `View` exactly as
the app does: onboard → home → start-from-template → complete → end → the
next plan follows from the session. Each reason (and the plan against last
time first), time away cutting the max,
an override as a new start, the program's `sets.per_lift` giving the
sets, Home's preview equal to a start at the same moment and
to the template editor's `GetTemplatePlan`, library copies (onboarding,
adding without duplicating, into the rotation, the plans), an
added lift fitting around the planned ones, a started workout following
its recorded decision whatever the rules say now, a lift without its
decision refused, every weight-log cause, the ramp, and the kg path live
here, because they only appear **between** two calls. So do the program's:
a program set plans and is kept, a bad one is refused, one can't drop a
lift the account has done, a custom exercise trains end to end, an app
edit rebases onto a program set meanwhile, a workout keeps its rules, a
reset keeps the workouts and custom lifts, and a draft can be simulated.

**Every test also checks that replaying its recorded events rebuilds exactly
the same account** — the property the phone and the server both rely on.

### One build reading what another wrote

A phone and the server are seldom the same build, and an account is switched
to counting by small muscles while its phones are in use. Every API test runs
twice, with an account that isn't switched (`api`) and one that is from the
start (`api_switched`), and when a test ends its account's events are folded
again with the switch put in at other places: nothing the person did may be
lost (`core/tests/api/builds.rs`). A write no test there calls fails
`every_write_is_tried_over_the_switch`; a new kind of event is covered by
being in `stored_events.pb`. The server's tests run once more with
`SMALL_MUSCLES=1`, as production will, and
`src/server/sync_tests/stream/switch.rs` takes one account over the switch with
a phone training, a phone away and an older app. `core/tests/api/fields.rs` reads a
programme's fields off the types and tries each that is new, everywhere it
could be, by every way a programme comes in. `core/tests/api/merged.rs` has two
phones change one programme apart, by hand and at random, and asks that what
they make together is sound and can be changed again.

`scripts/released_reads.sh` does the same with the core of the oldest app
still let in (`MIN_APP_VERSION`): each account those tests made, read by that
release and by this build.

## Progression scenarios and the rotation

`core/tests/progression_scenarios/` drives scripted lifters through the
API and writes what they were told to `testdata/progression_scenarios.json`
(`make progression-explorer` rewrites it and builds the explorer page).
Its rotation run onboards Full Body, Upper, Lower and StrongLifts A and B
into the rotation and for three weeks (Mon, Wed, Thu, Sat) starts whatever
Home suggests, doing every set; each day's pick, reason and every
template's score go in the snapshot, and the explorer's Rotation tab draws
them as a calendar and a timeline beside the rotation check. The test
fails if a template is suggested two training days running while another
had rested muscles behind, if one is suggested while its first lift's
muscle is recovering and another was ready, or if Full Body takes over
40% of the days. A rotation template never suggested is flagged as info:
a short template whose muscles a bigger one also trains (StrongLifts B
beside Lower and Full Body) rarely comes within a fifth of its score.

## Events no phone writes

`core/tests/hostile_fold.rs` folds what only a hand-made or corrupt event
holds, as a partner's phone or the server would: a decision at an absurd
weight or with billions of sets folds in seconds and bounded memory, and
every time in the stored events pushed to the ends of i64 folds and reads
without overflowing.

## Invariant fuzzer

`core/examples/fuzz.rs` runs the core in-process, as the phone does, with
several simulated users driving randomised but realistic sequences —
onboard, set overrides, start from a template or an exercise list, start
and complete sets, skip warmups, delete and edit done
sets, add/adjust/remove/reorder exercises, end the workout (sometimes
twice).

After **every mutation** it re-reads the workout and asserts, among others:

| Invariant | Catches |
|---|---|
| Completed sets reference an existing proposed set, at most one each | Orphans, double completion |
| `workout_order` is unique among live sets | The "sets jump around" class of bug |
| `next_up_set` is one of the workout's sets and not already done | Bad next-up derivation |
| A start records exactly Home's preview at that moment, and the workout is its recorded decisions laid out | Plans that drift between screens, a fold that plans |
| An override is the lift's next plan | Overrides lost or ignored |
| At most six calibration rungs per exercise | Runaway ramps |
| A done set has `ended_at_ms`, wasn't started after it ended, rests after it ended | Time faults |
| Weights finite and non-negative, reps non-negative | Arithmetic and rounding faults |
| No active workout after `EndWorkout`; a re-fired `EndWorkout` changes no plan | Leaks, a session counted twice |

And after each user: **replaying the event log rebuilds the account**.

```bash
make fuzz-api                                   # random seed
make fuzz-api FUZZ_USERS=20 FUZZ_SESSIONS=25    # heavier
cargo run --release -p schlift-core --example fuzz -- --seed 42   # replay a failure
cargo run --release -p schlift-core --example fuzz -- --seed 42 --dump-dir out/   # each user's log, an EventBatch
```

`--dump-dir` writes every user's event log, so two builds can be checked
to plan the same seed identically. The fuzzer runs on the built-in
program.

A failure groups violations by invariant and prints the seed to reproduce it.
Exit status is non-zero, so it gates CI (`make fuzz-api-ci`, the `fuzz` job
in `tests.yml`).

**Validate the validator.** "No violations" only means something if the
fuzzer can fail. When adding an invariant, break the code deliberately and
confirm it trips.

## Server tests

- `src/server/sync_tests/` — pushed events fold into the same account, a
  resent batch is placed once, two devices' events are placed in the order
  they arrive, the largest push (and the same again) is placed in seconds,
  a push after the account is deleted stores nothing, events read back as
  they were pushed; and over a real server on a local port: a partner's
  progress arrives as it happens, a late partner gets the workout so far
  and only the workout, discarding the workout leaves the session, a
  heartbeat is answered, a deleted account cannot push again, a signed-out
  stream is sent nothing more (not even another device's events), an
  expired one likewise once its recheck is due, a deleted partner leaves
  the others' session, a new profile reaches partners without the body
  weight, a device catches up and hears the others, a stranger is turned
  away.
- `testkit/tests/devices.rs` — three devices of one account training
  offline and syncing in random pieces and orders: each always shows what
  its events fold to, and all end on the server's log and account
  (`DEVICE_SEEDS=300` for more interleavings than CI).
- `src/server/multiplayer_tests.rs` — the session roster and
  training-together history through the real handlers.
- `src/db/auth.rs` — every table with a `user_id` column references
  `users(id) ON DELETE CASCADE` (discovered from the schema, so a new table
  can't be missed), deleting an account leaves nothing of it and touches no
  one else, logins are stored hashed and expired ones cleared.
- `src/db/migrate.rs` — a fresh database starts at the latest version, a
  database from 0.26 (version 13) moves to the baseline's schema with
  `session_members`' times in ms and the 1.0 rewrite queued, and one from
  before 0.26 is refused.
- `src/mcp/tests/`, `src/db/assistants.rs` — only safe redirect URIs
  register; an assistant registers, is allowed, trades its code (with the
  PKCE verifier) and refreshes its tokens, validates and sets a program
  (a broken one refused); a grant from consent to revocation.
- `core/tests/stored_events.rs` — one of every fact, as stored
  (`core/tests/testdata/stored_events.pb`, moved from the JSON stored
  before 26.52.3, `stored_events.json`), is the same bytes written again:
  no field renumbered or retyped without a rewrite. Every field of every
  message a fact holds is set in it or the every-fact history. A new fact
  must be added there.
- `core/tests/rewrite.rs` — the events stored before 2.0, one of every fact
  (`stored_events_before_2_0.json`, never changed), move to exactly the
  start of `stored_events.json`.
- `make fuzz-decode` — random and damaged bytes through every reader of
  events: nothing panics, and what reads writes the same bytes again.
- `make fuzz-inputs` — the same idea steered by coverage, over events, imported
  files, programme edits and formulas (`fuzz/`). It runs every night, not on
  pull requests: see [security.md](../security.md).
- `testkit/tests/golden.rs` — twelve weeks of a seeded lifter's training, as
  stored (`testkit/tests/testdata/golden_events.json.zst`), still fold to
  the same account, read as the app reads it (home, workouts, progress,
  settings: `golden_views.json`). `GOLDEN=views` rewrites the views to
  review a deliberate change in the diff. The lifter (`schlift_testkit`)
  trains through the phone's own store; the load test's clients use it too.
  For 1.0 both histories were moved by `core/src/rewrite.rs` rather than
  recorded again, their views checked to be the earlier core's with every
  time in ms. A second
  history (`golden_every_fact_*`) holds every kind of fact, an assistant's
  program and app edits to it included.
- `core/src/session.rs` — a session partner's phone, holding only their
  workout's events, sees exactly what their own screen shows (in pounds and
  kilos); only workout facts are shared; a partner goes off show after
  ending or going idle.
- `src/server/sync_tests/stream/` — a partner's sets reach the others
  as events as they happen; one who opens the app mid-workout gets the
  workout so far; heart rate and the rest of an account never leave it;
  one who ended keeps sending that workout, late events and catch-up
  included, and nothing of their next.
- `src/server/multiplayer_tests.rs` — a member who never trained, or never
  pressed End, is out of the session days later and their next workout is
  their own; starting another workout leaves.
- `src/server/auth/test_login_gate_tests.rs` — the `test-auth` gate on `TestLogin`, both branches.
- `src/demo_seed.rs` — the demo users seed (`test-auth`), and the walk over
  their history rises.
- `app/native/src/store/tests.rs` — the phone's file: a reopened file is the same
  account, someone else's file is refused, its own events leave `pending`
  once placed, another device's go first and its own replay after, what the
  server lacks is offered again, heart rate is gathered and recorded once
  when the workout ends, a file from before 1.0 keeps only whose it is and
  its pending events, moved to 1.0, for the server to resend the rest, an
  export opens as the same account.
- `src/db/ledger/tests/refold.rs` — among the ledger's, the move to protobuf:
  the files' events, stored as JSON, are written again in their places,
  with a snapshot by these rules; the old files are kept aside, and it runs
  once.
- `src/db/ledger/tests/unnamed.rs` — a file the index doesn't name goes at
  start only once its events are in those it does: one from a write that
  never committed, or beside a database older than it, stays, unread, and
  nothing merges it or writes over it.

## Dart tests — against the real core

There is no Dart copy of the rules and no parity fixtures. The Dart tests run
the real core: `app/test/support/provider_harness.dart` loads the host build
of `app/native` from `target/debug/` and gives each test an in-memory
account. So `cargo build -p schlift_native` must run first — `make test-app`
does it, and so does CI before `flutter test`.

Most of them run on the harness; a few need no core at all.

- `test/providers/` — the providers as views over the core: the workout
  (start, done/undo taps, warmups, ending and the next plan on Home, the
  session recorded once, a ramp question not asked again after a reload),
  settings (the unit read back, every plate coloured in either unit), and
  auth with no server (a saved session published at once, what sign-out
  and a lapsed session keep).
- `test/services/` — the watch snapshot and the coordinator's sign-out,
  page tracking.
- `test/screens/`, `test/widgets/` — real screens and widgets on the
  harness: Home's rotation and time control, the template editor, the
  status box, the ramp question dialog, the partner ticker, the heart-rate
  chart's labels.
- `test/logic/` — display helpers and the "who lifts next" rules.
- `test/tutorial/`, `test/grpc_recovery_test.dart` — the tutorial's seen
  flag, and retrying a read after a reconnect.
- `test/screenshots/` — real screens at phone size
  ([`docs/testing/app-harness.md`](../testing/app-harness.md)).

## E2E scenarios

`make e2e` runs the real app, built once for Linux and run headless, many
scenarios at once, against a local backend
([`docs/testing/e2e-scenarios.md`](../testing/e2e-scenarios.md)). Partners are
*API peers* (`app/integration_test/support/api.dart`) that act like phones:
each has its own in-memory core, records events on it and pushes them over
`Sync`. A peer logged in as the app's own user only reads, so what the app
shows is the app's own doing.

## Where coverage is thin

- **Wearable protocol** is untested end to end; the watch companions have no
  automated tests.
- **The fuzzer is single-account.** Multiplayer is covered by the server
  tests and e2e scenarios, not by randomised sequences.
