# Analytics and the Stats Page

First-party usage tracking: which screens a signed-in user opened and for how
long, and whether passkey sign-ins succeed. Rows live in our own SQLite and go
nowhere else but our own backups — there is no third-party SDK. The read side is an admin-only page
on the website, `/admin`.

```mermaid
flowchart LR
    subgraph App
        O[PageTrackObserver<br/>+ TrackedPage] --> T[PageTracker<br/>in-memory queue]
        L[AuthService<br/>passkey ceremony]
    end
    T -- "RecordPageViews (authed, batched)" --> A[AnalyticsService]
    L -- "RegisterStart / LoginStart … Finish" --> AU[AuthService]
    L -. "ReportAuthFailure (unauthenticated)" .-> AU
    A --> PV[(page_views)]
    AU --> AA[(auth_attempts)]
    W[web /admin] -- "GetStats (admin only)" --> AD[AdminService]
    AD --> PV
    AD --> AA
    AD --> ADM[(users.admin_since)]
```

## Page views

### How a page gets tracked

`app/lib/services/page_tracker.dart`. In order of preference:

| Kind of page | What to do | Name recorded |
|---|---|---|
| A `GoRoute` in `app_router.dart` | Nothing. `PageTrackObserver` is on the router and the `ShellRoute`. | The path template: `/settings`, `/exercise/:ex` |
| An imperative route | `pushPage(name: …)`, or `settings: RouteSettings(name: 'science')` | That name. A page over another to change something on it uses `sheet/<slug>` |
| A step inside one screen | Wrap it in `TrackedPage(name: …)`, or call `PageTracker.instance.enter(…)` | `onboarding/2-unit`, `tutorial/03-home_add` |

Unnamed routes — every dialog — are ignored, and their time counts toward the
page underneath. A page name is a stable slug: never a concrete id, never user
text, never copy (tutorial steps are named by position and target id, because
the copy gets rewritten). Step slugs are zero-padded or numbered so the stats
page sorts them into a funnel.

The workout screen is deliberately not instrumented beyond its route (`/`).

### Timing, queueing, upload

- Time on page is foreground time from a `Stopwatch`. Backgrounding the app
  closes the current view and resuming opens a fresh one, so a phone in a
  pocket does not count.
- A page passed through in under 250 ms (a redirect, a screen that hands
  straight to its first step) is dropped.
- Views queue in memory and upload when 20 have built up, 30 s after the first
  one queued, and on backgrounding. The queue caps at 500 and is lost if the
  app is killed — this is telemetry, not data.
- **Views seen before login are held until a session exists**, then uploaded
  under the account that signed in. That is how the login → onboarding →
  tutorial funnel is captured with every write still authenticated. Someone
  who never manages to sign in is invisible here; see *Sign-in attempts*.
- On logout the queue is cleared so one account's views are never uploaded
  under the next.
- Each view carries `(app_session_id, seq)`. The server's primary key is
  `(user_id, app_session_id, seq)` with `INSERT OR IGNORE`, so a retried batch
  cannot double count.
- A failed upload keeps the batch and retries it on the next flush.
- Until `PageTracker.attach` is called (it is called in `main.dart`) the
  tracker follows pages but never starts a timer or touches the network, so
  widget tests that pump a screen stay quiet.

The server (`src/server/analytics.rs`) drops rather than rejects anything
malformed: a page that is not a slug, a clock more than a day ahead or 30 days
behind, more than 200 views in a batch. Durations are clamped to 6 h. Platform
and app version come from the `x-platform` / `x-app-version` request metadata.

## Sign-in attempts

Passkeys are the only way in, so a broken passkey flow on some device is the
failure that matters most and the one page views cannot see. The server
already sees both halves of every ceremony, so `auth_attempts` gets a row on
each `RegisterStart` / `LoginStart` (keyed by the pre-allocated user id or the
challenge id) and the matching `Finish` stamps it `ok` or `rejected`.

