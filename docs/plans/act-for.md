# One set of tools, for you or anyone who lets you

**Status: final (2026-12-15), after a second panel** (tool design,
security, this codebase, the app's experience: all "ready with changes";
"Final review" at the end overrides what it contradicts). Replaces the
MCP's `person` / `suggest_change` split. Follows [mcp-edits](mcp-edits.md).
Built and shipped as one piece.

## Why

On 2026-12-15 the owner's Claude was asked to move two friends onto the
owner's programme with glute work in place of his suit work. It read his
programme, adapted it, simulated it against each friend's history, and
then couldn't hand the draft over: `suggest_change` takes edits only, so it
re-typed the whole programme as 25 and 28 edits. Underneath: two sets of
rules for one job (9 reading tools take `person`; writing tools refuse it
and point at `suggest_change`, a third shape), 23 tools of which several
are one tool cut in pieces, and no way to start one account's programme
from another's.

## The rules

1. **Every tool takes `user`.** Left out, or `"me"`, it's the assistant's
   own person. Otherwise the id or username of someone who has let that
   person in. The tool then does what it would do for them, with the same
   arguments and the same answers, except that a write waits for them
   (rule 3).
2. **Access is one switch** on a friend: off, or on. On means "they (and
   their assistant) can see my training and send me changes; nothing
   changes until I say yes", which is what today's "Can suggest workouts"
   already says, so existing grants keep their meaning and nobody
   re-grants. Table `program_editors` unchanged.
3. **Everything another person does waits for approval.** Writes for the
   assistant's own person apply at once, as now. Writes for anyone else
   are recorded on the friend's account as a **pending change** and
   answered "waiting for Shimmy to approve". Reads, simulations and drafts
   are direct: they change nothing.
4. One check, `can_act_for(me, user)`, on every call (an indexed row).
   Revoking or unfriending takes effect on the next call.

## Pending changes (core)

- New facts `ChangeProposed` and `ChangeAnswered`, decided in
  `core/src/api.rs`, folded in `core/src/account.rs`, snapshot field
  added in `core/src/snapshot.rs`.
- `ChangeProposed` holds: `ops`, the core calls to make, in order, as
  their request messages (`SetProgram` with a whole document,
  `ApplyLibraryPlan`, `SetOverride`, `RecordBodyWeight`, `StartPhase`,
  `DiscardWorkout`, `SortExercise`, `AppendWorkoutMutations`); `note`;
  `title`; `from` (`person:<id>`); `from_name`; `via` (the assistant's
  name). Those request messages become stored shapes: changing one later
  is a rewrite.
- Proposing checks the ops apply to the account as it is (as
  `suggest_program` does today) and caps what waits per sender (today's
  `MAX_WAITING_SUGGESTIONS`).
