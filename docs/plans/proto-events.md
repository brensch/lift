# Account events as protobuf

Status: design, for review before it is built. Branch `proto-events`
(from `set-weight`, #360, which it supersedes). A WIP commit on the branch
holds a first cut of the core side (`proto/workout/v1/events.proto`,
`core/src/events/wire.rs`, `core/src/sync.rs`); it does not build yet and
changes with whatever this review decides.

## Why

Every account is a log of events (`core/src/events.rs`), today a serde
`Fact` enum of 36 Rust structs, some holding prost types that
`core/build.rs` gives serde derives. They are stored as JSON (the
server's Parquet event files, the phone's SQLite `placed` and `pending`)
and synced as zstd JSON inside `bytes` fields. So the shape of the most
important data in the system is defined by Rust structs and serde
attributes, not a schema; a renamed Rust field is a stored-shape change;
and every event carries its field names.

After this change there is one schema, `proto/workout/v1/events.proto`:
an `Event` with a `oneof fact`, every fact a message. Renaming a field
becomes free. Only the programme document (and parts of it) stays JSON,
because the assistants edit it as JSON.

## Decisions already made by the owner

- One proto schema; every fact a message; the programme stays a JSON
  document inside a string field.
- No dual format. 26.52.2 speaks protobuf only; the server speaks protobuf
  only (it reads JSON solely inside its one-off rewrite of the stored
  files). Apps before 26.52.2 get the standard update ask through
  `MIN_APP_VERSION=26.52.2`.
- The `SetByHand` → `SetWeight` rename (#360) is folded in.

## 1. The schema

`proto/workout/v1/events.proto`, package `workout.v1` (beside the other
files, so Dart and TypeScript generate as they do now; no message name
collides with an existing one).

```proto
message Event {
  int64 seq = 1;     // the server's place for it; 0 until placed
  string id = 2;     // the device's; ids it creates derive from it
  int64 at_ms = 3;   // the device's clock
  oneof fact {
    WorkoutStarted workout_started = 4;
    SetStarted set_started = 5;
    SetCompleted set_completed = 6;
    ...                                   // every current kind, 4..39
    ChangeAnswered change_answered = 39;
    ProgramSuggested program_suggested = 40;   // retired
    SuggestionAnswered suggestion_answered = 41; // retired
  }
}

message EventBatch { repeated Event events = 1; }   // what sync carries
```

- **Numbering.** 1–3 are the envelope. The facts take 4 onward in the
  order of today's `Fact` enum, which puts the workout kinds (the bulk of
  every account: `SetCompleted`, `SetStarted`, `SetsPlanned`…) in 4–15,
  whose tags are one byte. A number is never reused; a removed kind is
  `reserved` (number and name).
- **The envelope is closed.** Nothing is ever added to `Event` beside the
  three fields and the oneof: whatever an event says goes in its fact.
  (The reader in §3 relies on this to tell a new kind from a new envelope
  field; see open question 4.)
- **Field types.** Every field keeps today's name and type, so the
  messages read the JSON stored before (§5): times `int64 *_ms`, weights
  `float`, enums as their enum type (`WeightUnit unit`, `RepsLeft
  reps_left`, `LiftAnswer answer`, which prost makes `i32` as today).
  Today's `Option<_>` fields are proto3 `optional` (`WorkoutEnded.rating`,
  `SetPlanned.*`, `OverrideSet.sets`, `ReorderWorkouts.rotation_count`,
  `StartPhase.utc_offset_seconds`). `SortLift.weights` is a
  `map<string, float>` that prost generates as a `BTreeMap`
  (`btree_map` in `core/build.rs`), so it encodes in key order.
