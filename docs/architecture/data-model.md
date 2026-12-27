# Data Model

An account is a log of events; everything else about it is derived. The log
lives in two SQLite files — the account file on the phone and
`data/server.sqlite` on the server — and both fold it in memory with the same
core. Readable tables exist only in an exported file
(`core/src/projection.rs`). See [local-first.md](local-first.md) for how the
log is made and synced.

```mermaid
graph LR
    log["Event log<br/>(the truth)"] -->|"Account::fold"| acc["Account<br/>in memory"]
    acc -->|"projection.rs<br/>(export only)"| tables["Exported file<br/>workouts, sets, heart rate,<br/>exercise decisions, programs,<br/>templates, exercises"]
```

## The event log

| Where | Table | |
|---|---|---|
| Phone | `base(id = 1, seq, fold, state)` | The account as placed up to `seq`, written down (`schlift_core::snapshot`) |
| Phone | `placed(seq PK, id UNIQUE, event)` | Events the server placed after the base, in its order; folded into it every `FOLD_PLACED_AT` |
| Phone | `pending(n PK, id UNIQUE, event)` | Events recorded here that the server hasn't placed yet, oldest first |
| Phone | `meta(key PK, value)` | Whose account (user id, name), the last placed event's id |
| Phone | `heart_rate(workout_id, sampled_at_ms, bpm)` | Heart rate of a workout under way, never synced: recorded as one `HeartRateRecorded` when it ends |
| Phone | `workout_heart_rate(workout_id PK, start_ms, readings)` | Each finished workout's heart rate as recorded (a `HeartRateRecorded` holding only its readings), kept apart from the account; empty `readings` is "the server holds none" |
| Phone | `session_roster(session_id PK, roster)` | Who else was in each group session, as the server last said (a `SessionRoster`) |
| Server | `events/date=…/hour=…/*.parquet`: `user_id, seq, id, at_ms, kind, workout_id, heart_rate, event` | Every account's history, as placed, in the ledger's batch files (merged by hour and day) |
| Server | `event_files(file, user_id, min_seq, max_seq, events)` | Which files hold each account's events |
| Server | `account_snapshots(user_id PK, seq, fold, state, recent_ids, active_workout)` | Each account folded as of its last written event: its head |
| Server | `heart_rate/…/*.parquet` and `heart_rate_files(user_id, workout_id, file)` | Each finished workout's heart rate, typed, found by workout |

