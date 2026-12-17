# Rules for `src/` (the server)

Beside the ones in [`AGENTS.md`](../AGENTS.md).

- **Every gRPC handler calls `authed_user_id` (or `authed_admin_id`) itself**;
  there is no middleware. The deliberate exception is `report_auth_failure`
  (besides the passkey handshake, which includes the recovery request and
  its status) — do not copy it.
- **Storage follows authority.** What the phone makes (training, templates,
  settings) is only ever account events; the server places and stores them
  (the event files, `src/db/ledger/`) and never copies them into tables.
  What the server owns (users, passkeys, logins, who trained together,
  telemetry) is plain columns, no proto blobs. What only matters while the
  server runs (join requests, which stream watches whom, the events a
  phone sent that aren't written yet) is in memory; the phone holds those
  events until they come back placed, so a restart loses nothing. The
  server holds no folded account in memory and computes no live state:
  partners' status is folded on each phone from the workout events the
  server routes to it. The one exception is `account_snapshots`: each
  account folded as of its last written event, written in the same
  transaction as that event's place in the files, so an account's head is
  its snapshot's seq. It must equal the whole fold of the files
  (`testkit/tests/snapshot.rs`) and is stamped with the core that folded
  it; by other rules it is folded again from the files when next used.
  Never delete snapshots (a migration step marks them stale): a phone
  opening on an account without one would be sent it empty.
- **Server schema changes are a new step in `src/db/migrate.rs`**: an
  `if version < N` block at the end of `migrate`, run once at startup and
  tracked by `PRAGMA user_version`. Never edit a step that has shipped.
- **A table with a `user_id` column references `users(id) ON DELETE
  CASCADE`**: deleting the user deletes their rows. A test fails if one does
  not.