- **The programme as JSON.** Where a fact holds a programme or a part of
  one, the field is a `string *_json` holding that document as serde
  writes it today:

  | fact | field | Rust type in it |
  |---|---|---|
  | `ProgramSet` | `program_json` | `program::Program` |
  | `WorkoutStarted` | `rules_json` (empty: built-in) | `program::Rules` |
  | `ExercisesAdded` | `repeated definitions_json` | `program::ExerciseDef` |
  | `Onboarded` | `repeated workouts_json` | `program::WorkoutDef` |
  | `ProgramEdited.SaveWorkout` / `AddWorkouts` | `workout_json` / `workouts_json` | `program::WorkoutDef` |
  | `ChangeOp.SetProgram` | `program_json`, `repeated edits_json` | `Program`, an edit |

  `ProgramEdited` and `ChangeOp`, today serde-tagged Rust enums, become
  oneofs of small messages (`SaveWorkout`, `DeleteWorkout`,
  `ReorderWorkouts`, `AddWorkouts`; `SetProgram`, `set_weight`
  (`OverrideSet`), `BodyWeight`, `StartPhase`, `Discard`, `SortLift`,
  `WorkoutChanges`).
- **`ChangeAnswered.facts`** is `repeated Event`, each holding only its
  fact (no seq, id or time), so a carried fact is the same message as the
  event it would be.
- **Retired kinds.** `ProgramSuggested` and `SuggestionAnswered` are still
  in accounts (as `Fact::Unknown` today) and fold as nothing. They get
  messages holding the stored JSON body as it was:
  `message ProgramSuggested { string json = 1; }` (the same for
  `SuggestionAnswered`). The rewrite keeps them, unchanged in content, so
  no account loses an event or a seq to this change. The core still
  folds them as nothing (§3).
- **Heart rate.** `HeartRateRecorded.packed` stays the base64 `string` it
  is (open question 2).

## 2. The Rust types

Today: `Fact` (`core/src/events.rs`) is a serde enum; each variant a
hand-written struct with `#[serde(default, skip_serializing_if =
"crate::is_default")]` on every field. The fold (`Account::apply` /
`replay` in `core/src/account.rs`, the `api` modules) matches on `Fact`.

After:

- **`Fact` and `Event` stay the domain types**: the fold and the API keep
  matching on `Fact::SetCompleted(f)` and reading `f.workout_id`. The
  fold logic does not move and does not change.
- **29 facts become the generated prost messages**, re-exported where the
  structs were:

  ```rust
  // core/src/events.rs
  pub use crate::pb::{
      BodyMeasureAdded, BodyMeasureEdited, BodyMeasureRemoved, BodyMeasured,
      BodyMeasuredValue, BodyWeightMeasured, EffortAnswered, ExerciseAdjusted,
      ExerciseRemoved, ExercisesGrouped, ExercisesReordered, ExercisesUngrouped,
      HeartRateRecorded, HistoryImported, LiftAnswered, OverrideSet, PhaseResume,
      PhaseStarted, RungAnswered, SessionSet, SetCompleted, SetEdited, SetPlanned,
      SetStarted, SetUndone, SetsPlanned, SettingUpdated, WarmupsSkipped,
      WorkoutDiscarded, WorkoutEndMoved, WorkoutEnded, WorkoutNoted,
  };
  ```

  Their Rust shape is what the hand structs were (same names and types;
  `Option` where proto3 `optional`). `core/build.rs` already derives
  serde on every message with defaults skipped, so they read the JSON
  stored before exactly as the structs did. The hand-written structs
  are deleted. Methods stay as inherent impls in the core
  (`impl HeartRateRecorded { fn new, readings, samples }` in
  `events/heart_rate.rs`). One shape changes: `SettingUpdated.setting`
  becomes `Option<UserSetting>` (prost's message field); its two uses
  take `unwrap_or_default()`, which is what a missing one read as.
- **7 facts stay hand-written domain types**, because they hold parsed
  programme types (`ProgramRef`, `Rules`, `ExerciseDef`, `WorkoutDef`,
  edits as `serde_json::Value`) that the fold reads:
  `WorkoutStarted`, `ExercisesAdded`, `Onboarded`, `ProgramSet`,
  `ProgramEdited` (with `WorkoutsEdit`), `ChangeProposed` (with
  `ChangeOp`) and `ChangeAnswered`. Each has a pair of plain functions in
  `core/src/events/wire.rs` to and from its message, e.g.

  ```rust
  fn workout_started(f: &WorkoutStarted) -> pb::WorkoutStarted { ...
      rules_json: f.rules.as_ref().map(json).unwrap_or_default() }
  fn workout_started_of(m: pb::WorkoutStarted) -> Result<WorkoutStarted, String> { ...
      rules: match m.rules_json.as_str() { "" => None, r => Some(Box::new(from_json(r)?)) } }
  ```

  The messages and these types share names (`pb::WorkoutStarted`,
  `events::WorkoutStarted`); modules that glob both import the domain
  ones by name (`core/src/api.rs`), which takes precedence over the glob.
- **`Fact::name()`** returns `&'static str`, the message's name (used for
  the Parquet `kind` column and the MCP live feed).
