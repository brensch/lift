# Backend

A single Rust binary (`src/main.rs`) serving nine gRPC services over tonic,
with `tonic-web` for browser clients, and on axum a health endpoint and the
MCP server for assistants (`src/mcp/`). The domain lives in the `core/`
crate, which the phone runs too; the backend stores each account's event
log, folds it with the same core, and handles what needs a server: auth,
multiplayer, the web's reads, assistants and analytics.

## Module map

```mermaid
graph TD
    main["main.rs<br/>wiring, tracing, panic hook"]

    subgraph svc["src/server/ — RPC handlers"]
        sy["sync.rs"]
        w["workout.rs / settings.rs<br/>reads for the web"]
        mp["multiplayer.rs"]
        us["user.rs"]
        au["auth.rs"]
        an["analytics.rs"]
        asv["assistant.rs<br/>consent, connected assistants"]
        su["support.rs"]
    end

    subgraph mcpm["src/mcp/ — assistants"]
        mm["mod.rs<br/>JSON-RPC, OAuth endpoints"]
        mt["tools.rs"]
    end

    subgraph core["core/ — the domain"]
        acc["account.rs<br/>Account, apply, fold"]
        api["api.rs<br/>View / Call"]
        rules["program/, plan.rs, simulate.rs,<br/>workout/, exercise_progress.rs, volume.rs, …"]
    end

    subgraph data["src/db/ — ServerDb"]
        dacc["accounts.rs<br/>event store"]
        dauth["auth.rs"]
        dses["session.rs"]
        dan["analytics.rs"]
        dass["assistants.rs<br/>OAuth clients, grants, tokens"]
        dmig["migrate.rs<br/>schema, user_version"]
    end

    authst["auth.rs<br/>AuthState — WebAuthn"]
    sqlite[("SQLite")]

    main --> svc
    main --> mcpm
    mt --> api
    mt --> dacc
    mm --> dass
    asv --> dass
    sy --> dacc
    w --> api
    su --> dacc
    dacc --> acc
    acc --> rules
    api --> acc
    au --> authst
    svc --> data
    authst --> data
    data --> sqlite
```

### Responsibilities