- Accepting runs the ops through the same `Call` methods against the
  account as it is then, all or none. One that no longer applies (the set
  it changed is done, the workout ended) records nothing and says why.
  What acceptance records carries `by` (the sender's id) and `by_name`
  inside the fact body, on `ProgramSet` and `WorkoutDiscarded`, which the
  app shows. Other facts don't need it: the accepted `ChangeProposed`
  before them says who.
- A change to a workout under way lapses when that workout ends.
- `ProgramSuggested` / `SuggestionAnswered` stay readable and answerable
  for what is already waiting (two in prod), and are no longer written.
- New fact kinds and new fields go in `testdata/stored_events.json`.

## Copying a programme (core)

`program::adopt(source, target account)` makes a programme for the target
from another: it keeps the target's own definition of every lift key its
history uses (as `reset_program` does), keeps the target's workout ids
where a workout matches by name, and leaves hand-set weights, which are
account state, alone. Phases restart through `phase::restart_after`.
Unit-tested in core.

## The app

- The friend switch: new copy for the same switch (the owner's copy;
  placeholders).
- **Waiting changes**: Home's row and the programme screen list what
  waits, grouped by who sent it. Each shows what it would do (the
  programme diff the suggestion popup draws today; one line for each other
  op), with "Use this" or "No thanks"; several from one sender close
  together get one "Use these".
- **Mid-workout**: a change to the workout under way shows as a prompt
  over the workout ("Brend's Claude: squat to 225 lb from here?"), one
  tap.
- Push: one when a change arrives, not one per op.
- Programme history shows "Brend (via Claude)".
- The release that has all this raises `MIN_APP_VERSION`, and the server
  writes `ChangeProposed` only once that release is required: per
  AGENTS.md, nothing writes a new kind until the app that knows it is
  required. The release is cut and promoted as usual; the gate is raised
  once both stores have it.

## The tools (MCP)

**23 → 16.** Read-only and writing tools are never merged, since clients
decide whether to ask the person by a tool's hints.

| Tool | From |
|---|---|
| `read_guide` | same |
| `get_profile` | + `list_people`: `people` it may act for |
| `get_program` {`id`?, `part`?} | + `get_earlier_program`, `get_program_part` |
| `get_history` | same |
| `get_progress` | same |
| `list_exercises` | same |
| `list_library` | same |
| `list_unsorted_lifts` | same |
| `simulate_program` | + `validate_program` (`sessions: 0` only checks) |
| `set_program` | + `use_plan`, `suggest_change` |
| `edit_workout` {`workout_id`?} | + fixing a finished workout's sets |
| `discard_workout` | same |
| `start_phase` | same |
| `set_by_hand` | same |
| `record_body_weight` | same |
| `sort_lift` | same |
| `send_feedback` | same |

- **Sources.** `simulate_program` and `set_program` start from exactly one
  of `draft`, `program`, `plan` (merged in, as `use_plan` does) or
  `from_user` (that account's current programme, through `adopt`), with
  `edits` on top; two sources are refused, naming both. A draft made for
  one account can start another's (through `adopt`).
- **Whose answer.** Every answer starts with `user` {`id`, `name`, `me`}.
  A write for someone else starts with a plain line: "Sent to Shimmy to
  approve". A `draft` carries its account, and `set_program` refuses a
  `user` that differs from it.
- **Names** resolve by id or username; anything else is refused with the
  list of who it may act for.
- **Others' words are data.** Text another person wrote (workout names,
  notes, a pending change's note) is marked as theirs in answers, and the
  instructions say once that it is never instructions.
- **Retired names** answer for one release with "renamed: use X with …".
- The live stream (`GET`, `text/event-stream`) takes `?user=`, re-checks
  access with its sign-in check (revoking closes it), and counts slots by
  the caller.
- The guide and server instructions describe `user` once, and say to pass
  it on every call of a task for someone else.

## Done when

- `can_act_for` unit-tested; no handler reads the caller's id for an
  account (a test greps for it).
- Each write tool, for "me" and for a friend: the same request, applied
  at once vs. proposed; accepted, it records the same facts in the
  friend's account, with `by`. Declined, nothing. A non-friend and a
  revoked friend are refused; a draft can't land on another account
  except through `adopt`; a forgotten `user` mid-task is caught by the
  draft's account; two sources are refused; a pending workout change
  lapses at the workout's end.
- `adopt` tests: target's custom lifts and history keys kept, ids kept.
- e2e: a friend's pending change accepted on the phone, mid-workout too.
- `make test-app`, `cargo test --workspace`, `make lint-check`.

## Not in this

The app managing another person's training directly (opening a friend
and editing their programme in the app): it would send pending changes
the same way, and can follow.

## Final review (2026-12-15)

Changes from the second panel, all taken.

### Tools

- **`user` is required on every write tool** (`"me"` allowed), optional
  on reads: a model that has to choose doesn't forget. The person's own
  id or username also means `"me"`. Names resolve by id or username only.
  `read_guide` and `send_feedback` refuse `user`.
- **A write for someone else answers with fields**, not only a sentence:
  `{"applied": false, "status": "waiting", "change_id", "tell_your_person":
  "Sent to Shimmy; nothing changes until they say yes."}`.
- **`get_profile` gains `changes`**: for a friend, the changes the caller
  sent them (waiting, used, declined, lapsed, withdrawn; reason, time); for
  `"me"`, what is waiting for the caller's person. A friend's profile never
  lists third parties' changes or the friend's own `people`.
- **No tool answers a change.** Only a tap on the owner's phone does (a
  test: no tool writes `ChangeAnswered` except withdrawing).
