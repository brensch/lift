# Local-first: the account on the phone

The app works fully offline. The account lives on the phone, in one SQLite
file, and the phone runs every rule itself: the Rust core (`core/`) is linked
into the app. The server keeps a copy of each account for multiplayer, the web
and analytics, and runs the same core over it. Only multiplayer needs the
network.

```mermaid
graph LR
  subgraph Phone
    UI[Flutter screens] --> P[providers]
    P -->|method + proto bytes| N[app/native: Store]
    N --> C[core: Account, apply, api]
    N --> F[(account file: events, pending, meta)]
    N -.->|export| X[(exported file: events + readable tables)]
  end
  N -->|pending| S[AccountSync: Sync stream]
  S <-->|its events up, everyone's placed events + session down| SV[server: Sync]
  SV --> C2[core: same crate]
  SV --> DB[(ledger: event files + snapshots)]
  SV --> W[web: read-only RPCs]
```

## The account is a fold of events

`core/src/account.rs`. Every write the app makes records an `Event`
(`core/src/events.rs`): a workout started, a set done, a program set or a
template edited, a setting changed. An event is a fact, stored and synced as
protobuf (`Event` in `proto/workout/v1/events.proto`: `seq`, `id`, `at_ms`
and one `Fact`), and read as JSON only by people (`schlift ledger events`,
an assistant's live feed):

```text
12  1793680431250  9b1c…  SetCompleted  {"workout_id":"…","proposed_set_id":"…","actual_reps":5,"actual_weight":135,"completed_at_ms":1793680431250}
```

Until 26.52.3 events were stored as JSON; only `core/src/legacy/` reads
that, for the one-time move (`proto-events`) and an old export brought in.

- `seq` — its place in the account's history, given by the server: 1, 2,
  3…, no gaps. 0 while it is only on the device that recorded it.
- `id` — random, made by the device. Every id the event creates (the
  workout, its sets, a template) is derived from it (`core/src/ids.rs`).
- `at_ms` — the device's clock when it happened, unix ms. The fold never
  reads a clock.
- the fact — one of the `Fact` variants, named by its key. A field at its
  default is not written (`crate::is_default`), and reads back as it.

A fact is what the rules decided, never the request that led to it:
`WorkoutStarted` carries every lift's decision (sets, reps, weight, the max
and the reasons) and the program's rules it lays its sets out by,
`Onboarded` the starting weights and the workouts copied from the library
as they were, `ProgramSet` the whole program document, every time is
filled in (unix ms, in a field named `*_ms`). The fold lays those out; it
never plans and never consults the library, so a change to the rules, or to the app's requests, changes
nothing already recorded. The protos are only the API: facts hold proto
messages (a decision, a starting weight) but are not messages themselves.

### The program in the log

