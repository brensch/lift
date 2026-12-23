# Multiplayer Sessions

Two or more lifters share a *session* so each can see what the others are doing
and whose turn it is. The server only knows who is in which session; where
each member is up to, every phone folds for itself from the others' workout
events, which the server routes and never computes. It is the one part of the
app that needs the network. Offline, you drop out of view and nothing else
breaks.

## The invariant

`session_members(session_id, user_id, joined_at_ms, left_at_ms,
ended_at_ms, workout_id)` (times in unix ms, as accounts' are) is the
single source of truth for "is this user in a group right now?". The user's current session is their row with `left_at_ms = 0`, and a
partial unique index on `user_id WHERE left_at_ms = 0` makes a second one
impossible. Rows are written when someone joins, leaves, first trains in the
session or ends that workout — never per set. `ended_at_ms` is when ending their
workout took them out: their finished workout stays on show to the others for
`SHOWN_FOR_MS` (3 h, `schlift_core::session`).

**A member's part in a session is one workout**, `workout_id`: the first
they train in after joining (the one under way when they join, or the next
they start). It is set from the first of their pushed events that starts it,
puts it in the session (`SetWorkoutSession`) or does a set of it, as long as
that comes within `SHOWN_FOR_MS` of joining (`ServerDb::follow_session`,
`src/db/session.rs`). A workout left open from earlier is not under way: one
with nothing in it for `SHOWN_FOR_MS` before it is put in the session,
ended or thrown away stays the member's own, and ending or throwing it away
leaves them in the session for the next one they start. Only that workout's events go to the others — all of
them, late ones and catch-up after a reconnect included, until the member is
off the roster — and nothing of any workout before or after it. Ending it is
leaving.

Everything else is derived, and none of it on the server:

```mermaid
graph TD
    sm["session_members<br/><b>who, on the server</b>"]
    ev["each member's events, as they send them"]
    sm -.->|"roster, down the Sync stream"| ph["each phone"]
    ev -.->|"their workout's events, routed"| ph
    ph -.->|"folds each partner<br/>(memory only)"| ps["partners' status"]
    ph -.->|"SetWorkoutSession event"| ws["workout.session_id<br/>(on the account)"]
    sm -.->|"rows kept after leaving"| tp["training partners<br/>and rosters"]

    style sm fill:#2d5a2d,color:#fff
```

A partner's status is folded on the caller's phone
(`schlift_core::session::partner_status`): their workout under way, or else
the last one to end since they joined, from the events of that workout alone.
A workout carries everything it needs to fold — its name and unit are on its
`WorkoutStarted` — so the rest of their account is never needed, and never
sent. A partner is off show once their workout ended `SHOWN_FOR_MS` ago,
or once it (or, before they have one, their joining) has gone that long
without an event (walked off without ending, or joined and never started).

## Transitions

```mermaid
stateDiagram-v2
    [*] --> Solo
    Solo --> InSession: JoinViaInvite / RespondJoinRequest(accept)<br/>(both users gathered into one session)
    InSession --> Solo: LeaveCurrentSession<br/>(left_at_ms stamped, off show)
    InSession --> InSession: first trains in a workout<br/>(workout_id set)
    InSession --> Solo: their workout ended<br/>(left_at_ms and ended_at_ms stamped, still on show)
    InSession --> Solo: their workout discarded, or another started<br/>(left_at_ms stamped, off show)
    InSession --> Solo: idle SHOWN_FOR_MS<br/>(left_at_ms stamped when first noticed)
    note right of Solo
        After EndWorkout the finished
        workout stays on show a while,
        so partners keep seeing your result.
    end note
```

Idle is measured on the member's workout, not on reads: they are out once
their workout in the session has had no event for `SHOWN_FOR_MS`, or,
with none yet, once they joined that long ago. It is written (`left_at_ms`) the
first time it is noticed — when their phone connects, someone joins them, they
join someone (so rejoining a session they went idle in is a fresh join), or
they push the event that would start training late — so a member who walked
off without ending, or never started, is never pulled back in by what they do
days later, and no one joining them later lands in the old group.

| Transition | Where |
|---|---|
| `JoinViaInvite`, `RespondJoinRequest`, `LeaveCurrentSession` | `src/server/multiplayer.rs` |
| Their workout set, ended, discarded or replaced | `follow_session` in `src/db/session.rs`, on every push |
| Rows and the idle cut-off | `get_user_current_session` in `src/db/session.rs` |
| A partner's status, on the phone | `schlift_core::session` |

## Joining

```mermaid
sequenceDiagram
    participant A as Alice (inviter)
    participant B as Bob (joiner)
    participant S as Server
    participant DB

    A->>S: GetMyInviteToken
    S->>DB: users.invite_token
    S-->>A: token
    Note over A,B: shared out of band (QR / link)

    B->>S: JoinViaInvite(token)
    S->>S: gather_into_session(Alice, Bob)<br/>(global join lock)
    S->>DB: join_session for both<br/>(any other open row left)
    S-->>B: session_id
    Note over S: Change::Membership / Session<br/>→ every affected Sync stream
```

The invite token lives on the user, not the session — a stable personal
handle, replaced only when they remove a gym bro, so the one removed can't
come back by it. Everyone gathers into the *anchor's* session (the inviter, or whoever
sent a join request), creating one if they have none, so one host pulling in
several people forms one group. The joiner leaves any other session first.