`event` is an `Event`, encoded (`proto/workout/v1/events.proto`, `core/src/events.rs`): `seq`, `id`, `at_ms`
(unix ms, as every time in an account is) and one fact — `WorkoutStarted`
(with each lift's decision), `SetStarted`,
`SetCompleted`, `SetEdited`, `SetUndone`, `RungAnswered`, `WarmupsSkipped`,
`ExercisesAdded`, `ExerciseAdjusted`, `ExerciseRemoved`,
`ExercisesReordered`, `SessionSet`, `WorkoutEnded`, `HeartRateRecorded`,
`ProgramSet` (the whole program document), `ProgramEdited` (one app edit
to its workouts), `Onboarded` (with the workouts it copies in),
`SettingUpdated`, `HistoryImported`, `OverrideSet`, `WorkoutDiscarded`,
`WorkoutEndMoved`. A kind this version doesn't know is kept and folds as
nothing. Exercises are named everywhere by their program key (`squat`,
`bench_press`), a string; see
[local-first.md](local-first.md#the-program-in-the-log) for the program
facts.

`seq` runs 1, 2, 3… with no gaps, given by the server; a pending event has
none yet. Ids the event creates (the workout, its sets, a copied workout) derive
from the event's `id` (`core/src/ids.rs`), so a replay rebuilds them
exactly. A fact's shape changes only through a rewrite (`core/src/rewrite.rs`)
and a `MIN_APP_VERSION` bump: see
[local-first.md](local-first.md#the-account-is-a-fold-of-events).

## The account

`Account` (`core/src/account.rs`) is what the fold produces: settings,
the program that plans and every program set before it (`programs`, by
event id; the workouts, i.e. the templates, are part of the program), the
starting weights (per lift, from onboarding or imported
history), the user's overrides (per lift: weight, reps, maybe sets, and
when), every workout (`WorkoutRecord`: the workout, its proposed and
completed sets, heart rate, and per lift its `ExerciseLog` — the decision
it was laid out from and every weight change since), and the active
workout's id. Each `WorkoutRecord` also holds the program its sets were
laid out by (from the start's recorded `rules`). Nothing else is kept: each lift's estimated max is walked
from the workouts whenever a plan is made (`core/src/plan.rs`). The
account is never the stored truth; the phone holds it in memory while the
account is open, and the server folds it when the website or an assistant
asks, from its snapshot (`account_snapshots`, see
[local-first.md](local-first.md#on-the-server)) and the events it holds
not yet written. A snapshot can always be folded again from the event
files.

## Exported tables

An exported account file (`Store::export`, `app/native/src/store/export.rs`) has
the log and, beside it, the account as plain tables, written from the fold
into the empty file so it reads as everything the app knows. Nothing reads
them back into the account, and no live file holds them: not the phone's,
not the server's. Heart rate is most of it (years of readings every second
or two), so its table is a reading a row keyed by workout and time, with no
other index; the app shares the file gzipped.

```mermaid
erDiagram
    workouts ||--o{ proposed_sets : "plans"
    proposed_sets ||--o| completed_sets : "logged as"
    workouts ||--o{ workout_heart_rate_samples : "records"
    workouts ||--o{ exercise_decisions : "plans each lift"

    workouts {
        TEXT id PK
        TEXT user_id
        TEXT name
        INTEGER started_at_ms
        INTEGER ended_at_ms "0 = in progress"
        TEXT session_id "'' = solo"
        TEXT template_id "'' = started empty"
        TEXT lifting_set_id
        INTEGER lifting_started_at_ms
    }
    proposed_sets {
        TEXT id PK
        TEXT workout_id
        INTEGER workout_order
        TEXT exercise "program key"
        INTEGER target_reps
        REAL target_weight
        INTEGER warmup
        INTEGER cancelled
        INTEGER rest_seconds
        INTEGER calibration
        INTEGER skipped
    }
    completed_sets {
        TEXT id PK
        TEXT workout_id
        TEXT proposed_set_id
        INTEGER actual_reps
        REAL actual_weight
        INTEGER started_at_ms
        INTEGER ended_at_ms
        INTEGER rest_until_ms
        INTEGER reps_left
        REAL jump_lb
    }
    workout_heart_rate_samples {
        TEXT workout_id PK
        INTEGER sampled_at_ms PK
        REAL bpm
    }
    exercise_decisions {
        TEXT id PK "workout id : position"
        TEXT workout_id
        INTEGER position "the order planned"
        TEXT exercise "program key"
        INTEGER sets
        INTEGER reps
        REAL weight
        REAL estimated_max "the max it was planned from"
        BLOB log "ExerciseLog: decision, reasons, weight changes"
    }
```

`WORKOUT_SCHEMA` (above) and `ACCOUNT_SCHEMA` are what an export
contains. `ACCOUNT_SCHEMA` is `programs` (every program the account has
had: id, `set_at_ms`, author, note, `current`, and the document as JSON),
`workout_templates` (the current program's workouts in order, with
`in_rotation`) and `exercises` (the current program's
exercises: key, names, equipment, the muscles it trains, class, progression). The
phone's live file holds only `meta`, `base`, `placed`, `pending` and
`heart_rate`; the server holds the account's events in its files, their
index, and its snapshot.

- **`ended_at_ms = 0` means in progress.** There is no status column;
  zero-as-null is the convention.
- **`completed_sets` has a row once a set is done.** A started set is the
  workout's lifting marker (`lifting_set_id`), not a row.
- **`proposed_sets.calibration`** marks a calibration rung; rungs count as
  warmups for volume.
- **`exercise_decisions`** is one row per lift per workout: the decision's
  numbers as columns for SQL, and `log`, the whole `ExerciseLog` (reasons
  and weight changes) as a proto blob.
- **`proposed_sets.cancelled`** is a soft delete (an exercise removed
  mid-workout), so ordering and history stay stable. `skipped` marks warmups
  skipped with "Skip".
- **`workouts.session_id`** is the session the phone recorded on the
  workout (`SetWorkoutSession`); `''` if it never joined one.

### Template library

`templates/library.yaml` is the source of truth for the workouts everyone
can copy: `groups` (key + label, in display order) and `templates`
(stable `id`, `name`, `group`, `blurb`, optional `default: true`, and the
exercises as keys of the built-in program, `core/programs/default.json`),
and `plans`: ready-made rotations (stable `id`, `name`, `blurb`, and
`templates`, a list of template ids). The core embeds the file at build
time (`core/src/template_library.rs`; `cargo test` fails on an unknown
exercise key, or a plan naming an unknown or repeated template).

**Editing the defaults:** change the YAML and release the app. Nothing of the
library is synced: the server does not send it, and the phone stores none
of it.

- **A library entry is copied, never followed.** Copying one makes a
  workout of the user's program (`WorkoutDef`) with the entry's name and
  exercises. From then on it is the user's own: renaming it or
  changing its lifts is an ordinary `SaveTemplate`, and a later change to
  the YAML never reaches it.
- **The fold never reads the library.** The copies are on the events:
  `Onboarded.workouts` and `ProgramEdited`'s `add` op hold the workouts
  whole. So the phone and the server fold the same log to the same
  account whatever library each build has.
- **Workouts' names are their own**: a write that would leave two
  sharing one (case and spaces aside) is refused where it is decided
  (`SaveTemplate`, `program::names_doubled` in `record_program` and for
  each `ProgramEdited`). It is not a check of the fold: an account from
  before the rule may hold such a pair and folds as it did. A user
  **has** an entry when a workout of theirs is called what it is.
  `AddLibraryTemplates` skips such an entry, so none is added twice; the
  fold's `add` skips a workout whose id the program has. A workout's
  `from_library` is no longer read; it is still written (empty) so apps
  before 1.5 read workouts, until a rewrite drops it.
- Every workout keeps its own exercises and sets plus `template_id`, so a
  change to a template never rewrites a past session.
- In the app's Manage sheet a library workout the user does not have is
  added to the rotation with + (`AddLibraryTemplates`, `in_rotation`;
  without it an entry is added as a reserve); the user's own are dragged
  within or between the rotation and the reserves (one
  `ReorderTemplates` with `rotation_count`: the order, and where the
  rotation ends), opened in the editor, or deleted.
- A ready-made plan is applied with `ApplyLibraryPlan(plan_id)`: an `add`
  (as reserves) for the plan's entries the user does not have, then one
  `reorder` whose first `rotation_count` ids are the user's workout for
  each entry in the plan's order (one already in the rotation first, else
  the first copied from it), and after them every other workout, the old
  rotation first, as reserves. Nothing is deleted.
  Never reuse or rename an id in the YAML.

## Rewrites

A change to a stored shape moves every account's events once
(`core/src/rewrite.rs`: an event as stored, as JSON before 26.52.3 or
protobuf, to the event it is now; ids and seqs kept; one that no longer
reads stops the move). The
server runs it at startup over its event files (see
[local-first.md](local-first.md#on-the-server)), the phone over its
pending events on opening a file of an older `FORMAT`.
`core/tests/testdata/stored_events_before_1_0.json` is the corpus it is
tested on.

## Server tables

What the server owns, as plain columns: who people are, how they sign in,
who trained together, and telemetry. A time is unix ms in a column named
`*_ms` (`session_members`' are, as accounts' are), unix seconds otherwise.
The schema is `src/db/migrate.rs`: one baseline, then a step a version (see [backend.md](backend.md#schema-changes)).

```mermaid
erDiagram
    users ||--o{ passkeys : "registers"
    users ||--o{ logins : "holds"
    users ||--o{ passkey_recoveries : "is asked for"
    users ||--o{ event_files : "logs"
    users ||--|| account_snapshots : "is folded as"
    users ||--o{ heart_rate_files : "records"
    users ||--o{ session_members : "trains in"
    users ||--o{ friendships : "is friends in"
    users ||--o{ shared_workouts : "shares"
    users ||--o{ page_views : "visits"
    users ||--o{ assistant_grants : "allows"
    users ||--o{ failures : "their app had"
    users ||--o{ tool_calls : "their assistants make"
    assistant_clients ||--o{ assistant_grants : "is granted"
    assistant_grants ||--o{ assistant_tokens : "holds"

    users {
        TEXT id PK
        TEXT username UK "COLLATE NOCASE"
        TEXT invite_token UK
        INTEGER created_at
        TEXT emoji
        TEXT color_hex
        REAL body_weight_kg
        INTEGER admin_since "NULL = not an admin"
    }
    passkeys {
        TEXT credential_id PK
        TEXT user_id FK
        TEXT passkey_json "webauthn-rs Passkey"
        INTEGER created_at
        TEXT created_ip
    }
    logins {
        TEXT token_hash PK "SHA-256 of the token"
        TEXT user_id FK
        INTEGER expires_at
    }
    passkey_recoveries {
        TEXT request_id PK
        TEXT user_id FK "NULL: nobody holds asked_username"
        TEXT asked_username "as typed"
        TEXT code UK "what an admin approves"
        TEXT credential_id
        TEXT passkey_json "emptied once decided"
        INTEGER created_at
        TEXT created_ip
        TEXT platform
        TEXT status "pending / approved / denied"
        INTEGER decided_at
    }
    event_files {
        TEXT user_id PK, FK
        TEXT file PK "Parquet, under events/"
        INTEGER min_seq
        INTEGER max_seq
        INTEGER events
    }
    account_snapshots {
        TEXT user_id PK, FK
        INTEGER seq "its head"
        TEXT fold "the rules it was folded by"
        BLOB state "schlift_core::snapshot"
        TEXT recent_ids "its latest event ids"
        TEXT active_workout
    }
    heart_rate_files {
        TEXT user_id PK, FK
        TEXT workout_id PK
        TEXT file "Parquet, under heart_rate/"
    }
    session_members {
        TEXT session_id PK
        TEXT user_id PK, FK
        INTEGER joined_at_ms
        INTEGER left_at_ms "0 = in it now"
        INTEGER ended_at_ms "left by ending a workout; 0 = not"
        TEXT workout_id
    }
    friendships {
        TEXT user_a PK, FK "user_a < user_b"
        TEXT user_b PK, FK
        INTEGER made_at_ms
    }
    shared_workouts {
        TEXT from_id PK
        TEXT to_id PK
        TEXT template_id PK
        INTEGER at_ms
    }
    page_views {
        TEXT user_id PK, FK
        TEXT app_session_id PK
        INTEGER seq PK
        TEXT page
        INTEGER entered_at_ms
        INTEGER duration_ms
    }
    assistant_clients {
        TEXT client_id PK
        TEXT client_name
        TEXT redirect_uris "JSON array"
        INTEGER created_at
    }
    assistant_grants {
        TEXT grant_id PK
        TEXT user_id FK
        TEXT client_id FK
        TEXT scope
        INTEGER created_at
        INTEGER last_used_at
    }
    assistant_tokens {
        TEXT token_hash PK "SHA-256 of the token"
        TEXT grant_id FK
        TEXT kind "access / refresh"
        INTEGER expires_at
    }
    failures {
        INTEGER id PK
        TEXT user_id FK
        INTEGER epoch_day
        TEXT app_version
        TEXT platform
        TEXT tag
        TEXT message
        TEXT kind
        TEXT file
        INTEGER line
        INTEGER expected
        INTEGER count
        INTEGER first_at_ms
        INTEGER last_at_ms
        TEXT log "'' once 30 days old"
        INTEGER added_at_ms
    }
    tool_calls {
        INTEGER id PK
        TEXT user_id FK
        TEXT client_name
        TEXT tool
        TEXT outcome "answered / sent / refused / failed"
        INTEGER for_friend
        INTEGER duration_ms
        INTEGER answer_bytes
        INTEGER called_at_ms
    }
    auth_attempts {
        TEXT attempt_id PK "user id or challenge id"
        TEXT kind
        INTEGER started_at
        INTEGER finished_at
        TEXT outcome
        TEXT reason
    }
```

| Table | Purpose |
|---|---|
| `users` | One row per user: profile, the invite token, and `admin_since` (set by `schlift admin add`). `username` is unique ignoring case. See [analytics.md](analytics.md#admins-and-the-stats-page) |
| `passkeys`, `logins` | See [auth.md](auth.md). A login is stored as its token's SHA-256, never the token |
| `passkey_recoveries` | Passkeys made for accounts whose owner lost theirs, held until an admin approves the code. Waiting ones lapse after 7 days; decided ones are kept 30. See [auth.md](auth.md#getting-back-in-without-a-passkey) |
| `event_files`, `account_snapshots`, `heart_rate_files` | Where each account's events and heart rate are, and the account folded as of its last. See [above](#the-event-log) and [local-first.md](local-first.md#on-the-server) |
| `session_members` | Every `(session, user)` that joined. The current session is the row with `left_at_ms = 0`, at most one per user (a partial unique index). See [multiplayer.md](multiplayer.md) |
| `friendships` | Gym bros: one row a pair (`user_a < user_b`), made when the two first share a session, deleted when either removes the other, for both, until they train together again. Friends may see each other's training and send each other changes (no switch) |
| `shared_workouts` | The workouts one gym bro has shared with another, so each goes to them once. Gone with the friendship |
| `page_views` | One row per screen visit, keyed `(user_id, app_session_id, seq)` so a retried upload is ignored. See [analytics.md](analytics.md) |
| `assistant_clients`, `assistant_codes`, `assistant_grants`, `assistant_tokens` | Assistants connected over MCP (`src/db/assistants.rs`): the OAuth clients that registered (or, keyed by its URL, one that connected by its client ID metadata document, as that document last said), the one-use codes a consent issued (bound to the PKCE challenge, 10 minutes), the grants a person made, and each grant's access (1 hour) and refresh (60 days, replaced on each use) tokens. Codes and tokens are stored as their SHA-256. See [backend.md](backend.md#mcp-assistants) |
| `failures` | What went wrong in someone's app on a UTC day, counted, with its latest log line. The line is dropped after 30 days and the row after 180. `failure_alerts` is what the owner was told of them, and is nobody's. See [analytics.md](analytics.md#what-fails-in-the-app) |
| `tool_calls` | One row per call an assistant made to an MCP tool, for the admin page: never what was asked or answered. Its old months move to files too. See [analytics.md](analytics.md#assistants-tool-calls) |
| `bug_reports` | What someone sent from Bug/feature, with the app's log. Like `page_views` and `auth_attempts`, its old months move to files: see [analytics.md](analytics.md#the-archive). At most 5 an hour each (`src/db/bug_reports.rs`) |
| `bug_photos` | The photo sent with a report, if one was: a JPEG the app scaled to 1600 px and stripped of what the camera wrote beside it, at most 1 MB. It goes with its report: with the account, or when the report's month moves to its file. To look at one: `sqlite3 server.sqlite "SELECT writefile('photo.jpg', jpeg) FROM bug_photos WHERE report_id = 7"` |
| `ticket_replies`, `closed_tickets` | A report is a ticket, numbered by its id. What the owner said back on it, and when it was closed (no row: open). Written from the website's admin page (`AnswerTicket`), which also sends the person a notification; they go with their report |
| `quotes` | The motivational quotes people suggest, whose each is, and whether it waits, was accepted or declined (`QuoteStatus`), decided on the admin page. The accepted ones are given to every phone (`ListQuotes`), which keeps them and picks one as a workout starts; the workout keeps the words and the username |
| `auth_attempts` | One row per passkey ceremony the server started (`kind`: `register` / `login` / `recovery`); `outcome` is `started` / `ok` / `rejected` / `client_error`. No username, no `user_id` |

Not stored, only in memory:

- **Which stream watches whom**: each Sync stream watches its own account,
  its session, and its partners' accounts (`src/db/changes.rs`).
- **Join requests**: `JoinRequests` in `src/db/session.rs`, answerable for two
  minutes.

## Referential integrity

Every table with a `user_id` column references `users(id) ON DELETE
CASCADE`. Deleting an account (`delete_user_account_and_data`,
`src/db/auth.rs`) is `DELETE FROM users WHERE id = ?` plus the account's
registration row in `auth_attempts` (keyed by the user id it created); the
cascade takes the events, passkeys, logins, recovery requests, session
memberships, page views, and assistant codes and grants (a grant's
tokens go with it). What the ledger's files and the telemetry archives hold
of it is taken out of them after (`purge_files`). A test discovers every table with a `user_id` column and fails if one
does not cascade.