The account's training rules are its program (see
[workout-lifecycle.md](workout-lifecycle.md#the-program)). Two facts change
it:

- **`ProgramSet { program, author, note }`** — the whole document, inline as
  JSON, validated when it was recorded. `author` is `app`, `migration` or
  `mcp:<client>`. The latest one plans; the account keeps every one by its
  event id (`Account::programs`), so the history can be shown and an older
  one set again. With none, the built-in program (`core/programs/default.json`,
  no workouts) plans.
- **`ProgramEdited { edit }`** — one change the app made to the program's
  workouts (`save`, `delete`, `reorder` with an optional `rotation_count`,
  `add` library copies). It is an op, not a document: it applies to
  whatever program is current when it folds, so an edit made offline lands
  on a program an assistant set meanwhile instead of undoing it. One that
  would leave the program invalid folds as nothing.

A workout records the program it was planned under: `WorkoutStarted`
carries `rules`, the part of that program laying its sets out reads (the
estimate, warmups, calibration, equipment and the workout's own exercise
definitions). `ExercisesAdded` carries the added lifts' `definitions` the
same way. So a workout folds the same on a session partner's phone, which
holds only that workout's events, and on a replay where a program set
elsewhere was placed before a workout started offline.

A field may be added to a fact freely (old events take its default). A
change to a fact's shape — a field renumbered, retyped or dropped, in a fact
or in a proto message a fact holds — is a step in `core/src/rewrite.rs`, which
moves what is stored to the new shape, and a `MIN_APP_VERSION` bump in the
same release, so no app writes the old shape again. The server runs a
pending rewrite once over every account at startup
([below](#on-the-server)); the phone runs it over the events it still
holds unsent, and is sent the rest again. `core/tests/stored_events.rs`
holds `core/tests/testdata/stored_events.pb`, one of every fact as the
core writes it, and fails on bytes that change; a new fact goes
there.

The two are never updated at the same moment. What travels between them is
what is stored (`core/src/sync.rs`: an `EventBatch`, zstd), so an app and a
server a field apart read each other as proto3 does: a field one doesn't
know is skipped, one it lacks takes its default. A change past that (a
field renumbered or retyped) is a rewrite, with `MIN_APP_VERSION` raised in
the same release, and the sync fields moved to new numbers, so an app and a
server on either side of it see nothing from each other rather than
misread it (26.52.3 did so for the move from JSON).

A new kind of fact is safe for older apps: one they don't know reads as
`Fact::Unknown` and folds as nothing, its bytes kept as the server sent
them (`Store::receive_as_sent`), so they carry on syncing and fold it once
updated. The server refuses a push of a kind it doesn't know. Before anything depends on the new kind — before the
server or a tool writes one into accounts — require the app that knows it
(`MIN_APP_VERSION`).

`WorkoutDiscarded` throws a workout away, under way or finished: the fold
removes it, so it is gone from history, plans and maxes as if it never
happened, while its events stay in the log.

`BodyWeightMeasured { weight_kg, measured_at_ms, from_health }` is one body
weight: entered (at the tap's time) or read from Health (at when Health
measured it). The fold keeps every one, by when it was measured
(`Account::body_weights`); the last is the person's weight, shown first on
Body and counted in a workout's calories. The core records Health's
only when it was measured after the latest (`RecordBodyWeight` with
`if_newer`), so reading Health on every open and every workout's start
writes nothing until it changes. It isn't a workout's, so session partners
never get it. The server's `users.body_weight_kg` still holds the latest
for apps from before the account kept them: the app writes a weight there
too, and carries one set there by such an app into the account.

Whatever else the person measures of their body is theirs to name.
`BodyMeasureAdded { name, unit }` starts a measure (its id is the event's),
`BodyMeasureEdited { measure_id, name, unit }` renames it, and
`BodyMeasureRemoved { measure_id }` takes it away with its readings.
`BodyMeasured { measured_at_ms, values }` is one sitting: a value for each
of some of the measures, kept in each one's readings by when it was taken
(`Account::measures`). The Record page sends the weight and the measures
together (`RecordMeasurements`): a `BodyWeightMeasured` and a
`BodyMeasured` at the same time, both checked before either is recorded.
Like a weight, none of these is a workout's, so partners never get them.

So `Account::fold(events)` is deterministic: the phone and the server build
the same account from the same history, ids and times included. Every test
in `core/tests/api/` and every user in the fuzzer (`core/examples/fuzz.rs`)
checks that replaying the recorded events rebuilds exactly the account the
calls left behind.

`Account::apply` changes the account by one event, all of it or (on an error)
none of it. `Account::replay` folds in an event already in the log: it takes
its place whether or not it applies (an event made by different rules is a
no-op, never a gap). A start or an add that names a lift without its
recorded decision is refused, so a log without decisions can't fold into
empty workouts.

`HistoryImported` brings history in as it was: finished workouts with their
sets, and the starting weights of lifts never done. The plan walks
imported workouts like any others. It is how the tutorial and the demo
accounts are seeded, and how existing accounts were brought into this
log's shape.

## The API

`core/src/api.rs` (its parts in `core/src/api/`) answers the app's RPCs from an `Account`, with the existing
request and response protos. `View` is every read (home, a workout, history,
progress, settings, the program); `Call` adds the writes, each of which decides its fact,
records it as one event (a batch of workout mutations records one each) and
answers from the account after it. `api::call(call, "StartWorkout", bytes)` dispatches by gRPC method
name, so the app keeps its generated types and only the transport changed.

The program's RPCs are core-only (the phone and the server's MCP tools call
them; no gRPC service exposes them): `GetProgram` (the current program's
summary and JSON, the earlier ones, the guide), `GetProgramVersion` (one
earlier document), `SetProgram` (validate against the account, then record
`ProgramSet`), `ResetProgram` (the built-in rules, or with `to` an earlier program's, with the current workouts
and any of the program's own lifts they or the history name),
`ValidateProgram` (a draft's problems, each with its path),
`SimulateProgram` (`core/src/simulate.rs`: a draft run over the recorded
history and forward N sessions; nothing is recorded) and `ListExercises`
(the program's exercises as the app shows them). The template RPCs
(`SaveTemplate`, `DeleteTemplate`, `ReorderTemplates`,
`AddLibraryTemplates`, `ApplyLibraryPlan`) record `ProgramEdited`.

## On the phone

- `app/native` is the core's host shim, built into the app by cargokit
  (`app/rust_builder`) and bridged by flutter_rust_bridge (generated Dart in
  `app/lib/gen/native`, regenerate with `flutter_rust_bridge_codegen
  generate` in `app/`). Its `Store` (`app/native/src/store.rs`) keeps the
  account in memory and the file on disk: `base` (the account as placed up
  to a seq, written down with `schlift_core::snapshot`), `placed` (events
  the server placed after the base, folded into it every
  `FOLD_PLACED_AT` and deleted), `pending` (this device's events not placed
  yet, in the order recorded) and `meta` (whose account, the id of the last
  placed event). The account shown is the base, the placed and the pending
  folded on. The template library is built into the core
  (`templates/library.yaml`); nothing of it is synced or stored. A write is
  in the file before the app is answered.
- The account's past workouts are shared (`Arc`) between the placed account
  and the one shown, so refolding after a write copies only what changed.
- Heart rate is gathered in the file's own `heart_rate` table while a
  workout runs, and recorded once it ends: one `HeartRateRecorded` with
  every reading (each gap and each change of bpm, packed repeated
  fields). It is never folded into the phone's account: what each workout
  recorded is kept apart, its readings encoded, in `workout_heart_rate` (by workout,
  written in the same transaction as the event that says it; a discard
  deletes it), so the account whole the server sends (which leaves heart
  rate out, and comes after every release that changes the core) never
  takes it. Readers that need it (the chart, the workout file, the export)
  read it from there. A workout the phone keeps none for (a new install)
  is filled in the background from `ListHeartRates` (which workouts the
  server holds any for, from its index) and `GetHeartRates` (50 a call);
  one the server holds none for is kept as none, once ended an hour.
- Who trained in each group session is kept in `session_roster`, written
  from History's one `GetSessionRosters` call, so a past workout opens with
  it. A past workout missing either waits up to a second for the server
  before it opens, online only.
- A file from an earlier format (`PRAGMA user_version` other than the
  store's `FORMAT`, 4) keeps only whose it is and its pending events, moved
  to the current shape by `core/src/rewrite.rs`; the base and placed
  events are dropped and the server sends the account again
  (`Store::open`).
- The account is the user's: Settings → Export writes the file with the
  readable tables of `core/src/projection.rs` beside it (every workout, set
  and lift's decision as plain tables). Only an export has those tables.
- The account files (`accounts/<user>.sqlite` in the app's support
  directory) are kept out of Android Auto Backup and device transfer
  (`app/android/app/src/main/res/xml/`): a new install always pulls the
  account from the server.
- `app/lib/services/local_core.dart` is the Dart doorway; `WorkoutServiceWrapper`
  makes the app's calls through it. Providers hold no rules: each action is one
  call, and what's on screen is the core's answer.
- The tutorials run on in-memory accounts (`app/lib/tutorial/tutorial_account.dart`,
  `workout_tutorial_account.dart`) built through the same API, which count
  muscles as the person's own does; the Dart tests run on in-memory accounts
  too, against the host build of `app/native`.

## Sync

`AccountSync` (`app/lib/services/account_sync.dart`) holds one bidirectional
stream open while the app can (`SyncService.Sync`), straight to the server's
own TLS listener (`schlift.com:8443`, `src/tls.rs`). The server decides the
order of an account's events; the phone records without waiting for it.

- **Open:** `SyncOpen` says where the phone is: the last seq it holds, the
  id of the event there, the rules it folds by (`schlift_core::FOLD`) and
  the ids of its pending events. The same last event: nothing to send but
  the head. Anything else (new, behind, or a history that parted from the
  server's): the account whole (`AccountState`: the snapshot, its seq and
  last id, and which of the phone's pending the server has written
  already, which leave `pending`). Nothing is read from the event files to
  answer an open by the server's own rules.
- **Other rules:** a phone folding by other rules than the server's (the
  release going out while the new one waits in review, or a new app before
  its backend) can't read the server's snapshot, but folds events like any:
  it gets the events after its last from the files and folds them itself. Only a history that parted from
  the server's (its last event isn't the server's at that seq) can't be
  caught up so: that phone is told `app_update_required`. A phone whose
  base is by older rules than its own (just updated) opens from nothing;
  sent every event from the first, it lets the base go and folds them all
  (`Store::receive`). So the backend and each store's app can ship on their
  own days; `MIN_APP_VERSION` is what turns an old app away, when a new
  kind of fact is about to be written.
- **Up:** the pending events, an `EventBatch`, zstd (`core/src/sync.rs`),
  after each write and on every new stream.
- **Server:** each pushed event it doesn't hold (by id, against what it
  holds, what it wrote in the last five minutes and, on a stream's first
  push, what it wrote while the phone was away) is held in memory and sent at once, unplaced, to the account's
  session partners (`Change::Live`). The account is written when its
  workout ends, with the next batch (every 2 s); a workout abandoned is
  written after 30 min without an event, and a write outside a workout
  once quiet for 90 s. Then its devices hear the events placed: that is
  the ack. A write no phone holds (a change sent, an assistant's note)
  is written at once.
- **Down:** placed events, from whichever device, in the server's order;
  the head, answering a heartbeat; the account whole when the phone fell
  behind; whole each time, on connect and on every change, who is in the
  caller's session and the requests to join them; and each session
  partner's workout as events, folded on this phone
  ([multiplayer.md](multiplayer.md)).
- **Phone:** `Store::receive` takes placed events in order and its own
  leave `pending`; `Store::receive_account` takes the account whole as its
  base and keeps what is still pending on top. A phone shows itself
  unsynced only for events waiting over two minutes outside a workout
  under way.
- **Import:** an export only adds. A phone holding nothing placed takes the
  export's base and placed as they are; otherwise each event the phone
  holds neither placed nor pending goes to `pending`, and the server skips
  any it has written. The phone keeps no ids of what its base holds, so
  the next stream opens from nothing (`Store::opens_after`), naming what
  waits, and the server says which of it is written, among every id the
  account holds. It looks as far back for any pushed event recorded over
  12 hours ago (`LONG_AGO_MS`), which covers an app that doesn't reopen.
  Until it answers, a workout the account has isn't started again. A
  damaged file is refused whole.

The stream is only the fast path. A pending event is resent on every new
stream until it comes back placed. The phone heartbeats every 30 s and
redials when nothing has come back for 75 s; HTTP/2 keepalive pings every
60 s keep NATs from idling the link out.

## On the server

The ledger (`src/db/ledger/`) keeps the accounts:

- **In memory, per account in use:** only the events a phone sent that
  aren't written yet, its head and last id, and the workout under way. No
  folded account. Past a memory budget (`LEDGER_MEMORY_MB`) the workouts
  held longest are written early.
- **Written together, every couple of seconds:** the events of every
  account due a write go into one Parquet file (`events/date=…/hour=…/`,
  sorted by account and seq, with `kind` and `workout_id` columns), their
  heart rate into one typed file (`heart_rate/…`: user, workout, times,
  bpm), and each account's new snapshot (`account_snapshots`: the old one
  with the events folded on) into SQLite, with the files' index
  (`event_files`, `heart_rate_files`), in one transaction. A file the index
  doesn't name was never committed, or has been replaced.
- **After a release changes the rules**, each account's snapshot is folded
  again from the files when it is next written or opened. A round of
  writing folds at most 64 such accounts, four at once, after writing the
  accounts that need no fold, so a release holds up no one else's acks. The
  account, its seq and its last id come from one read of the files, so a
  write meanwhile is in all of them or none.
- **A rewrite** (a stored shape changed, `core/src/rewrite.rs`) runs once
  at startup, before anything is served, when `ledger_rewrites` names one
  not done (`Ledger::rewrite`): every account's events are read from the
  files the index names, one account at a time, written again in the new
  shape (each in its place) as new files under `events/rewrite/`, and in one
  transaction the index points at those, each snapshot is folded from them
  and every rewrite waiting is marked done. An event that doesn't move
  whole (doesn't read, isn't its seq and id, isn't the same bytes written
  again, a count not the index's) stops the start with nothing changed. The
  old files, no longer indexed, are then moved aside to `retired/`, as below,
  and deleted after four weeks (`Ledger::drop_retired`), so nothing of a
  deleted account outlasts the month the policy gives it.
  A database waiting on a rewrite the build doesn't know isn't opened, and
  `deploy/puller/release.sh` never goes back to a build that doesn't know
  one asked for, done or waiting (`schlift ledger rewrites-known`, `rewrites-asked`).
  A crash before the commit leaves the old index whole, and the rewrite
  runs again.
- **A file the index doesn't name** is looked at when the server starts
  (`Ledger::reconcile`), and deleted once everything in it is in the files
  the index does name: every event, by account and id; every workout's heart
  rate, as it is or as the event that recorded it. A file holding anything
  more stays where it is, unread and never merged, and each start logs an
  error naming it and how many events the index lacks. Those are a batch
  that never committed, until the phones have sent its events again, or
  files newer than a database that was put back, which may be the only copy.
  A deleted account's events don't count, and its tombstone
  (`purged_accounts`) is kept while such a file is there. When the index
  names every file, none is read.
- **Reads** (the website's `WorkoutService` and `SettingsService`, an
  assistant's MCP tools, the admin page) restore the snapshot, fold the
  events held on top, answer with the core's `View` (the same code as the
  phone) and drop it: a set done a moment ago is in the answer.
  `set_program` writes through the core's `Call` like a phone.
- **The event files** are read only to fold an account again after a
  release changes the rules (its snapshot is by other ones), for a phone
  folding by other rules catching up, by a rewrite, for a session
  partner's workout under way that memory no longer holds from its start
  (one written before a restart, or in pieces), and by compaction, which
  merges a closed hour's batch files into one and a closed day's into one
  (`src/db/ledger/compact.rs`). The layout is Hive's, so DuckDB reads it
  as it is: `read_parquet('events/**/*.parquet', hive_partitioning=true)`.
- **Every read of the files holds a lease** (`src/db/ledger/files/lease.rs`),
  events and heart rate alike: the index is asked which files hold what
  it wants and those files are held, together, so the read sees one state
  of the index (each event once) while compaction swaps files under it.
  Compaction commits the new index, then deletes each file it replaced
  once no lease holds it. A file is read only through its lease, so no
  read can open a file compaction is deleting. After a crash nothing is
  held, and the files the index no longer names are deleted at the next start.
  DuckDB reading `events/**/*.parquet` straight off the disk is outside
  the leases: it may see an input compaction replaced beside the merged
  file that holds its events again (until the input is deleted), and a
  file the index doesn't name. Ask the index (`event_files`) which files to
  read, or dedupe on `(user_id, id)`.
- A pushed event is checked first (`Event::plans_are_sane`): a
  `ProgramSet` must hold a program with no errors, since every device
  folds it.
- Changes are told only to the streams they concern (`src/db/changes.rs`):
  an account's new events, membership and join requests to that user's
  streams, a session's to its members' — however many are connected, a
  stream wakes only for its own.
- Multiplayer: the server routes each member's workout events to the
  others' streams and keeps only who is in which session; every phone
  folds its partners' status itself. A pushed EndWorkout takes the caller
  out of their session, their result still on show. Membership, invites
  and join requests stay server-side RPCs: they need the network anyway.
- A workout's session is recorded on it by the phone (`SetWorkoutSession`)
  when the stream reports one, so "trained with" works from the account.