- **`Event::reads_back`** (refuses an event that wouldn't survive being
  stored: a NaN, an infinity, a number past f32) becomes: it decodes back
  equal to itself (`wire::decode(&wire::encode(e)) == e`, which a NaN
  fails, as does a programme that doesn't serialise) and its fact's
  numbers are finite (today's JSON check on the fact alone). A fact of an
  unknown kind is taken as it came.

### `core/src/events/wire.rs`

The one place an event becomes bytes and back:

```rust
pub fn encode(event: &Event) -> Vec<u8>;
pub fn encode_into(event: &Event, out: &mut Vec<u8>);
pub fn decode(bytes: &[u8]) -> Result<Event, String>;

/// A message's fields in order, as they came (for the batch, `ChangeAnswered`,
/// and unknown facts).
pub fn fields(bytes: &[u8]) -> impl Iterator<Item = Result<(u32, Field<'_>), String>>;
pub enum Field<'a> { Varint(u64), Bytes(&'a [u8]), Fixed }
pub fn put_bytes(number: u32, body: &[u8], out: &mut Vec<u8>);
```

`encode` writes the envelope with prost (`pb::Event { fact: None, .. }`),
then the fact as one length-delimited field: `fact_body(fact) -> (number,
bytes)`, a match with one arm per kind. `decode` walks the top-level
fields itself (prost's `decode_key` / `decode_varint`): 1–3 are the
envelope; a length-delimited field whose number is a known kind is decoded
by prost as that message (`fact_of(number, body)`, the matching arm); every
other field is kept, as its bytes, for `Fact::Unknown` (§3). An event
holding no fact, a known kind whose body isn't its message, or bytes cut
short doesn't read.

The envelope's fields are read by hand rather than by prost's `pb::Event`
because prost drops a oneof member it doesn't know, and with it the event.

## 3. Unknown kinds, and raw bytes

The rule today: an older app keeps a fact of a kind it doesn't know, as
it came, and folds it as nothing; it carries on syncing, and folds it
once updated. JSON did this with `Fact::Unknown { name, body }`.

**Design: `Fact::Unknown` holds the fact's fields as bytes, and every
write of the event writes those bytes back unchanged.**

```rust
/// A fact of a kind this version doesn't know, as it came: every field of
/// its event past the seq, id and time, their bytes unchanged.
pub struct UnknownFact { pub fields: Vec<u8> }

impl UnknownFact {
    pub fn number(&self) -> Option<u32>;                       // its oneof number
    pub fn retired(&self) -> Option<(&'static str, Value)>;    // ProgramSuggested…, as stored
}
```

- Decoding: any field outside 1–3 that isn't a known kind goes into
  `fields`, verbatim (key bytes included). With no known kind present,
  the fact is `Unknown { fields }`.
- Encoding: the envelope, then `fields` as they are. An unknown event's
  bytes out are byte-for-byte its bytes in (only `seq` differs, when the
  server places it — the one thing the server is meant to change).
- Folding: `Fact::Unknown` folds as nothing (`Account::replay` already
  does this; `session::shared_with_partners` already says no).
- Nested: `ChangeAnswered.facts` is decoded by `wire` (not prost), each
  entry through `decode`, so an accepted change carrying a kind this
  version doesn't know keeps it as `Fact::Unknown` too. (Today's JSON
  refuses such an answer outright.)
- Retired kinds are numbers 40 and 41, not in the known range, so they
  decode as `Unknown` and fold as nothing, by the same path; `name()`
  and `retired()` read their number.

Where that matters:

- **Phone store**: `placed` holds what the server sent, `pending` what
  this phone recorded. An unknown kind only ever reaches `placed`, via
  `decode` → `encode`, unchanged. Partner events are only folded in
  memory.
- **Server ledger**: a pushed event is decoded (`sync::unpack_push`),
  checked, held (`Log.unacked`), given its seq and written as
  `wire::encode(event)` into the Parquet `event` column, then sent to the
  phones (`sync::pack`). An unknown kind goes through each step unchanged.

**What is not kept**: a field this version doesn't know *inside a fact of a
known kind* (a newer app added `SetCompleted.something`). prost drops it on
decode, so an older reader that writes the event again (the server, when
the app ships first) loses it. That is exactly today's behaviour with JSON
(local-first.md: "a hint set from a new app on a server before 26.51.8 is
lost"), and the existing rule covers it: a new field that matters is only
written once the server that knows it is deployed. See open question 1 and
alternative B for keeping it too.

Tests (in `wire.rs`, the store and the ledger): an event with an unknown
oneof number and an unknown envelope varint decodes as `Unknown`, folds
as nothing, encodes to the same bytes; the same nested in a
`ChangeAnswered`; a pushed unknown kind is stored, read back, placed and
sent to a partner byte-identical (apart from seq).

## 4. The sync wire format

`core/src/sync.rs`. The `bytes` fields stay where they are
(`SyncRequest.events`, `Events.packed`, `PartnerEvents.packed`); what is
in them changes from zstd JSON to zstd `EventBatch`:

```rust
pub fn pack(events: &[Event]) -> Vec<u8> {
    let (mut batch, mut one) = (Vec::new(), Vec::new());
    for event in events {
        one.clear();
        wire::encode_into(event, &mut one);
        wire::put_bytes(1, &one, &mut batch);   // EventBatch.events
    }
    zstd::bulk::compress(&batch, LEVEL).unwrap_or_default()
}

fn unpack_at_most(packed: &[u8], max_bytes: u64, max_events: usize) -> Result<Vec<Event>, CoreError> {
    // decompress at most max_bytes + 1 (as today), then:
    for field in wire::fields(&batch) {
        let (1, Field::Bytes(event)) = field? else { return Err(bad("not a batch of events")) };
        if events.len() == max_events { return Err(...) }
        events.push(wire::decode(event)?);
    }
}
```

- The limits (`MAX_BATCH_BYTES`, `MAX_PUSH_BYTES`, `MAX_EVENTS_PER_PUSH`)
  and their tests stay as they are.
- The batch is still compressed whole: the ids, exercise keys and
  programme JSON repeat across events.
- `rewrite::readable_before` (sends `role: amrap` the way 26.51.7 reads
  it) and the move of arriving events through `rewrite::read` go: every
  sender is 26.52.2 or later.
- A JSON batch from an older app is refused as "not a batch of events".
  It shouldn't reach `unpack_push`: the version check turns an app before
  `MIN_APP_VERSION` away first. The proto comments on the three `bytes`
  fields and in `account.proto`'s header are updated to say `EventBatch`.

## 5. The server: one rewrite, and snapshots

The existing machinery (`Ledger::rewrite`, `src/db/ledger/startup.rs`)
does the move: at startup, before serving, a rewrite named in
`ledger_rewrites` and not done reads every account's events from the files
the index names, moves each to today's shape, writes them as new files
under `events/rewrite/<name>/`, and in one transaction points the index at
them, folds each snapshot from them and marks the rewrite done; the old
files, no longer indexed, are deleted by `reconcile`.

Changes:

- **Migration 29** (on `set-weight`, not shipped, so it is changed rather
  than followed by another) inserts the rewrite `proto-events` instead of
  `set-weight`. One pass does both: `rewrite::read` moves `SetByHand` to
  `SetWeight` (and every older shape) as it reads the JSON, and the
  result is written as protobuf.
- **Parquet**: the `event` column becomes `Binary`, the event as
  `wire::encode` wrote it. `Row.event: Vec<u8>`. The other columns
  (`user_id`, `seq`, `id`, `at_ms`, `kind`, `workout_id`,
  `heart_rate`) stay, so DuckDB still filters and counts without
  decoding. `files::read_stored` (the rewrite's reader) is the one reader
  that takes the old `Utf8` column, by name.
- **Readers**: `read.rs` and `startup.rs` decode `wire::decode(&row.event)`
  where they did `serde_json::from_str`. `startup.rs`'s
  `e.event.contains(workout)` (a text search for a workout's events in
  unnamed files) becomes `e.workout_id == workout` on the column.
  `approx_bytes` counts the encoded length instead of the JSON.
- **Renumbering**: the rewrite renumbers from 1, dropping only an event
  that no longer reads (as every rewrite has). Retired kinds are kept
  (§1), so in practice nothing is dropped and seqs don't move.
- **Snapshots** (`account_snapshots`): every snapshot is folded again from
  the rewritten files in the rewrite's transaction, stamped with the new
  `FOLD` (the stamp changes anyway: `events.proto` joins `FOLD_INPUTS` in
  `core/build.rs`, and the core's sources change). None is deleted. The
  snapshot format itself (`AccountSnapshot`, zstd) doesn't hold events
  and doesn't change. `testkit/tests/snapshot.rs` (snapshot equals the
  whole fold) runs on the rewritten files.
- **Phones on the next open**: their `last_id`/`after_seq` match (seqs
  didn't move), but their store format changed (§6), so they open from
  nothing and are sent the account whole.

## 6. The phone: `app/native` store

- `placed.event` and `pending.event` become `BLOB` (the event as
  `wire::encode` writes it); `FORMAT` 7 → 8. `read`, `add_pending`,
  `receive` and `pending_after` use `wire` instead of serde_json.
- A file from before 8 is moved by the existing `format::from_before`:
  it keeps whose it is, its heart rate and its **pending** events (read as
  JSON, moved by `rewrite::event`, written as protobuf); the base and
  placed go and the server sends the account whole on the next stream.
  So an app that recorded offline before updating loses nothing: those
  events are pushed as protobuf by 26.52.2.
- **Exports** are the account file. An export from 26.52.2 is format 8
  (protobuf). An export from before (formats 5–7, JSON) still imports:
  `export::events_in` already reads an older format's rows as JSON
  through `rewrite::event`. That path stays for good, since exports are
  the person's files; it is the reason `Event`'s JSON `Deserialize` and
  `core::rewrite` stay after the server's rewrite is done.
- The export's readable tables (`core/src/projection.rs`) don't change.

## 7. Rollout

No dual format, so the order is fixed by `MIN_APP_VERSION`:

1. This PR is opened as a **draft** and held. It contains everything: the
   core, the app's store, the server, migration 29's `proto-events`
   rewrite, and `MIN_APP_VERSION=26.52.2` in
   `deploy/servers/production/schlift.env`.
2. **26.52.2 is tagged on the held branch's head**, as #331 was: `make
   cut-release VERSION=26.52.2` there, tag, let CI build and upload. Both
   stores review it; each is approved and **held for manual release**.
   (An app from this branch can't talk to the production server until the
   PR merges; that's fine because nobody has it yet. It can be tried on
   a phone against a local backend from the branch, `make dev`.)
3. Once both are approved: rebase, re-run CI, `make land` the PR. The
   deploy runs migration 29 → the rewrite at startup (every account's
   files to protobuf, every snapshot folded again) → the server serves
   protobuf only, and turns apps before 26.52.2 to the update page.
4. **Release both stores at once**, straight after the deploy is healthy.

The window between 3 and 4 is the cost of no dual format: an app before
26.52.2 is asked to update while the update may not show in the store yet
(store propagation is minutes to an hour). The app works offline
meanwhile; what it records waits in `pending` (as JSON) and is moved and
pushed after the update (§6). Nothing is lost; multiplayer and the
website wait.

The rewrite's time: it reads and writes every account once and folds
every snapshot, as the 2.0 and 26.51.x rewrites did. Measured on the
load-test data before landing (§9); the server is not serving while it
runs.

## 8. Tests and guards

Kept and adapted, none weakened:

- **`core/tests/stored_events.rs`**: `testdata/stored_events.json` stays
  as it is, now the input "as stored before 26.52.2". New:
  `testdata/stored_events.pb`, the same events as this release stores them
  (an `EventBatch`, committed). Tests: every JSON event, moved by
  `rewrite`, encodes to exactly the golden's bytes (a renumbered field or
  a changed type fails); the golden decodes and folds to the same account
  as the JSON; every oneof number 4–41 is in the golden (the old
  every-fact check, by number instead of serde's error text); retired
  kinds fold as nothing and are kept.
- **Round trip, every kind** (new): for `stored_events.json`,
  `golden_every_fact_events.json.zst` and `golden_events.json.zst`: JSON →
  `rewrite` → `wire::encode` → `wire::decode` → fold equals the fold of
  the JSON read directly, account for account (`Account: PartialEq`).
- **`core/tests/rewrite.rs`**: unchanged inputs; also asserts what it
  moves encodes and decodes equal.
- **testkit goldens**: the JSON histories stay as recorded and are read
  through `rewrite`; `golden_views.json` and
  `golden_every_fact_views.json` must not change. They are not
  re-recorded; a diff in them is a bug here.
- **`make fuzz-api-ci`**: its replay check (replaying the recorded events
  rebuilds the account the calls left) replays the events through
  `wire::encode`/`decode` first, so every event the fuzzer makes is
  proved to survive storage.
- **`app/native` store tests**: a format 7 file with JSON pending opens
  as format 8 with the same pending events; a placed unknown kind is
  stored and read back unchanged; a format 7 export imports; a format 8
  export round-trips.
- **Server**: `src/db/ledger/tests/refold.rs`'s rewrite test runs JSON
  files → protobuf files, snapshot equals the fold; a pushed unknown kind
  is stored and forwarded byte-identical; a JSON push is refused.
- **e2e** (`scripts/run_e2e.sh`): unchanged scenarios, run on the branch.
- `cargo test --workspace --all-targets`, `make test-app`,
  `make lint-check`, `python3 scripts/changes.py check`.

## 9. Measurements

So far, the JSON baseline from the committed goldens:

| history | events | JSON | JSON zstd (level 19) |
|---|---|---|---|
| `golden_events.json.zst` (months of training) | 1,408 | 592,283 B | 220,194 B |
| `golden_every_fact_events.json.zst` | 162 | 149,149 B | 20,179 B |

To measure before landing, JSON vs protobuf, on the same accounts:

- bytes: per event raw, a batch zstd at level 3 (sync), and the Parquet
  file the ledger writes for the account (zstd column compression);
- full refold time: decode every event + `Account::fold`, as the server's
  refold and the phone's `receive` of a whole history do; with
  `bench` (`make bench-core`) on the fuzz-dumped accounts and on the
  load-test data's largest account;
- the rewrite's wall time over the load-test ledger.

Expected: raw size well down (no field names; numbers as varints or 4-byte
floats), compressed size down less (zstd already removes most of the
repeated names), decode faster (no JSON parsing outside the programme
documents). `ProgramSet` and `WorkoutStarted.rules` stay JSON, so
accounts heavy in programme sets gain least.

## 10. What gets deleted

In this PR:

- the hand-written fact structs replaced by messages, and `Fact::KINDS`;
- `rewrite::readable_before` and `sets_before` (sending to 26.51.7);
- JSON in sync (`pack`/`unpack`), the server's storage and the phone's
  store;
- the `set-weight` ledger rewrite (replaced by `proto-events`).

In the release after (once `proto-events` is done in production and no
phone is before 26.52.2):

- `files::read_stored` and the `Utf8` `event` column's reader;
- `Ledger::rewrite`'s JSON input (kept for the next rewrite only if one
  reads JSON; future rewrites read protobuf);
- `impl Serialize for Event` (JSON), once no test writes JSON fixtures:
  then `reads_back`'s finite check needs another way (open question 5).

Kept for good: `impl Deserialize for Event` and `core::rewrite`'s JSON
moves, for importing exports from before 26.52.2 (§6).

## 11. Alternatives considered

- **A. Raw bytes beside every decoded event** (`struct Stored { event:
  Event, raw: Vec<u8> }` through the store, the ledger's held events and
  the Parquet rows). Keeps even unknown *fields* of known kinds. Rejected
  for now: every event held twice in the server's memory (`Log.unacked`
  is budgeted by `LEDGER_MEMORY_MB`), two copies of one truth that code
  could let disagree, and the server must still change `seq` inside the
  raw bytes (a splice of field 1). `Fact::Unknown` holding its fields
  covers unknown kinds, which is the rule; unknown fields are today's
  behaviour. Open question 1.
- **B. Splicing seq into the bytes as pushed** (server keeps the phone's
  bytes, rewrites only field 1). The cheap form of A on the server only.
  Same trade-off; listed as the way to do A if the panel wants it.
- **C. prost types for every fact, programme fields as `String` in the
  domain**, parsed where folded. Rejected: the fold would parse JSON on
  every replay (or keep parsed copies: a hidden cache); the seven
  hand-written types are small and their conversion is in one file.
- **D. The programme as proto messages too.** Rejected by the owner: the
  assistants read and edit the programme as one JSON document, and its
  schema evolves with serde validation (`program/validate.rs`).
- **E. A separate proto package (`workout.events.v1`).** Avoids the
  shared names (`pb::WorkoutStarted` / `events::WorkoutStarted`).
  Rejected: buf's `PACKAGE_VERSION_SUFFIX` and directory rules move it to
  `proto/workout/events/v1/`, and prost then needs nested modules for
  cross-package references; an explicit import in `api.rs` solves the
  names in one line.
- **F. An opaque envelope** (`Event { seq, id, at_ms, string kind, bytes
  fact }`). Makes unknown kinds trivial (keep `fact` as bytes) but the
  schema no longer says which message goes with which kind. Rejected: the
  owner asked for the oneof, and the hand-read envelope gets the same
  property.
- **G. rust-protobuf (keeps unknown fields).** Rejected: a second code
  generator beside prost and tonic for one property we only need for
  unknown kinds.
- **H. Dual format during the rollout.** Rejected by the owner (§7).

## 12. Open questions for the panel

1. **Unknown fields inside known kinds** (§3): accept today's behaviour
   (an older reader that rewrites the event drops them), or do B on the
   server (keep the pushed bytes, splice the seq)? The phone never
   rewrites a placed event, so only the server matters.
2. **Heart rate `packed`**: keep the base64 `string`, or `bytes` (a
   quarter smaller raw; after zstd about the same; the phone's
   `workout_heart_rate.packed` and `GetHeartRates` would follow)? Renames
   are free now, but a type change is a rewrite; doing it in this one
   rewrite costs nothing extra in rollout.
3. **Programme JSON as `string` or `bytes`**: `string` (UTF-8 checked,
   readable in Dart/TS/DuckDB) is proposed.
4. **Closed envelope**: is "nothing is added to `Event` beside the oneof"
   an acceptable rule? It is what lets an older reader keep any unknown
   field of an unknown kind, including an unknown envelope field, as the
   fact.
5. **`reads_back`'s finite-number check** uses the fact's JSON
   (non-finite numbers don't survive it). Keep it, or write a small
   visitor over the facts' floats (needs updating for each new float
   field)?
6. **Retired kinds**: keep them as JSON-holding messages (proposed;
   nothing is lost and seqs don't move), or drop them in the rewrite and
   reserve 40–41?
7. **Analytics**: with the `event` column binary, ad hoc DuckDB queries
   lose `json_extract` on events (none exist in the repo today). Add a
   `cli` command that prints an account's events as JSON for debugging?