| Module | Owns |
|---|---|
| `server/sync.rs` | `SyncService`: the bidirectional `Sync` stream (a device's events up; every placed event, the head and the session down) |
| `server/workout.rs` | `WorkoutService`: two reads for the web (`ListWorkoutSummaries`, `GetExerciseProgress`), answered by the core's `View` |
| `server/settings.rs` | `SettingsService.GetSettings`, the same way |
| `server/multiplayer.rs` | Sessions, invites, join requests, training partners |
| `server/support.rs` | `authed_user_id` / `authed_admin_id`, `read_api`, error mapping, the app-version gate (with `MIN_APP_VERSION` set, a call from an older app, or a native one with no `x-app-version`, gets `app_update_required`; the website, over grpc-web, sends none and passes) |
| `server/user.rs` | `GetUser` (with `food_units`, always on: apps up to 26.51.2 need to hear it), `UpdateMyProfile` |
| `server/auth.rs` | Passkey RPC surface (delegates to `auth.rs`) |
| `server/analytics.rs`, `server/analytics/` | Page views; the admin page's service and everyone's training |
| `server/assistant.rs` | `AssistantService`: the website's `/connect` consent (`DescribeConnect`, `AnswerConnect`) and the app's connected assistants (`ListAssistants`, `RevokeAssistant`) |
| `mcp/mod.rs` | The MCP endpoint (`/api/mcp`) and the OAuth endpoints it signs in with |
| `mcp/tools.rs`, `mcp/tools/` | The assistant's tools, through the core's `View` and `Call`: the calls, and in `tools/` how they are listed, the guide, drafts, the simulator, a workout's changes and the reads |
| `db/accounts.rs` | Accounts through the ledger: holding pushes, writes no phone holds, reads folded on request |
| `db/ledger/` | The ledger: events held until written (`log.rs`), batches written with their snapshots (`write.rs`), reads (`read.rs`), what a start does (`startup.rs`), the files, compaction |
| `db/archive.rs` | Old telemetry moved from SQLite to Parquet files, kept for good ([analytics.md](analytics.md#the-archive)) |
| `db/changes.rs` | Changes told to the streams they concern, by user or session |
| `db/session.rs` | `session_members`, invite tokens, join requests (in memory) |
| `db/failures.rs` | `failures`: what went wrong in people's apps, and what the owner was told of it |
| `db/tool_calls.rs` | `tool_calls`: the calls assistants made, for the admin page |
| `db/assistants.rs` | `assistant_clients`, `assistant_codes`, `assistant_grants`, `assistant_tokens` |
| `db/migrate.rs` | The schema, one version at a time (`PRAGMA user_version`) |
| `db/` | All of the server's SQL. The only other SQL is `core/src/projection.rs`, which writes the phone's export. |
| `demo_seed.rs` | Demo accounts (`SEED_DEMO_USER`, `test-auth` builds only): plain rising sessions imported with `ImportHistory` (`HistoryImported`) (the core's walk works out each lift's max), a live session through the real start |

The rules — the program, the plan, the reducer, volume, summaries — are in
`core/`; see [local-first.md](local-first.md) and
[workout-lifecycle.md](workout-lifecycle.md).

## The event store

The ledger (`src/db/ledger/`) keeps every account's history and its
snapshot; see [local-first.md](local-first.md#on-the-server) for how. In
short: a device's events are held in memory until the account is written
(its workout ends), then placed, written with every other account due in
one batch (one events Parquet file, one heart-rate file, the snapshots and
the index in one SQLite transaction), and told to the account's streams
placed (`Change::Account`), which is their ack. Before that the Sync handler
refuses a push holding an event that won't read back or whose plans or
program no app makes (`Event::plans_are_sane`), and skips events already
held or written, by id. Nothing about a workout, set, template or setting
is copied into a table.

Reads (`read_account`, `read_api`: the website's and the assistants') fold
the snapshot and the events held, without heart rate, answer, and keep
nothing. Partners' live status is never computed here: each phone folds it
(see [multiplayer.md](multiplayer.md)).

## Database access model

There is **no write-worker thread and no channel**. `ServerDb` holds two sqlx
pools against the same WAL-mode file:

```mermaid
graph LR
    subgraph ServerDb
        wp["write_pool<br/>max_connections = 1"]
        rp["read_pool<br/>max_connections = 16"]
    end
    wp -->|"serialised writes"| f[("data/server.sqlite<br/>journal_mode = WAL<br/>synchronous = NORMAL<br/>busy_timeout = 30s")]
    rp -->|"concurrent reads"| f
```

Defined in `ServerDb::new_in_dir` (`src/db/mod.rs`).

- **Writes serialise** through the single write connection.
- **Reads run concurrently** (16 connections) and, under WAL, never block writes.

### Changes

`ServerDb::watch(topic)` (`src/db/changes.rs`) hears the changes that
concern a `Topic`: a user (`Account(events)`, `Membership`,
`JoinRequests`) or a session (`Session`). Each topic has its own channel,
made by its first watcher and dropped once nobody watches, so a change wakes
only the streams it concerns, however many are open. A Sync stream watches
its user, and the session its user's pointer names, moving with the
pointer. One topic is everyone's: `Finished` hears each workout the ledger
writes ended (`Finished { user_id, workout_id }`), for sending it on to
connected apps (below). In-process only, which is one more reason the backend is
single-instance.

### Storage follows authority

What the phone (or an assistant, through the core) makes is account events: each
is the event as protobuf in the ledger's files, stored as placed and never
interpreted by SQL. What
the server owns (users, passkeys, logins, who trained together, telemetry)
is plain columns, with no proto blobs, and every `user_id` references
`users(id) ON DELETE CASCADE`. What only matters while the server runs
(join requests, which stream watches whom) is in memory. Partners' live
status is not on the server at all. See
[data-model.md](data-model.md#server-tables).

### Schema changes

`src/db/migrate.rs` holds the schema. `PRAGMA user_version` is the version
a database is at. An empty database is made at the latest version whole
(`BASELINE`); a database below version 13 (from before 0.26) is refused;
past that, `migrate` runs every step after the database's version, in
order, each in its own transaction, at startup (from
`ServerDb::new_in_dir`). A schema change is a new `if version < N` block at
the end, and the same change made to `BASELINE`; a step that has shipped is
never edited.

Step 14 (1.0) moves `session_members`' times to unix ms and queues the 1.0
rewrite of every account's events (`ledger_rewrites`), which the ledger
runs when it opens (see
[local-first.md](local-first.md#on-the-server)).

## Service surface

```mermaid
graph LR
    subgraph "SyncService"
        y1["Sync (bidi stream)"]
    end
    subgraph "AuthService"
        a1["RegisterStart / RegisterFinish"]
        a2["LoginStart / LoginFinish"]
        a3["AddPasskeyStart / AddPasskeyFinish"]
        a4["ListPasskeys / DeletePasskey"]
        a5["Logout / DeleteAccount / TestLogin<br/>ReportAuthFailure"]
    end
    subgraph "WorkoutService (web reads)"
        w1["ListWorkoutSummaries / GetExerciseProgress"]
    end
    subgraph "MultiplayerService"
        m1["JoinViaInvite / LeaveCurrentSession"]
        m2["GetSessionRosters"]
        m3["GetMyInviteToken"]
        m4["RequestJoinPartner / GetJoinRequests<br/>RespondJoinRequest"]
        m5["GetTrainingPartners"]
    end
    subgraph "SettingsService"
        s1["GetSettings"]
    end
    subgraph "UserService"
        u1["GetUser / UpdateMyProfile"]
    end
    subgraph "AnalyticsService / AdminService"
        x1["RecordPageViews / GetAdminStatus / GetStats"]
        x2["GetTrainingStats / ListRecoveries / DecideRecovery"]
    end
    subgraph "AssistantService"
        as1["DescribeConnect / AnswerConnect"]
        as2["ListAssistants / RevokeAssistant"]
    end
```

There are no per-write workout RPCs: every write to an account is an event
that arrives over `Sync` (or, for a program an assistant sets, is placed by
the MCP server), and a device catches up over the same stream. The
program RPCs (`GetProgram`, `SetProgram`, `SimulateProgram`, …) are the
core's, answered on the phone; no gRPC service exposes them.

Every RPC except the auth handshake (which includes `RecoveryStart`,
`RecoveryFinish` and `RecoveryStatus`: their caller has lost their passkey),
`ReportAuthFailure`, `Logout` (which only deletes the token it is sent) and
`DescribeConnect` (shown before signing in; nothing in it is the person's)
begins with
`authed_user_id(&request, &self.db)`, which validates the bearer token against
`logins` (by the token's SHA-256). There is no middleware doing this — it is called explicitly in
each handler, so **a new handler that forgets the call is unauthenticated**.
`Sync` authenticates on the stream's headers before reading anything. An
open stream ends once its login goes: signing out, removing a passkey (which
signs out the other logins) and deleting the account tell the user's streams
at once (`Change::SignedOut`), and a stream about to send asks again once a
minute has passed since it last found its login good, which catches expiry
without a query per change.

`Session` (`current_session` in `src/server/multiplayer.rs`) carries who
else is in the caller's session. "Who's up next" is derived on the client from
them.

## MCP: assistants

An assistant (an LLM client such as Claude) reads a person's training and
sets their program over MCP (`src/mcp/`), Streamable HTTP with JSON-RPC 2.0
at `POST /api/mcp` (`initialize`, `ping`, `logging/setLevel`, `tools/list`,
`tools/call`), and a live stream of the person's events at `GET /api/mcp`
(below). It signs in the way the MCP authorization spec
describes, OAuth 2.1:

| Endpoint | |
|---|---|
| `/.well-known/oauth-protected-resource` | Which authorization server signs in for `/api/mcp`: this one |
| `/.well-known/oauth-authorization-server` | Its metadata |
| `/api/oauth/register` | Dynamic client registration (RFC 7591): public clients, no secret. A redirect URI must be https, http to loopback, or a native app's own scheme |
| Client ID metadata documents | Instead of registering, a client's `client_id` can be an `https://` URL serving its metadata (`client_id_metadata_document_supported`, `src/mcp/cimd.rs`). Fetched at `/connect` (both `DescribeConnect` and `AnswerConnect`) and at the code exchange, never on a refresh: a domain on the default port with a path, every address it resolves to public and the connection pinned to the vetted one, no redirects, 5 s, 64 KB, a few at once; kept an hour (a failure a minute). Its `client_id` must be the URL exactly, its `redirect_uris` must include the one asked for (a plain http loopback one on any port, RFC 8252 §7.3, as for a registered client: Claude Code lists `http://localhost/callback` and asks for an ephemeral port) and pass the registration rules, and it may not claim a secret. It is saved as an `assistant_clients` row keyed by the URL, so grants and tokens work as for a registered client. The consent page shows its `client_name` with the URL's host: "Claude (claude.ai)" |
| `/connect` (website) | The authorization endpoint: `web/src/pages/connect.tsx` signs the person in with their passkey, shows the client and what it may do (`CAN`), and on Allow calls `AnswerConnect`, which issues a code bound to the PKCE challenge (S256 only) |
| `/api/oauth/token` | Exchanges the code with its verifier for an access token (1 hour) and a refresh token (60 days); each refresh replaces both |

An unauthenticated call to `/api/mcp` gets a 401 with
`WWW-Authenticate: Bearer resource_metadata=…`. There is one scope,
`program`. A grant is server-owned rows (`db/assistants.rs`, see
[data-model.md](data-model.md#server-tables)); the app's Settings →
Program and the website's `/connect` (opened without a request) list them
and revoke them.

The tools (`mcp/tools.rs`, `mcp/tools/`):

| Tool | Does |
|---|---|
| `read_guide` | `core/programs/GUIDE.md`: what a program is, every field; then the Live section (`tools::LIVE_GUIDE`), how to follow the stream; whole, or one `section` by heading |
| `get_program` | The current document, who set it and why, the earlier ones; `id` opens an earlier one (`GetProgramVersion`), `part` one path (a lift resolved, with where each setting comes from) |
| `get_profile` | Unit, the workouts and the rotation's suggestion, starting weights, overrides, this week's volume, what is recovering, per lift its estimated max, last session and next plan; `changes` (below) and, for the person, `people` |
| `get_history` | The workout under way (each set with the ids live events name) and finished ones, each lift's planned and done sets (by lift, since, limit) |
| `get_progress`, `list_exercises`, `list_library`, `list_unsorted_lifts` | Each lift's sessions; the exercises; the workout library and plans; an import's lifts waiting to be sorted |
| `simulate_program` | A draft over the recorded history and forward (`SimulateProgram`): the rotation's suggestion, a workout, or the lifts named; with no workout, the last one's lifts. `maxes` makes the scripted lifter's ramp settle where a lifter of that max would; `summary` gives each set as done and each workout's minutes (`simulate_detailed`). `sessions: 0` only checks it. A clean draft is kept as a `draft` id |
| `set_program` | The draft sent to be the program, with the assistant's note: it waits for the person's yes (below) |
| `edit_workout`, `start_phase`, `discard_workout`, `set_weight`, `record_body_weight`, `sort_lift` | What the phone can do: the workout under way (or a finished one's done sets), a phase or deload now, a finished workout thrown away, a lift's next numbers, body weight, an import's lift sorted |
| `send_feedback` | How the tools went, or with `trouble` what went wrong; each has its own daily allowance, and every refusal and every change's answer asks for it |

Limits, each answered as a tool error that says how long to wait or what
fits: 300 calls a person at once, then two a second (`Mcp::calls`); 30
simulations, then one every 5 s (`Mcp::simulations`); a simulated workout of
at most 40 lifts, and 1,200 lifts over a run (sixty sessions of twenty).
Simulations run two at a time, off the async threads. A token that can't be
looked up is a 503, not the 401 that signs an assistant out, and a grant's
`last_used_at` is written at most every 5 minutes.

A draft (`simulate_program`, `set_program`) is one source, `draft`,
`program`, `plan` (merged in as on the phone) or `from_user` (that
account's current programme through `program::adopt`), with `edits` on top;
none is the current program. Retired names (`get_earlier_program`,
`get_program_part`, `validate_program`, `use_plan`, `suggest_change`,
`list_people`) answer with what they became, as a tool error, and so does
any call given the retired argument `person` (now `user`).

Every tool but `read_guide` and `send_feedback` takes `user` (required on
writes): `"me"`, or the id or username of one of the person's friends
(`friendships`: one row a pair, made by training together, gone for both
when either removes the other; there is no switch), checked
on every call by `ServerDb::can_act_for` (`mcp/people.rs`). Every answer starts with `user`.
Reads are the same for anyone. A write is never made: whoever's account it
is for, the caller's own included, it is recorded there as a
`ChangeProposed` (`Call::propose_change`, from `person:<caller>`, via the
client's name), which only their phone answers (`AnswerChange`, Accept or
Deny). One path and one list of changes for everyone; a workout's note alone
is refused for a friend, as it's kept as the person's own words with no
author. A friend's *Suggest a workout* in the app (`SuggestWorkout`) is the
same change with no `via`.

The answer is `status: waiting` with the change's id (`applied` is only ever
a count of edits made), and says when accepting would leave the next workouts
as they are (the phase running sets them). A `set_program` holds its edits,
made on the programme as it is when accepted; a person's assistant has one
such change waiting at most, and the next builds on it and takes its place,
so two in a row never undo each other. A change to a workout applies to what
it named or not at all (`moment_passed`). Each send
(`people::hold`) spends one of a friend's allowance for that owner
(`Mcp::proposals`, 20 then one every three minutes, in memory; the person's
own has only the limits above) and, while
deciding and placing, holds the owner's lock (`ServerDb::lock_owner`, one
per account, held weakly) and checks `can_act_for` again under it, so two
sends can't both pass the core's cap (20 waiting a sender) and one decided as
access goes is refused or placed before the withdrawal. `get_profile`'s
`changes` lists, for a friend, what
the caller sent them, and for the person what waits for them and what became
of their own assistants'; text another
person wrote comes as `{"theirs": …}`: notes, the names they gave and, in
a friend's programme document, every name, note, description and form cue
(keys stay plain; an edit's `{"theirs": text}` is read back as the text).
Taking access away (`RemoveFriend`, which withdraws both ways, or the
sender's account deleted) withdraws what that person sent still waiting
(`Call::withdraw_changes`, under the owner's lock) and sends
`Change::AccessRemoved` even if that fails, which ends their assistants'
streams of the account.
Pushes: `change_sent` to the owner, their own assistant's too (one a sender
in ten minutes or until they answer; never shown while the app is open), and
`change_used`, quiet, to a friend when the owner accepts.

### The live stream

An always-on assistant follows the person's training as it happens
(`mcp/live.rs`): `GET /api/mcp` with `Accept: text/event-stream` and its
bearer token opens MCP's listening stream (a GET without that Accept is
405, as the transport says for a stream not offered; no token, 401 as for a
POST); `?user=` follows a friend (403 otherwise),
checked again with the token and ended at once by `Change::AccessRemoved`,
and carries none of the changes others sent them (nor the
author and note of a programme set or workout discarded from one). It watches `Topic::User`, as the person's phones' Sync streams do,
and forwards what multiplayer forwards: `Change::Live` (events as a phone
pushes them) and `Change::Account` (placed), each event id once (a stream
remembers the hashes of the last 256 it sent). Each batch, up to 20 events,
is a `notifications/message` (MCP logging; `initialize` advertises
`logging: {}`):

```json
{"jsonrpc":"2.0","method":"notifications/message","params":{"level":"info",
 "logger":"schlift.events","data":{"events":[{"id":"…","at_ms":1800000000000,
 "kind":"SetCompleted","text":"Set done: 5 reps @ 185 lb",
 "fact":{"workout_id":"…","proposed_set_id":"…","actual_reps":5,
 "actual_weight":185.0,"completed_at_ms":1800000000000}}]}}}
```

`fact` is the fact as stored, less what only the planner reads (a start's
`rules`, each decision's `reasons`, added lifts' `definitions`, the heart
rate's readings); past 4 KB it is left out and `truncated: true` says so (an
import, a whole program: the guide names the tool). `text` is a line made
from the fact alone. The server folds nothing for the stream and replays
nothing: the guide's Live section tells the assistant how to fold the
events into "what's happening now", and to read with the tools when it
connects, when told it fell behind (a lagged receiver sends one
`data.missed` message) or when more than 100 events come at once (one
`note` instead of the events).

Limits: two streams per person (a third ends the oldest), 10,000 in all
(503 past it), a keepalive comment every 25 s (how a client gone quietly is
noticed), and an hour at most, no longer than the access token; the client
reconnects (the stream's first comment carries `retry`). The token is
checked again every five minutes and at once on `Change::SignedOut`, which
revoking a grant now sends, as signing out does. Stopping the server ends
every stream at once (`Streams::stop`), before the Sync streams' drain. A
stream is a task, a broadcast receiver, an 8-slot channel and its 256 id
hashes: a few KB, waking only for its person's changes. Responses carry
`Cache-Control: no-cache, no-transform`, so Caddy's `encode` leaves them
alone, and the `/api/*` proxy's `flush_interval -1` passes each message on
as it comes.

Drafts (`tools::Drafts`) are only in memory, like everything that matters
only while the server runs: the last few per person for two hours, each
for one account and tied to a digest of the program it was made from, so
one made before the app or another assistant changed the program is
refused. `set_program` refuses a draft made for another account (a
forgotten `user`); `simulate_program` adapts it (`program::adopt`). A
restart loses them and the assistant sends its edits again.

## Error handling

The core returns `CoreError` (`InvalidArgument` / `NotFound` /
`FailedPrecondition`, with a message); `core_status` in `support.rs` maps it to
a gRPC `Status`. Inside the reducer, `WorkoutError` (`core/src/workout/mod.rs`)
carries a `&'static str` and converts into `CoreError`. `internal_error` maps
DB errors to `Status::internal`.

## Observability

`tracing` with JSON output, flattened events, filtered by `RUST_LOG`
(default `warn`). Each handler emits one `info!` on entry with the RPC name and
user id; a Sync stream logs its open and close. A panic hook logs location
and message before unwinding.

## Tests

- `src/server/sync_tests/` — pushed events folding into the same
  account, a resent batch placed once, two devices' events placed in the
  order they arrive, the largest push placed in seconds, a push after
  deletion storing nothing, events read back as they were pushed; and over a real server on a local port, the Sync
  stream: a partner's progress as it happens, a late partner getting the
  workout so far (and only the workout), discarding the workout leaving the
  session, a heartbeat answered, a deleted account unable to push, a
  signed-out stream sent nothing more (an expired one too, once its
  once-a-minute recheck is due), a deleted partner out of the
  session, a new profile to partners without the body weight, a device
  catching up and hearing the others, and a stranger turned away.
- `src/db/migrate.rs` — a fresh database starts at the latest version, one
  from 0.26 moves to the baseline (its schema the same, the rewrite
  queued), and one from before 0.26 is refused.
- `src/mcp/tests/` — only safe redirect URIs register; an assistant
  registers, is allowed, exchanges and refreshes its tokens, and sets a
  program through the tools; one connects by its metadata document (served
  from a table), and a document for another id, a redirect it doesn't
  list or an address not to fetch is refused. The live stream: 401
  without a token, an event sent once though heard live and placed, only
  the person's, a big fact truncated, a third stream ending the first,
  revoking the grant or stopping the server ending it.
- `src/mcp/cimd.rs` — only public addresses are fetched (private,
  loopback, link-local, CGNAT, reserved, IPv4 inside IPv6), a name with
  any private address is refused, only plain https URLs are client ids, a
  document must name its own id and safe redirects, and one is read once
  an hour. An ignored test does the real fetch (`-- --ignored`).
- `src/db/assistants.rs` — a grant from consent to revocation.
- `src/demo_seed.rs` — both demo users seed, and the walk over their
  history rises.
- `src/server/multiplayer_tests.rs` — session roster and training-together
  history through the real handlers.
- `src/server/auth/` — the passkey ceremonies with a software passkey
  (each challenge spent once, add-passkey, the last passkey kept), TestLogin
  gated on its feature, the per-client cap on ceremonies, and auth-attempt
  tracking.
- `src/server/analytics/tests.rs` — page views and the admin stats.
- `src/db/archive/tests.rs` — old telemetry moves to files with nothing lost
  or doubled, also when cut short; the stats page reads the same after; a
  deleted account leaves the files.
- `src/db/auth.rs` — logins are stored hashed; a sign-up is the account and
  its passkey or nothing; every table with a `user_id` cascades from
  `users`, and deleting an account leaves nothing of it.

The domain's own tests are in `core/`; see [testing.md](testing.md). Run
everything with `cargo test --workspace --all-targets`.