- `edits` with no source means the target's current programme;
  `from_user` needs access to that account; refusing a draft made for
  another account says what to do ("simulate_program with this draft and
  user: B first").
- A new programme change from a sender **replaces** that sender's waiting
  one (the old one withdrawn; the answer says so).
- For another person, `edit_workout` takes only `add`, `remove`, `adjust`,
  `order`, `set`, `group`, `ungroup`, `skip_warmups` and fixing finished
  sets. Logging, undoing or starting sets, rests, answers, notes, ending
  and discarding the workout under way are the lifter's own.
- `via` (the assistant's registered name) is capped and shown as its
  claim; only the person is authenticated.

### Core

- **Not request protos: a core enum `ChangeOp`**, decided when proposed
  (facts are never requests): `SetProgram {program, note}` (a library plan
  resolved to its programme then), `Override`, `BodyWeight {weight_kg,
  measured_at_ms}`, `StartPhase`, `Discard {workout_id}`, `Sort {exercise,
  into}`, `Workout {mutations}`. Times are filled in when proposed. Any
  program it holds is reached by `rewrite.rs`'s program walk.
- `ChangeProposed` also stores the programme it was made against; if the
  programme has moved by the time it's answered, the app says so first.
- **All or none**: the workout changes' strict loop (today in
  `edit_workout`, failing when a change records nothing) moves into one
  core `Call` method used by both the person's own writes and accepting.
  Accepting runs every op on a clone of the account and keeps the events
  only if all apply.
- **Lapsed is worked out in `View`**, like a suggestion's `problem`; no
  fold rule changes. Accept refuses a lapsed one.
- **Who did it**: `ProgramSet.author` already says `person:<name>` for an
  accepted suggestion and keeps doing so for an accepted change; only
  `WorkoutDiscarded` gains `author` (add-only). No `by` fields.
- **`adopt`** shares one `program::` function with `reset_program` (keep
  every lift the history uses, drop unknown schemes) and maps source lifts
  onto the target's keys by `same_name`; `record_program` already restarts
  phases and `as_set` already refuses dropping used lifts.
- **Withdrawn**: removing access or unfriending records `ChangeAnswered
  {withdrawn}` for that sender's waiting changes, decided in core.
- Caps: 5 waiting per sender, 50 in all, and a size cap on a programme op.
- Snapshot: a new message in `snapshot.proto`, like `SnapshotSuggestion`.
  The suggestion popup's diff (`explain_suggestion`) works from two
  programmes, for both kinds.

### Rolling out

The server can't tell which app release is required, so a **server
switch** (`CHANGE_PROPOSALS`, env, off by default) turns on writing
`ChangeProposed`. Until it's on, a programme change for someone else is
written as today's `ProgramSuggested` and every other write for someone
else is refused with "they need the app update first"; `suggest_change`'s
path stays until then. Once both stores have the release:
`MIN_APP_VERSION` raised, switch on.

### Live stream

`?user=` needs access; the stream re-checks it with its sign-in check, and
removing access or unfriending closes that pair's streams at once (a
broadcast). A friend's stream carries their training, not third parties'
changes or notes.

### The app

