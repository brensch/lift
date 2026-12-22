# Account events as protobuf

Status: built on branch `proto-events` (draft PR, held for 26.52.3). It
supersedes #360 (the `SetByHand` → `SetWeight` rename), whose work it
includes. This is the design as revised after a four-expert review panel;
§12 lists what the panel changed.

## Why

Every account is a log of events (`core/src/events.rs`). Until now they
were a serde `Fact` enum of 36 Rust structs, some holding prost types that
`core/build.rs` gave serde derives, stored as JSON (the server's Parquet
event files, the phone's SQLite `placed` and `pending`) and synced as zstd
JSON inside `bytes` fields. So the shape of the most important data in the
system was defined by Rust structs and serde attributes, not a schema; a
renamed Rust field was a stored-shape change; every event carried its field
names.

After this change there is one schema, `proto/workout/v1/events.proto`.
Renaming a field is free. Only the programme document (and parts of it)
stays JSON, inside string fields, because the assistants edit it as JSON.

## Decisions made by the owner

- One proto schema; every fact a message; the programme stays a JSON
  document inside a string field.
- **No dual format, anywhere in an app.** 26.52.3 speaks protobuf only;
  the server speaks protobuf only. Apps before 26.52.3 get the standard
  update page through `MIN_APP_VERSION=26.52.3`. The one reader of the old
  JSON is a frozen module used by the one-time rewrite (§5) and by the
  move of a phone's file and old exports (§6).
- Everything in 26.52.3 ships at once (#361, #362, #363 and this). The
  `SetByHand` → `SetWeight` rename (#360) is folded in.

## 1. The schema

```proto
message Event {
  int64 seq = 1;    // the server's place for it; 0 until placed
  string id = 2;    // the device's; ids it creates derive from it
  int64 at_ms = 3;  // the device's clock
  Fact fact = 4;
}

message Fact {
  oneof kind {
    SetCompleted set_completed = 1;   // numbered by how often each is stored
    SetStarted set_started = 2;
    ...
    Retired retired = 37;
  }
}

message EventBatch { repeated Event events = 1; }   // what sync carries
message RawBatch { repeated bytes events = 1; }     // the same bytes, unread
```

- **The envelope and the fact are apart.** `Event` is the envelope;
  `Fact` is one message holding the oneof, so a fact is a value of its own:
  `ChangeAnswered` carries `repeated Fact` (what an accepted change does,
  no seq, id or time), not events with empty envelopes.
- **Numbering by frequency.** A field number up to 15 is a one-byte tag.
  The kinds stored most (from the golden histories, which are months of
  real training: sets started and completed are ~90% of every account,
  then workout starts and ends, heart rate, the ramp's answers) take 1–15;
  the rest follow, grouped. The census (§8) is run on production before
  the merge to confirm the order; once a build with this schema has been
  given to anyone (TestFlight, Play testing), the numbers are final.
- **Never reuse a number.** A removed field or kind is `reserved` (number
  and name). Renaming is free: only numbers are stored.
- **Field types.** Times `int64 *_ms`, weights `float`, enums as their
  enum type. Today's `Option<_>` fields are proto3 `optional`.
  `ChangeOp.SortLift.weights` is a `map<string, float>` generated as a
  `BTreeMap`, so it encodes in key order and an event is always the same
  bytes.
- **The programme as JSON.** Where a fact holds a programme or part of one
  the field is a `string *_json`, the document as the core writes it:

  | fact | field | Rust type in it |
  |---|---|---|
  | `ProgramSet` | `program_json` | `program::Program` |
  | `WorkoutStarted` | `rules_json` (empty: built-in) | `program::Rules` |
  | `ExercisesAdded` | `repeated definitions_json` | `program::ExerciseDef` |
  | `Onboarded` | `repeated workouts_json` | `program::WorkoutDef` |
  | `ProgramEdited.SaveWorkout` / `AddWorkouts` | `workout_json` / `workouts_json` | `program::WorkoutDef` |
  | `ChangeOp.SetProgram` | `program_json`, `repeated edits_json` | `Program`, an edit |

  `ProgramEdited` and `ChangeOp`, serde-tagged Rust enums before, are
  oneofs of small messages.
- **Retired kinds** (`ProgramSuggested`, `SuggestionAnswered`, what
  changes were first): no version writes or folds them, accounts still
  hold them. Each becomes `Retired {}`, an empty message: its content is
  gone (nothing read it), its event stays, so no seq moves.
- **Heart rate.** `HeartRateRecorded` holds its readings as packed
  `repeated uint32 gaps_ms` (the gap to each reading after the first) and
  `repeated sint32 bpm_changes` (each bpm's change from the one before,
  the first from 0): delta-encoded varints, about two bytes a reading
  before compression, with no hand-written packing, base64 or nested zstd.
  `RecordedHeartRate` (what the server sends a phone for a workout's heart
  rate) carries the same two fields, and the phone's `workout_heart_rate`
  keeps them as the message's bytes.
- **Sync's `bytes` fields are new fields.** The batch moves from
  `SyncRequest.events` (4), `Events.packed` (1) and `PartnerEvents.packed`
  (2), which meant zstd JSON, to new fields meaning zstd `EventBatch`; the
  old numbers are reserved. A change of what a field means is a new
  number, and an app and server on different formats see an empty batch
  instead of bytes they misread (see §7, review builds).

## 2. The Rust types

- **`Fact` and `Event` stay the domain types**: the fold and the API match
  on `Fact::SetCompleted(f)` and read `f.workout_id`, as before. The fold
  does not move or change.
- **29 facts are the generated prost messages** themselves, re-exported
  from `events`. **7 are domain types** (`WorkoutStarted`,
  `ExercisesAdded`, `Onboarded`, `ProgramSet`, `ProgramEdited`,
  `ChangeProposed`, `ChangeAnswered`), because they hold parsed programme
  types the fold reads; each implements `wire::Message` (to and from its
  message) by hand, with full struct literals (no `..Default::default()`,
  so a field added to the message fails to compile until it is handled).
- **One table, `facts!`** (`core/src/events.rs`), lists every kind once:
  the variant, its type. It generates the `Fact` enum, `Fact::name()`,
  and the conversions `Fact` ↔ `pb::Fact` (for the 29, the identity). A new
  kind is one line here, its message in `events.proto`, and its fold.
- **Names.** `Fact::name()` is the message's name (`SetCompleted`), used
  only for the Parquet `kind` column (kept for DuckDB), logs and the
  live feed. A test freezes the list of names against the oneof numbers,
  so a renamed kind fails it.
- **No serde on generated messages.** `core/build.rs` no longer derives
  serde on any prost type. What needed JSON of them:
  - the snapshot's pending change and phase start (JSON strings in
    `AccountSnapshot`) are now the messages themselves (new fields; the
    old reserved; a snapshot is refolded anyway, the `FOLD` stamp changes);
  - the MCP live feed and `schlift ledger events` print facts as JSON
    through `pb::ToJson`, generated from the descriptors (below), with a
    `*_json` field printed as the document it holds under its name
    without `_json`, so the feed reads as it did;
  - the old JSON events: only `core/src/legacy/` (§5).
- **Generated from the descriptors**, in `core/build.rs` from the
  `FileDescriptorSet` prost-build writes, for every message reachable from
  `Fact`: `pb::Finite` (no NaN or infinity in any float, through nested,
  repeated, optional, oneof and map fields) and `pb::ToJson`. Nothing
  hand-keeps a list of fields.
- **`Event::reads_back`** (refuses an event that wouldn't survive being
  stored) is: its message is `Finite`, and the message reads back as the
  fact (the programme documents parse). It was a JSON round trip.

### `core/src/events/wire.rs`

The one place an event becomes bytes and back:

```rust
pub fn encode(event: &Event) -> Vec<u8>;
pub fn decode(bytes: &[u8]) -> Result<Event, String>;
pub fn split(batch: &[u8]) -> Result<Vec<&[u8]>, String>;   // RawBatch
```

- `decode` is prost's `pb::Event::decode`, then `Fact::from_message`. No
  hand-written envelope reader.
- **Limits.** An event over `MAX_EVENT_BYTES` isn't read. prost's own
  recursion limit (100) bounds nesting; besides, an answer may not carry
  an answer (`ChangeAnswered::carries`), so a fact nests at most once.
- A fuzz target (`core/examples/fuzz_decode.rs`, `make fuzz-decode`, a
  short run in CI) feeds `decode`, `split` and `sync::unpack` arbitrary
  and mutated bytes: they return an error or an event, never panic, and
  whatever decodes encodes and decodes back equal.

## 3. Unknown kinds

The rule stays: an older app keeps a fact of a kind it doesn't know and
folds it as nothing; it carries on syncing and folds it once updated.

- **A phone keeps the bytes it received.** `placed` stores each event as
  the server sent it (`RawBatch` splits a batch without decoding a fact;
  each is decoded separately to fold). A kind it doesn't know decodes to
  an unset oneof: `Fact::Unknown`, with no data, folding as nothing. The
  stored bytes still hold it, so after an update it reads as what it is
  (and the new `FOLD` refolds the base, by the server's snapshot).
- **The server refuses unknown kinds.** The server is always deployed
  before the apps that write a new kind (the existing rule), so a push
  holding an event or carried fact it doesn't know is refused; it never
  stores or forwards one.
- **Unknown fields inside a known kind**: prost drops them when the
  server decodes and writes again, as JSON did; the existing rule (a field
  that matters is only written once the server knowing it is deployed)
  covers it.

## 4. Sync

`core/src/sync.rs`: `pack` writes a zstd `EventBatch`; `unpack` reads one
(limits as before: `MAX_BATCH_BYTES`, `MAX_PUSH_BYTES`,
`MAX_EVENTS_PER_PUSH`); `unpack_raw` gives each event's bytes and its
decoding, for the phone's `placed`. `rewrite::readable_before` (sending to
26.51.7) goes: every app speaks this format. The batch is compressed whole
(ids, keys and programme JSON repeat across events).

## 5. The server: one rewrite

- **`core/src/legacy/`**, frozen, is the only code that knows the JSON
  shape: the JSON moves that were `rewrite.rs` (programme 2.0, muscle
  names, hints, amrap roles, answers, `SetByHand` → `SetWeight`), and
  serde structs mirroring every JSON fact and message as stored, then the
  move of each to today's `Event`. It is used only by the rewrite, a
  phone's move of its file (§6), an old export's import, and tests. It is
  never edited again; it is deleted when no export from before 26.52.3 is
  worth importing.
- **`core/src/rewrite.rs`** is where moves of stored protobuf events go
  from now on; its first step is `proto-events`: `legacy` → `Event`.
- **Migration 29** (`src/db/migrate.rs`, not shipped: #360's) names the rewrite
  `proto-events` in `ledger_rewrites` instead of `set-weight`. It does every
  JSON move there ever was, so it marks any still pending done with it.
- **Parquet**: the `event` column is `Binary`, the event as `wire::encode`
  writes it. The other columns stay (DuckDB filters and counts by
  `user_id`, `seq`, `kind`, `workout_id`, `heart_rate` without decoding).
  `files::read_stored` (the rewrite's reader) is the one reader that
  takes the old `Utf8` column.
- **The rewrite streams.** Accounts are read one at a time, merging the
  files' sorted rows (as compaction does), moved, checked, written row
  group by row group. It **aborts** (nothing committed, the server doesn't
  start, the old files and index untouched) on any mismatch: an event
  count, id or seq that differs from what was read, a fold of the moved
  events that differs from the fold of the JSON read directly
  (`Account: PartialEq`), or an event that doesn't decode back equal.
  Retired kinds are kept, so nothing is dropped and no seq moves; a JSON
  event that no longer reads aborts it too (it never did in the dry runs;
  if one does, that's a decision for a person, not a silent drop).
- **Snapshots** are all folded again from the moved events, in the same
  transaction, with the new `FOLD`. None is deleted.
- **Old files are moved aside, not deleted**: `reconcile` moves files the
  index no longer names into `events/retired/<date>/` (kept four weeks,
  then deleted). The backups hold them too.
- **Rollback.** A binary from before 26.52.3 can't read the files after
  the rewrite. `deploy/puller/release.sh` asks the new binary which
  rewrites the data asks for (`schlift ledger rewrites-asked`) and the previous one
  which it knows (`schlift ledger rewrites-known`, which a binary before
  26.52.3 doesn't have); if the previous binary doesn't know a done
  rewrite, it does not roll back to it and says so (the new one stays, and
  a person decides).
- **`MIN_APP_VERSION` floor in code**: the server refuses any app before
  26.52.3 whatever the environment says (`MIN_APP_VERSION_FLOOR`), so a
  mistaken setting can't let a JSON app in.
- **Tools** (`schlift ledger …`, on a copy of the data dir, never on
  production's own):
  - `verify-rewrite <data_dir>`: runs the whole rewrite on that copy and
    reports accounts, events, kinds, seq continuity, fold equality, views
    (every account's home, history and progress read before and after),
    byte idempotence (decode → encode is the same bytes), wall time,
    peak RSS and the disk before and after.
  - `census` (the folder in `DATA_DIR`): events per kind across every account, to check
    the numbering and what the rewrite will meet.
  - `events <data_dir> <user>`: an account's events, one JSON line each.

## 6. The phone

- **Format 7 → 8, in place.** `placed.event` and `pending.event` become
  `BLOB`s, `workout_heart_rate.packed` becomes `readings BLOB`. The move
  runs in one transaction on open: every placed and pending event is read
  as JSON (`legacy`) and written as protobuf; heart rate is repacked; the
  base, `meta` and the session rosters are kept. **Pending events are
  never dropped**: one that doesn't read aborts the move (the file stays
  format 7, the error is shown) rather than losing what was recorded
  offline. The base was folded by the old rules, so it is shown until the
  server sends the account again (as after every update).
- Older formats (5–6) still go through `from_before`, keeping pending.
- Measured on a desktop build: the move of a file of a year's training
  (target ≤ 50 ms) and the open after it (target: no more than +5% over
  format 7's open).
- **Exports** are the account file: a 26.52.3 export is format 8; an
  export from before (formats 5–7) imports through the same move.

## 7. Rollout

1. This PR is a **draft, held**. It contains the core, the phone's store,
   the server, migration 29's rewrite, `MIN_APP_VERSION=26.52.3` in
   `deploy/servers/production/schlift.env`, and the code floor.
2. Before merging: `schlift ledger census` and `verify-rewrite` on a copy
   of production's data dir (taken from the backup, on another machine).
   Then the puller's new `release.sh` is put on the server **before** the
   merge: a merge deploys at once with whichever is there, and the old one
   would go back to a build that can't read the moved files. It lands on
   `main` in a pull request of its own and goes out with `make servers`.
3. **26.52.3 is tagged on the held branch** (with #361–#363 landed
   into it or main), built and uploaded; both stores review it and hold
   it for manual release. Play reviews a release only once it is sent, so
   *managed publishing* is on in the Play Console first: approved, it
   waits there. (`hold=true` alone leaves a draft Google hasn't seen.)
4. Once both are approved: back up, rebase, CI, `make land`. The deploy
   runs migration 29 → the rewrite at startup → the server speaks
   protobuf only and turns apps before 26.52.3 to the update page.
5. **Release both stores at once**, straight after the deploy is healthy.

Between 4 and 5 an old app is asked to update while the store may not
show it yet (minutes to an hour). It works offline meanwhile; what it
records waits in `pending` and is moved and pushed after the update.

**Review builds** (TestFlight, Play testing, and the stores' reviewers)
meet the production server *before* the merge. Because the batches moved
to new field numbers (§1), a 26.52.3 build on the old server sends
batches the server doesn't see and gets batches it doesn't see: sign-in,
passkeys and everything on the phone work; nothing syncs, and nothing is
lost (pending stays pending, and is pushed once the server moves). This is
the simplest safe option and needs no bridge. A server-side bridge
(production accepting both before the switch) is not built; it would only
be needed if a reviewer's test depends on sync (multiplayer, the website
or an assistant seeing their workout), and it is the owner's call.

## 8. Tests and guards

- `core/tests/stored_events.rs`: `testdata/stored_events.json` stays, now
  "as stored before 26.52.3" (the legacy input). New:
  `testdata/stored_events.pb`, the same events as this release stores them
  (an `EventBatch`). Every JSON event, moved by `legacy`, encodes to
  exactly the golden's bytes; the golden decodes and folds to the same
  account as the JSON; every kind is in it.
- **Every field covered**: a test walks the descriptors from `Fact` and
  the golden every-fact history (moved and encoded) and fails on any field
  of any reachable message never set to a non-default value. Missing ones
  are covered by appending events to the stored history (never by
  re-recording it).
- **Round trip, every kind**: for `stored_events.json` and the testkit
  goldens, JSON → `legacy` → encode → decode → fold equals the fold of
  the moved events; `golden_views.json` and `golden_every_fact_views.json`
  do not change.
- `make fuzz-api-ci` replays every event through encode/decode first.
- The phone's store: a format 7 file (placed, pending, heart rate, base)
  opens as format 8 with the same account and pending; an unknown kind
  placed is kept as its bytes, folds as nothing, and reads as its kind
  once known; old exports import.
- The server: the rewrite test moves JSON files to protobuf with equal
  snapshots and aborts on a planted mismatch; a pushed unknown kind is
  refused; old files are moved aside.
- **`buf breaking`** in CI against `main` (rules `WIRE`: renames are free,
  numbers and types are not), for every proto.
- `cargo test --workspace --all-targets`, `make test-app`,
  `make lint-check`.

## 9. Measurements

Baseline, the committed goldens as JSON:

| history | events | JSON | JSON zstd (level 19) |
|---|---|---|---|
| `golden_events.json.zst` (months of training) | 1,408 | 592,283 B | 220,194 B |
| `golden_every_fact_events.json.zst` | 162 | 149,149 B | 20,179 B |

Measured on the branch (this machine, release builds):

| history | protobuf batch | zstd 19 | zstd 3 (JSON's zstd 3) |
|---|---|---|---|
| `golden_events` | 407,776 B (−31%) | 210,780 B (−4%) | 233,566 B (228,374 B) |
| `golden_every_fact_events` | 126,832 B (−15%) | 20,472 B (+1.5%) | 22,962 B (21,907 B) |

Raw, protobuf is a third smaller; compressed, the two are within a few
percent, as most of the bytes are program documents, JSON either way. In the
server's Parquet (zstd 3), 300 accounts of the golden history take
14.8 MB as protobuf against 14.2 MB as JSON (+4%).

- Reading: every golden event encoded and decoded, 1.1 ms for 1,408;
  moving them from JSON (`legacy::read`), 2.6 ms.
- The phone's move of a file of format 7 holding the golden history (200
  placed, 1,208 waiting, 36 workouts' heart rate): the open that moves it
  18 ms, against 4.6 ms for the open after and 10 ms for main's first open
  of the same JSON file: about 8–13 ms for the move. A phone is a few times
  slower: about 30–60 ms, once. The open of a moved file is 4.6 ms against
  main's 5.5 ms for the same events as JSON (−16%).
- The server's rewrite: 422,400 events (300 accounts × the golden history)
  in 3.9 s; peak memory 708 MB in a test process that held 365 MB before it
  began. `schlift ledger verify-rewrite` gives the real figures on a copy
  of production, and every deploy's preflight runs the rewrite on a copy
  before it is released.

## As built

Where the branch differs from the plan above:

- The migration step is **30** (`proto-events`), not 29: #364 takes 29.
  This lands after #364, rebased onto it.
- A phone keeps the bytes the server sent for a placed event
  (`Store::receive_as_sent`), so a kind it doesn't know is whole when the
  next app folds it.
- testkit's goldens compare the views as `pb::ToJson` writes them
  (defaults left out). The views files were written again once; a script
  checked the new are the old with defaults left out and f32s as f32, and
  nothing else (no value moved). The histories stay JSON, read through
  `legacy`; recorded again they are written as `*.pb.zst` beside them.
- `stored_events.pb` is the JSON corpus moved, then `since()`: the kinds
  added after 26.52.3, built in Rust (the JSON is frozen).
- `release.sh` asks a build `schlift ledger rewrites-known` only when the
  binary holds that command (an older one would start a server), keeps the
  answer beside the release, and treats a release without it as knowing
  the moves done before the check (`2.0`, `muscle-names`, `lift-answers`).
  A rollback it refuses leaves the new release in place, stopped.
- `MIN_APP_VERSION_FLOOR` applies only where `MIN_APP_VERSION` is set: a
  local backend's debug apps say 0.0.0.
- `buf breaking` uses WIRE against the merge base with main
  (`scripts/proto_breaking.sh`, in the lint job); this branch passes it.
- `pb::*` globs are gone from the core's code (`api.rs`, `simulate.rs`);
  the tests, the load test and the server's `workout::v1` re-export keep
  theirs.

## 10. What gets deleted

- the hand-written fact structs replaced by messages, `Fact::KINDS`, the
  JSON `Serialize`/`Deserialize` of `Event`, and serde on every prost type;
- `rewrite::readable_before` and `sets_before`;
- JSON in sync, the server's storage and the phone's store;
- the hand-packed heart rate (base64 zstd varints);
- the `set-weight` ledger rewrite (replaced by `proto-events`).

Later (once the rewrite is done in production and no export from before
is worth importing): `core/src/legacy/` and `files::read_stored`.

## 11. Alternatives considered

- **A hand-read envelope keeping unknown kinds' bytes** (the first cut).
  Rejected by the panel: a second decoder beside prost, and the bytes only
  matter on the phone, which can keep what it received.
- **Raw bytes beside every decoded event on the server.** Rejected: every
  held event twice in memory, two copies of one truth.
- **prost types for every fact, programme fields as `String` in the
  domain.** Rejected: the fold would parse JSON on every replay.
- **The programme as proto messages.** Rejected by the owner.
- **Dual format during the rollout, or a server bridge.** Rejected by the
  owner (§7).

## 12. What the review panel changed

Four reviewers (storage, protocol, Rust, release) agreed on:

- `Event { seq, id, at_ms, Fact fact }` with `Fact` its own message; kinds
  numbered by frequency; `ChangeAnswered` holds `repeated Fact`.
- No hand-written envelope decoder; the phone keeps received bytes; the
  server refuses unknown kinds; an unset oneof is a data-less `Unknown`;
  `RawBatch` splits batches.
- The `facts!` table; full struct literals; no `pb::*` glob imports; kind
  names frozen by a test.
- A frozen `legacy` module; no serde on generated messages; JSON for the
  live feed from the descriptors; `schlift ledger events`.
- Retired kinds as an empty `Retired`.
- Heart rate as packed, delta-encoded repeated fields.
- A generated `Finite` instead of the JSON round trip.
- Release-day safety in code: the `MIN_APP_VERSION` floor, no rollback past
  a done rewrite, old files moved aside, a streaming rewrite that aborts on
  any mismatch, `verify-rewrite`.
- The phone's format move in place, never dropping pending; measured.
- `buf breaking`, decode limits and a decode fuzz target, the every-field
  test, the census.