A recovery request (`RecoveryStart`, see [auth.md](auth.md#getting-back-in-without-a-passkey))
is a row of kind `recovery`. A `rejected` row's `reason` is the refusal's slug
(`not_verified`, `unknown_passkey`, `expired`, …; `Refusal::slug`), which the
stats page counts.

**A row still `started` ten minutes later is a ceremony that died on the
device.** To learn why, the app wraps the on-device half of the ceremony
(`_reportingDeviceFailure` in `auth_service.dart`), classifies the exception
into `AuthFailureReason`, and calls `ReportAuthFailure`. The website does the
same for signing in and for a new passkey at `/recover` (`reportingFailure` in
`web/src/lib/auth-failure.ts`); a browser doesn't tell a page a prompt that
was cancelled from one with no passkey to offer, so both are `cancelled`.

`ReportAuthFailure` is **unauthenticated on purpose** — its caller is someone
who could not sign in. It is the one deliberate exception to "every handler
calls `authed_user_id`" outside the passkey handshake itself; do not copy it.
What keeps it safe:

- It cannot create a row. It is a single `UPDATE … WHERE attempt_id = ? AND
  outcome = 'started' AND started_at >= now - 1h`.
- So it only lands on an attempt the server itself issued, once, and never
  rewrites a verdict the server reached.
- The reason is an enum, never free text. The response does not reveal whether
  it landed.

No username is stored on an attempt. A successful registration's row is keyed
by the new user's id and is removed with the account.

## Admins and the stats page

`AdminService.GetStats` is gated by `authed_admin_id` (`src/server/support.rs`),
which, like `authed_user_id`, is called explicitly at the top of the handler.
`GetAdminStatus` only tells the website whether to show the "Stats" link.

Admins are granted **by username but stored by user id**: `admin add` sets
`users.admin_since` on the account holding the name.

```sh
# on the host, from the service's working directory, as the service user
./current/schlift admin add brensch
./current/schlift admin list
./current/schlift admin remove brensch
```

The command opens the same `DATA_DIR` and is safe to run beside the live
server. Two properties matter, and `admin_follows_the_account_not_the_name`
tests both:

- `admin add` fails for a name nobody holds. A grant can never sit waiting for
  whoever registers that name first.
- Deleting an account deletes its row, and the grant with it. The freed
  username can be re-registered, but the new account has a new user id and
  no rights.

Usernames themselves cannot collide or be changed: `users.username` is the
trimmed name, `UNIQUE COLLATE NOCASE` (SQLite's NOCASE folds ASCII letters
only), and no RPC renames a user.

`/admin?user=<name>` opens directly on that user's trail.

The page also shows, all behind `authed_admin_id`:

- **Everyone and their training** (`GetTrainingStats`): every account with
  when it was last in the app, its build, passkeys, signed-in devices and
  workouts; the finished workouts in the window; workouts per day; the lifts
  done; who has a workout open. Each account is read as any read is (its
  snapshot with what's held, `src/db/ledger/`) for that answer and dropped
  (`training_stats`, `src/server/analytics/training.rs`): the page costs a fold of
  every account (up to 2,000, eight at a time), which is why it is its own
  RPC and not part of `GetStats`.
- **Assistants** (`GetAssistantStats`): the calls to the MCP tools in the
  window, by person, tool, day and assistant, and who has one connected
  ([below](#assistants-tool-calls)); and what assistants said about the tools,
  with whose sent it (`ListAssistantFeedback`).
- **Lost passkeys** (`ListRecoveries`, `DecideRecovery`): the requests made
  at `/recover`, approved by typing the code the person sent. See
  [auth.md](auth.md#getting-back-in-without-a-passkey).

## Assistants' tool calls

Each `tools/call` to the MCP server leaves a row in `tool_calls`
(`src/mcp/usage.rs`): whose assistant, its name, the tool, what came of it
(`answered`, `sent`: a change waiting for a yes, `refused` with a reason, or
`failed`: our fault), whether it was about a friend's account, how long it took
and the size of the answer. Never what was asked or answered; a tool name
nobody has is kept as `unknown`, since it is the assistant's own words. A call
is answered whether or not its row could be written. One person's are counted
up to 5,000 at once, then one every 10 seconds.

`assistant_stats` (`src/server/analytics/assistants.rs`) adds up the window's
rows for the page. There is nothing from before the table was added
(December 2026); who has an assistant connected, and when it was last used, is
from `assistant_grants`.

## Retention and deletion

Nothing expires: telemetry is kept until the account it belongs to is
deleted, which is what the privacy policy promises. What is too old for the
stats page moves out of SQLite into files ([below](#the-archive)).
`page_views.user_id` references
`users(id) ON DELETE CASCADE`, so deleting the account deletes its views (a
test checks every `user_id` table cascades); `delete_user_account_and_data`
also deletes a successful registration's `auth_attempts` row.
Attempts that never became an account carry no username and stay.

`GetStats` aggregates at most `MAX_STATS_WINDOW_DAYS` (365) at a time. That is a
query-cost bound, not retention: `page_stats` reads every row in the window to
compute medians.

### The archive

`src/db/archive.rs` looks every hour for a month of `page_views`,
`auth_attempts`, `bug_reports` or `tool_calls` that ended more than
`MAX_STATS_WINDOW_DAYS` and a day ago, and moves it to
`data/telemetry/<table>/<YYYY-MM>.parquet`, every column, packed hard:

1. The month is written under another name, read back, and put in place only
   if it holds what went in, by count and by hash.
2. The file in place is read, and each row in it is deleted from SQLite if it
   is the same in every column. A crash anywhere is carried on from by the
   next pass; a row its file doesn't hold stays, and is logged.

Each person's latest page view stays in SQLite too, as when they were last
seen. Someone's trail on the stats page goes back only as far as SQLite does.

A month's file is never written again, but for a deleted account: its rows are
taken out within the hour (`purge_files`, kind `telemetry`), and out of the
backups with the last night that had them. The nightly backup takes the files
and never lets one go ([`deploy/backup`](../../deploy/backup/README.md)).

To read them, in `data/` or a restored backup:

```sh
duckdb -c "SELECT page, count(*) FROM 'telemetry/page_views/*.parquet' GROUP BY page"
```

## Disclosure

A report from Bug/feature (words, log, photo) is declared in the same places:
the policy's "Bugs and feature requests", Play's "Photos" and "Other
user-generated content" (optional), and Apple's "Photos or Videos" and
"Customer Support".

Collecting usage is declared in three places, which must stay in step with the
code: the "Usage data" and "Security data" bullets in
`web/src/pages/privacy.tsx`; Play Console → App content → Data safety ("App
interactions": collected, not shared); App Store Connect → App Privacy ("Usage
Data → Product Interaction", linked to identity, not used for tracking). The
two console forms are manual and are not tracked in this repo.