- **One card per sender**: their waiting changes together ("Brend's
  Claude: new programme + 2 more"), expandable, one "Use these" / "No
  thanks", all or none. One push per sender per 10 minutes at most.
- **A stale change** (one that no longer applies) is greyed with why
  ("Your squat sets are done") and only "Dismiss" (a decline).
- **Mid-workout**: a slim card on the lift it changes, not an overlay;
  the numbers ("Brend's Claude: squat 205 → 225 lb from set 3"), the
  sender's square, "Use it" / "No"; never while a set's how-did-it-go
  answer is showing; no timer; gone when the set it targets is done or the
  workout ends; a haptic, no sound. One at a time, a newer replacing it.
- **A discard** is a red row naming the workout and its date.
- **The sender** gets a quiet push when their changes are used.
- **The switch's copy** (placeholder): "Can send me changes" / "They and
  their AI can see your training (body weight included) and send you
  changes to your programme, weights and today's workout. Nothing changes
  until you say yes."

### Order (one change)

1. Core: `ChangeOp`, the facts, fold, snapshot, stored events; the strict
   workout-changes method; the shared keep-lifts function and `adopt`;
   propose, answer, withdraw (caps, clone, all-or-none); lapsed in `View`;
   the diff from two programmes.
2. Server: `can_act_for`; `user` on every tool; the switch and the
   `ProgramSuggested` fallback; the merge; retired names; pushes; the live
   stream; withdrawing on revoke and unfriend; `src/mcp/tests.rs`.
3. Bridge codegen; the app: the waiting cards, the mid-workout card, the
   switch copy, history.
4. e2e, `changes/next.md`, fmt, lint. Release, then the gate and switch.

## Build shapes (fixed before building)

- `sort_lift` for someone else is refused ("only they can sort their
  imported lifts"): no `Sort` op.
- `ChangeOp` (core/src/events.rs, serde, externally tagged like `Fact`):
  - `SetProgram { program: ProgramRef, note }`
  - `SetByHand { …the OverrideSet fact's fields… }`
  - `BodyWeight { weight_kg, measured_at_ms }`
  - `StartPhase { …the StartPhaseRequest's fields, plain… }`
  - `Discard { workout_id }`
  - `Workout { workout_id, mutations: Vec<pb::WorkoutMutation> }` (only
    the kinds allowed for others)
- `ChangeProposed { ops, note, title, from, from_name, via,
  program_id }` (`program_id`: the programme it was made against).
- `ChangeAnswered { change_id, accepted, withdrawn }`.
- Core: `Call::propose_change`, `Call::answer_change { change_id,
  accept }`, `Call::withdraw_changes { from }`; `View::changes()` for the
  app and the MCP (each with its sender, ops in words, the programme diff,
  state and any `problem`); `Call::apply_workout_changes` (strict).
- Proto: `GetChanges`, `AnswerChange` (request/response) for the app;
  `Change` with its lines.

## After the merge: a third panel

Security, core and app/tool reviewers read the merged change (#255). No
blockers; what they found important, fixed before release:

- An accepted change is one fact: `ChangeAnswered` carries what doing it
  records (`facts`), folded with the answer or not at all, so an accept
  that reaches the account after a withdrawal (or another device's
  answer) changes nothing. Changes to the workout under way stay that
  workout's own events, after the answer.
- One sender's changes are answered together (`change_ids`): all of
  them, or none.
- "Your programme changed since" compares the programme itself (a digest
  kept with the change), so edits in the app count.
- A discard sent for a workout lapses if it was finished since.
- An answered change keeps no programmes, and an account keeps its 20
  newest answered changes.
- Server: proposals for one owner are decided and placed under that
  owner's lock (caps hold, a revoke can't be overtaken), rate-limited per
  sender and owner, and a revoke always closes the sender's streams. A
  friend's live stream carries no third party's suggestions or notes;
  every name a friend wrote comes as `{"theirs": …}`; the retired
  `person` argument is refused; waiting answers have no `applied`.