Joining mid-workout attaches the in-progress workout to the session: the
phone records it on the account with a `SetWorkoutSession` event when the
stream reports the session (`recordSession`, wired in `app/lib/main.dart`).
That is what "trained with" on the summary reads.

## The session comes down the Sync stream

There is no polling. Each phone holds one `SyncService.Sync` stream open (see
[local-first.md](local-first.md#sync)), and on it the server sends:

- **The roster** (`Session`): who else is in the caller's session, with when
  each joined and ended — on connect and whenever it changes (someone joins,
  leaves or ends; a profile changes). Whole, and only when different.
- **Each partner's workout in the session, as events** (`PartnerEvents`).
  When a partner first appears — on connect, or when they join — and again
  when their `workout_id` is first set, that workout so far (`workout_events`:
  back from their newest event to its `WorkoutStarted`, from what the
  ledger holds of it, kept for partners while it is on show), marked `whole`; empty before they have one. Then each
  event of it as they record it: the stream watches every partner's account
  (`ServerDb::watch(Topic::User)`) and forwards only what concerns that one
  workout, so a member who ended still sends what comes late of it, and
  nothing of their next. Only workout facts go (`shared_with_partners`):
  never heart rate, templates, settings or history.

```mermaid
sequenceDiagram
    participant B as Bob's phone
    participant S as Server
    participant A as Alice's phone

    B->>S: Sync: events (a set done)
    S->>S: push_events → place, store
    S-->>B: Events (his set, placed)
    Note over S: Topic::User(Bob) told
    S-->>A: PartnerEvents (Bob, his set)
    A->>A: fold Bob's workout → his status
```

Per set, the server writes one event row and forwards it: no fold, no status,
nothing held but which stream watches whom. The phone keeps each partner's
events in memory (`Store::receive_partner`, never in the file), skips one it
already has, and asks the core for their status (`partner_status`);
`MultiplayerProvider` turns roster plus statuses into the participants the
screens show. The caller is never in their own roster: the app renders
itself from its own account.

"Who's up next" is computed client-side from the participants.

## Join requests

`RequestJoinPartner` asks someone you have trained with before
(`have_trained_together`) to train together; they see it on their stream and
answer with `RespondJoinRequest`. A request can be answered for two minutes
(`JOIN_REQUEST_TTL_MS`); the phone stops showing it then, and it is
deleted once answered. Requests live in memory only (`JoinRequests`,
`src/db/session.rs`): a restart drops at most a question someone asks again.

One person asks another at most once a half hour (`ASK_INTERVAL_MS`), and
never while their last ask is still waiting; an ask refused (a stranger)
doesn't count. Both are kept beside the requests, in memory.

An ask is also a push to each of the friend's phones (`push::join_requested`),
so it reaches someone whose app isn't open. Tapped, it opens a prompt
asking whether to join (its payload's `prompt`, below). Once it's answered,
from any phone or the in-app banner, or its two minutes run out unanswered,
the server sends their phones a silent message naming it (`dismiss`), and
the app takes the notification away; a notification the app shows itself
also times out on its own.

## Training partners

`session_members` rows are kept after a member leaves (deleted only with the
account): they record who trained together and back `GetTrainingPartners`
(the FRIENDS list, for one-tap re-pairing) and `have_trained_together`, and
the historical rosters of `GetSessionRosters`, which the phone keeps
(`session_roster`) so a past workout opens with them. A past workout shows
who you trained with, not what they did: their workouts stay in their own
accounts.

## A gym bro's page and the leaderboard

Your own page (your name in the menu, or your own id in the request) is a gym
bro's without what is between two people. The leaderboard ranks each person against their own past: their streaks,
how much huger they got and how much they yap, in percent. A gym bro's page
(`user_ids` in the request) has more: what they have put in, each main
lift's estimated max six months ago and now, their achievements, and what
the two of you do to each other. `GetGymBroStats` works it all out when
asked, for the caller's gym bros only (and the caller), from one reading of
each account (`schlift_core::gym_stats::Training`): the gym bro's numbers
from their account, which friends may read, and the caller's with them from
the caller's. The workouts together are found from `session_members`
(`ServerDb::trained_with`), each side's from its own rows. A lift's max is what each session of it
showed (`Walk::shown`), not what the planner goes on from, which a typo or a
weight set by hand moves for good. Nothing is
stored, achievements for training included: they are the training read again, so a
workout thrown away takes what it earned with it, and one earned before
there were any is there with its own date. Only workouts done in the app
count for them: an imported one's id says that it is one
(`import::is_imported`).

What isn't training comes from the server (`gym_stats::Known`): who was in
the same session, and the `moments` table (`src/db/moments.rs`), one row
for each release someone used, for the release notes opened, for each
change of emoji, for the first motivation sent, and for the first workout anyone finished on a release
(admins aside). An app says what was just done with `GetAchievementsWon`;
the server keeps it, and answers with what that won, which the app says
over whatever page is open (`app/lib/services/achievements_won.dart`).
Another achievement outside a workout is another `AppMoment`. A finished
workout's summary asks the same call which ones that workout won: this
phone's core at once, for those that are training alone, then the server. Hours and dates are on the
caller's clock too, so one for training at some hour can differ between
people in different timezones. A new one is a line in
`core/src/gym_stats/achievements.rs`, its words in `app/copy.yaml` and
`app/lib/logic/achievements.dart`, and a picture in
`app/lib/widgets/gym_bro/achievement_pictures.dart`; a test fails until it has all three.
Ones drafted before the owner wrote theirs are kept behind `DRAFTS`, which
nobody sees. Weeks
are Monday-first and months calendar months on the caller's clock
(`utc_offset_seconds`), so everyone on one leaderboard is counted by the
same weeks.

## Motivation

`Motivate` sends a gym bro who is training now (their workout under way,
touched in the last `SHOWN_FOR_MS`) a few words, at most 140 characters,
once every five minutes from one person to another (`MOTIVATIONS`, in the
server's memory; a gym bro's stats say how long is left, so the app doesn't
open the box before then). They are kept nowhere: they go to the friend's open Sync streams (`Change::Motivated`, a `Motivation`
message) and, like a join request, as a notification that isn't shown
while the app is open, which shows its own banner instead
(`MotivationOverlay`, over every page) with the sender's emoji bursting
out of it and dancing until they say thanks.

## Told when a friend starts

Each training partner has a bell (`SetFriendAlert`; a row in
`friend_alerts`, kind `started`, only for someone you've trained with).
It starts on, both ways, when two people become friends (`befriend_session`).
When a phone's `WorkoutStarted` is taken (`buffer_events` →
`push::events_taken`), everyone who rang that bell is sent a notification on
each of their phones, unless they're in a session with them right now or the
start is older than 15 minutes (a phone that was offline catching up).

The server sends straight to each platform's push service (`src/push`):
Apple's APNs over HTTP/2 with a token signed by the app's .p8 key, and
Google's FCM HTTP v1 API with a service account's OAuth token. Phones give
their token on each sign-in (`RegisterPushToken`, a row in `push_tokens`;
`lib/services/push_service.dart`, from `PushPlugin.swift` and
`push/Push.kt`) and take it back on sign-out. A token the service says is
gone is dropped. Android has to use Google's service: it is the one
connection a phone keeps open for every app; the app carries only the
messaging library, set up in code from `app/android/fcm.properties` (the
schlift Firebase project's public ids, one app id per package), no
Analytics, no google-services plugin. The keys are files only the
server has (`deploy/README.md`).

A new kind of notification is a `push::Notification` variant and what
decides to send it; a new platform is a `push::Channel`.

Every notification carries one versioned JSON payload (`src/push/mod.rs`
documents its fields): its group on the phone, when it is over, whether the
app shows it while open, a page to open or a prompt to ask when tapped
(each answer one of the app's actions: `respond_join_request`,
`join_invite`, `open`, `dismiss`), or, silent, the notifications to take
away. The app reads it (`PushPayload`, `lib/widgets/push_prompt.dart`) and
skips what it doesn't know, so a notification built from these needs no new
app; a new action does.

## Failure modes to know

- **A partner who goes offline stops updating** where they were, until they
  come back or go off show; there is no staleness marker.
- **Idle is noticed, not scheduled.** A member who has gone idle is written
  out the next time their phone connects, someone joins them, they join
  someone, or they push;
  until then the others' rosters still list them, and their phones show
  them off show.
- **`session_members` grows forever.** Its rows are the record of who trained
  together; only deleting an account removes them.
- **Changes are told in process.** A second backend instance would not hear
  the first one's changes.
