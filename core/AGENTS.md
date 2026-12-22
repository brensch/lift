# Rules for `core/`

Beside the ones in [`AGENTS.md`](../AGENTS.md).

- **Account state lives in the core, not the server or Dart.** A new write
  is a new `Fact` in `core/src/events.rs`, a branch in `Account::apply`
  (`core/src/account.rs`) and a method in `core/src/api/` that decides it;
  never a new server RPC or a rule in a provider. A fact is what was
  decided (times filled in, plans and library entries as they were), never
  the request; it must fold deterministically: no clock, no randomness, ids
  from the event's id.
  See [`docs/architecture/local-first.md`](../docs/architecture/local-first.md).
- **Stored events are protobuf (`proto/workout/v1/events.proto`), and
  changing their shape is a rewrite.** A fact, or a proto message a fact
  holds (a template, a decision, a workout), may gain a field freely; it
  may renumber, retype or drop one when it is a real improvement, but only
  with a step in `core/src/rewrite.rs` that moves what is stored
  to the new shape (the server runs it once over every account, the phone
  over the events it still holds unsent) and a `MIN_APP_VERSION` bump in
  the same release, so no app writes the old shape again. Without that,
  only add (`scripts/proto_breaking.sh` checks the wire in CI).
  `core/tests/stored_events.rs` fails on bytes that change, and a new fact
  goes in its `since()` (the JSON before 26.52.3 is frozen). A new kind is a
  line in the `facts!` table in `core/src/events.rs` and a member of
  `Fact` numbered after the last; a kind no longer written becomes
  `Retired`, its number kept. `core/src/legacy/` is frozen: it reads only
  the JSON stored before 26.52.3.
  Changing how an existing fact folds changes every stored account: the
  phone and the server must fold the same events to the same account. An
  older app keeps a fact it doesn't know and folds it as nothing; nothing
  may write a new kind into accounts until the app that knows it is
  required. Never reuse a removed proto field's number.
- **A new `Account` field goes in `core/src/snapshot.rs`** (it won't compile
  until it does).
