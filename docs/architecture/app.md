# Flutter App

`app/lib/` is a Provider-based Flutter app targeting iOS and Android, with
companion apps for Wear OS and Apple Watch. The account lives on the phone:
the Rust core runs inside the app (`app/native`) and answers every workout,
template, program and settings call locally. See [local-first.md](local-first.md).

## Layers

```mermaid
graph TD
    screens["screens/<br/>full-page UI, routing targets"]
    widgets["widgets/<br/>reusable UI components"]
    providers["providers/<br/>app state — ChangeNotifier"]
    services["services/<br/>the core doorway, sync, transport, platform"]
    logic["logic/<br/>display helpers, no widgets or platform I/O"]
    gen["gen/<br/>generated protobuf + flutter_rust_bridge — do not edit"]
    native["app/native (Rust)<br/>Store + core"]

    screens --> widgets
    screens --> providers
    widgets --> providers
    providers --> services
    providers --> logic
    services --> gen
    gen --> native
    logic --> gen

    style gen fill:#5a3d2d,color:#fff
```

The rules that matter:

- **No domain rules in Dart.** The plan (every lift's sets, reps, weight
  and reasons), the set state machine, summaries, volume, the home's
  suggestion and the exercises themselves (the program's) are the core's. A provider makes one call and shows the
  answer; Dart only words the reasons (`logic/plan_text.dart`) and the
  suggestion's reason, the rotation check's warnings and what a workout
  would add (`logic/rotation_text.dart`).
- **`logic/` has no widgets and no platform I/O.** It is display-side
  helpers only — plate maths for the bar picture, unit formatting, grouping
  sets into exercise blocks, profile colours, error wording — testable
  without a widget harness. Anything that plays sound, reads preferences or
  touches files is a service.

## The core on the phone

```mermaid
graph LR
    WP["WorkoutProvider<br/>SettingsProvider"] --> WS["WorkoutServiceWrapper"]
    WS -->|"CoreSource.ready"| LC["LocalCore<br/>(services/local_core.dart)"]
    LC -->|"call(method, bytes)"| N["app/native<br/>registry → Store"]
    N --> C["core::api::call"]
    N --> F[("account file<br/>accounts/&lt;user&gt;.sqlite")]
    AS["AccountSync"] -.->|"is the CoreSource"| WS
    LC -->|"writes stream"| AS
```

- `LocalCore` (`services/local_core.dart`) is the Dart doorway to the core:
  `call(method, request, parse)` sends proto bytes and parses the answer,
  plus `confirmed` / `outbox` / `receive` / `pendingCount` / `export` for
  sync and files. Errors
  come back as `CoreException` with a code (`invalid_argument`, `not_found`,
  `failed_precondition`, `storage`).
- `app/native` keeps open accounts in a registry keyed by an integer
  handle; `LocalCore` holds the handle. `LocalCore.memory` opens an
  in-memory account (the tutorial, tests).
- `WorkoutServiceWrapper` (`services/workout_service.dart`) is the app's
  typed API over a `CoreSource` — anything that can produce an open
  `LocalCore`. `AccountSync` is the signed-in user's source; `FixedCore`
  wraps one already open (the tutorial, tests).
- `AccountSync` (`services/account_sync.dart`) opens the signed-in user's
  file, restores it from the server on a fresh install, and holds the Sync
  stream. Its `session` and `joinRequests` are what the stream brought down.

The bindings are generated: after changing `app/native/src/api/`, run
`make bridge` (it writes
`app/lib/gen/native/` and `app/native/src/frb_generated.rs`). cargokit
(`app/rust_builder`) builds `app/native` into the app for each platform.

## Providers

Registered in `app/lib/main.dart`, which also wires the cross-provider callbacks.

| Provider | Owns | Notes |
|---|---|---|
| `AuthProvider` | User id, name, server session token, profile | `isLoggedIn`: an account is open on the phone. `hasServerSession`: the server knows this phone |
| `AccountSync` | The open account and the Sync stream | A `ChangeNotifier`; also the `CoreSource` |
| `WorkoutProvider` | The workout on screen, the home | A view over the core; no rules |
| `MultiplayerProvider` | Session, participants, join requests, invite token | Fed by `AccountSync`; makes the online-only calls |
| `SettingsProvider` | Weight unit, plate colours | Settings are part of the account |
| `SoundProvider` | Rest-timer sound preset | |

```mermaid
graph LR
    AP["AuthProvider"] -->|"userId"| AS["AccountSync<br/>signIn / signOut"]
    AP -->|"token"| GC["GrpcClient<br/>AuthInterceptor"]
    AS -->|"session"| MP["MultiplayerProvider"]
    AS -->|"session id → recordSession"| WP["WorkoutProvider"]
    AS -->|"onCaughtUp → reload"| WP
    AS -->|"onSessionRejected"| AP
    WP -->|"onWorkoutEnded"| NAV["CompletedWorkoutScreen"]
    WP --> SO["SoundProvider<br/>rest chime"]
    WP --> EA["EndAlerts<br/>a rest, a timed set, a timer ends"]
    EA --> NS["NotificationService<br/>booked with the phone"]
    WP --> WB["Wearable bridge"]
```

These callbacks are assigned in `main.dart` rather than injected, so providers
don't depend on each other's types. It keeps coupling loose but means the wiring
is invisible from the provider source — check `main.dart` when tracing a
cross-provider effect.

Opening the account and talking to the server are separate. When
`AuthProvider.userId` appears, `main.dart` opens the account
(`AccountSync.signIn`) and loads settings and the workout from it. When
`hasServerSession` becomes true, it redials the stream and starts
multiplayer. A lapsed server session (`onSessionRejected`) only clears the
token: the account stays open and usable, and `/login` is how you sign in
again to sync.

### WorkoutProvider

Each action is one core call (`StartWorkout`, `AppendWorkoutMutations` with
one mutation, `EndWorkout`, …) and the response is the new state. There is
no optimistic layer, no mutation queue and no copy of the reducer: the core
answers in-process, offline or not. The provider keeps the derived view
(exercise blocks), the rest timer and its sound, lifecycle observation,
heart-rate buffering (handed to the store as each batch arrives, recorded in the
account once the workout ends) and the wearable
snapshot. When a rest runs out it asks the core again rather than deriving
the next state itself. Nothing ticks once a second: a clock on screen is a
`SecondsBuilder` (`widgets/seconds_builder.dart`), which rebuilds when its
own shown second turns over, counted from its origin (unix ms).

## Transport

The server is for sync, auth, multiplayer, the profile, connected assistants and analytics:

```mermaid
graph LR
    prov["AccountSync, MultiplayerProvider,<br/>AuthProvider, PageTracker, ProgramScreen"] --> wrap["SyncServiceClient, MultiplayerServiceWrapper,<br/>UserServiceWrapper, AuthService, AssistantService"]
    wrap --> gc["GrpcClient"]
    gc --> ai["AuthInterceptor<br/>attaches bearer token"]
    gc --> li["LoggingInterceptor<br/>AppLogger"]
    ai --> ch["ClientChannel"]
    ch -->|"gRPC"| server["Backend"]
```

Every unary call has a deadline (`DeadlineInterceptor`, 15 s unless the
call names its own), so a server that doesn't answer ends in words and a
way to try again, never a spinner with no end. Signing in doesn't wait for
the profile. An account with nothing on this phone yet needs the server's
first answer: with none for 10 s, `AccountSync.outOfReach` puts the startup
error and its Retry on Home's page, and it is still dialled behind it.

Short reads (`retryReadAfterReconnect`) reset the channel and retry **once**
on a deadline or unavailable error; other errors propagate untouched
(`app/test/grpc_recovery_test.dart`). The Sync stream does its own
reconnecting: a heartbeat every 30 s, redial after 75 s of silence, backoff
to 10 s.

## Logs

`AppLogger` (`app/lib/services/app_logger.dart`) takes structured entries
(a level, a tag, a message and a map of fields) from anywhere in the app.
Each goes to the debugger at once and to `logs.sqlite` in the app's
support directory, one file per install beside the accounts, written by
the native core (`app/native/src/logs.rs`): in batches within a second,
a warning or error straight away, and everything waiting as the app goes
to the background. Warnings and errors are kept for good; debug and info
share a budget of 1 MB, the oldest dropped first. Until the file is open
(and in Dart tests, where it never is) the latest 2,000 entries are kept in
memory.

Settings → App Logs reads the file newest first, a page at a time as it
scrolls, by day: a level tab, a search over tags, messages and fields, and
a tap on a tag to see only it. Copy and share export every entry at the
level shown; share sends it gzipped (`schlift-logs.txt.gz`).

Warnings and errors, and every error nothing caught, are also sent to the
server, counted by tag, message and kind of error:
[`analytics.md`](analytics.md#what-fails-in-the-app). So a caught error is
logged with `warn` or `error`, never only `debugPrint`ed.

## Screens and routing

The routes are in `app/lib/app_router.dart`; `main.dart` makes the router as the
app starts.

```mermaid
graph TD
    boot["main.dart"] --> auth{"account open?"}
    auth -->|no| login["LoginScreen<br/>passkey, or open an account file"]
    auth -->|yes| perms{"permissions asked?"}
    perms -->|no| permissions["PermissionsScreen"]
    perms -->|yes| onb{"home.onboarded?"}
    onb -->|no| onboarding["OnboardingScreen"]
    onb -->|yes| shell["MainLayout"]

    shell --> home["HomeScreen<br/>each template's plan and length,<br/>readiness"]
    shell --> workout["WorkoutTab → WorkoutScreen"]
    shell --> history["HistoryScreen"]
    shell --> lifts["LiftsScreen<br/>every lift as a table row"]
    shell --> body["BodyScreen<br/>weight and measurements"]
    body -->|"Record new"| bodyRecord["BodyRecordScreen"]
    body -->|"a row"| bodyMeasure["BodyMeasureScreen<br/>its chart and readings"]
    shell --> settings["SettingsScreen"]
    settings -->|"a group"| settingsGroup["SettingsGroupScreen"]

    home -->|"Start"| workout
    workout -->|"End"| completed["CompletedWorkoutScreen"]
    settingsGroup --> plates["PlateColorsScreen"]
    settingsGroup --> data["YourDataScreen<br/>export, import"]
    settingsGroup --> passkeys["PasskeysScreen"]
    settings --> program["ProgramScreen<br/>the program, connected assistants"]
```

**One stack.** Inside `MainLayout` there is one page at the bottom: `/`
(`WorkoutTab`: home, or the live workout). It is the only page with the menu
button. Every other page (the menu's, Settings' sub-pages, the workout's Log
and Heart) is a `GoRoute` of the shell opened with `context.push`, so it sits
over the page that opened it, has a title bar with the theme's back arrow and
pops back to where it came from. No page builds its own back button or
reads the current path to decide how back behaves; only signing in or out
replaces the stack (`context.go`).

**The workout bar is under everything.** While a workout runs nothing
covers its bar (`WorkoutBottomBar`) but the side menu. It is not in the
shell: `WorkoutBarFrame` (`widgets/workout_bar/workout_bar_frame.dart`),
in `MaterialApp.router`'s `builder`, lays the router's navigator out above
it, so every route on every navigator (the root one too), dialog and
choice menu lays out in the space above the bar. The side menu is the one
thing over it: `AppMenuHost` (`main_layout.dart`) holds the drawer around
the frame, the menu button opens it through `AppMenuHost.maybeOf`, back
closes it (a child of the router's back button dispatcher), and its rows
open their pages from the app's navigator. The space above is told so:
no bottom inset (the bar keeps clear of the system's edge itself), and of
the keyboard, which rises over the bar, only what is above it. Being
beside the navigator, the bar opens its pages and dialogs from the app's
navigator (`pageContext`), and has its own overlay and Material. The
tutorial puts a frame of its own around its sandbox app.

`OnboardingScreen` is six steps (marker, unit, which body looks most like
you, optional bodyweight for calories, a bot to write the program,
templates) ending in `CompleteOnboarding`. The body picked, from F (0)
to M (1) on a slider, is saved as it is let go as the account's body
setting (`BodyFigureConfig.mix`). The app sends the unit and the chosen
library ids; the core records copies of the chosen library workouts, which
join the program when it has none yet. A lift never done calibrates from
its starting weight: an imported one, else the program's
`calibration.typical_start_lb`, as far between M's and F's as the body is. An
account counts as onboarded once it has onboarded, or has any templates
or workouts (`GetHomeResponse.onboarded`). Until setup ends its page and
answers are a draft in device storage (`services/onboarding_draft.dart`),
kept at each page and as the app is covered or left: closed part way, the
app opens on the same page, also when a bot's workouts arrived meanwhile.
Once setup was finished on any phone, or anything trained or imported
(`GetHomeResponse.setup_done`), a draft is dropped, and a setup page still
open closes.

### Pages open whole

A page that shows something read never opens empty. Its opener reads
first and opens the page with it (`openLoaded` in
`app/lib/screens/open_loaded.dart`: the route's `extra`, the page's
`loaded`), so the first frame is the finished page, not a spinner that
fills in. What the phone holds answers in a few ms (the core on a
289-workout account: 10–30 ms), so the tap waits that long, not the page.
The page still reads for itself when opened without it, and again when the
account changes. A programme editor's opener reads the document
(`documentForEditor`).

What only the server or another device knows (passkeys, assistants)
can't be read in a few ms: the page opens on what
was last read and has it again when the answer comes.

To find a page that breaks this, look for the cause, not the spinner: an
`initState` that starts an async read, and a `FutureBuilder` or
`StreamBuilder` without `initialData`.

### Exercises

The app has no list of exercises: they are the program's, by key.
`ExerciseCatalog` (`logic/exercises.dart`) is filled from the core's
`ListExercises` each time Home is read (`WorkoutServiceWrapper.getHome`,
so it follows a program set from anywhere), and learns any lift a workout
response or a session partner's status names (`exercises`, the lifts as
the program that workout was planned under defines them). A key nothing
names is shown made readable (`zercher_squat` → "Zercher Squat"). The
picker's body-part filters come from the regions of the muscles each
lift trains (its `weights`, by the program's muscle keys). A lift's guide,
its rep animated (`widgets/lift_guide.dart`, `assets/guides/<key>/`, with
the women's body where `guide_f.webp` is and the account chose it), is
keyed by the same string; a lift without one shows none.

### Plans on screen

Every screen shows the core's decisions, never its own numbers:

| Screen | Shows | From |
|---|---|---|
| Home | Next workout: when it's due as a day (Due now, Tomorrow, Thu, a date; never a time), the workout, and this week Monday to Sunday with the days trained and the next ones due marked; its arrow opens Schedule. Then the rotation's chips (☆ on the suggestion) and Other, a page of the saved workouts and the Blank workout; under the suggested template's name, why (its rested muscles behind, what is still recovering, or that every workout opens on something recovering); the workout's estimated length — or, when a lift in it is never done, the calibration line in its place; each template's lifts as sets × reps @ weight with the reason (the plan against last time: "Down to 107.5 kg: 4 sets today, 3 last time.") | `GetHome`: `suggestion_reason` (`due_at_ms`), `upcoming`, `recent_started_at_ms`, `template_plans` |
| Schedule | why the next workout, the next week's workouts each with its day, and the muscles' week (sets against targets, recovery) | `GetHome`: `suggestion_reason`, `upcoming`, `volume`, `recovery` |
| Your workouts (`template_library_sheet.dart`) | one `ReorderableListView`: the favourites (the program's rotation, which the app picks the next workout from), then The rest, greyed. Each row a drag handle, the name with its lifts, and a bin; a drag reorders or moves a workout across, a tap opens the editor. One button adds: a new one, one from the library, or a ready-made plan as the favourites | `GetHome`; `ListTemplateLibrary` (`plans`); `ApplyLibraryPlan`; `ReorderTemplates(rotation_count)`; `AddLibraryTemplates(in_rotation)`; `DeleteTemplate` |
| Template editor | a page: the name and the lifts, a line down the side joining those in a superset, which are made by ticking lifts right there; no plans, so it opens whole. Adding lifts is the picker page a live workout uses. Saved as an edit to the program's workouts | `SaveTemplate` |
| Template editor | each lift's next plan, the list on screen planned as one workout (so a saved template reads as Home's card does); the page that sets or removes an override | `GetTemplatePlan(exercises)`, `SetOverride` |
| Live workout, watch | the set's weight and reps; the lift's reason when it comes up; weight changes | the workout's `exercise_logs` |
| Workout summary | per lift: what was planned and why, the changes, the max after | the log, the walk |
| Progress, exercise detail | the program's description of the lift when it has one (the only guide for a lift a program adds), then the estimated max over time beside the heaviest set each session | `GetExerciseProgress`; the catalog's `description` |
| Settings → Program | the program that plans: its name, who set it (you in the app, Schlift, or an assistant by name) and when, its note; the earlier programs; "Back to the built-in rules" (confirmed); the connected assistants, each with when it was last used and Revoke, or a line when the server is out of reach. Any program row opens it: who set it and why, its document (selectable, Copy), and for an earlier one "Go back to these rules" (confirmed), which takes its rules and keeps today's workouts | `GetProgram`, `GetProgramVersion`, `ResetProgram(to)` (the core); `AssistantService.ListAssistants` / `RevokeAssistant` (the server) |
| Waiting changes | what a friend or an assistant (theirs or the person's own) sent: a line a sender on Home opening their page, and a card each (`widgets/change_card.dart`) there, on the Program screen, on setup's bot step and in the workout's bottom bar. The card is one widget for all of them: its title by kind, who it's from, a row a thing (`logic/change_rows.dart`), Deny and Accept; one that can't be made any more says why, with Dismiss | `GetChanges`, `AnswerChange` (the core) |

The weight page during a workout changes this workout only
(`AdjustExerciseWeight`); a lasting change is an override, made in the
template editor.

Settings → Your data (`YourDataScreen`) has both ways a copy moves: Export
shares the account file whole, gzipped (`schlift-<name>-<day>.sqlite.gz`),
and Import a file adds to this phone's copy whatever an export of the same
account (gzipped or not) has that it lacks, removing nothing. Another
account's export is asked about first, then adds its training: its finished
workouts with their heart rate, the lifts they need, body weight and
measurements, recorded here as this account's own (`Call::import_account`).
Its events are never replayed, as its programme and settings would take this
account's place. Each shows what it's doing while it does it. On the login screen, "Open an account file" opens an export with
no server at all; signing in later lets it sync again (see
[auth.md](auth.md#the-account-and-the-server-session)).

## Health and sensors

### Permissions: one screen, once

Right after sign-in, once per install, the router shows `PermissionsScreen`
(`/permissions`, before onboarding). Its one button runs
`PermissionsService.requestAll()`, which asks for everything the phone app
uses, one system UI after the other:

| | iOS | Android |
|---|---|---|
| 1. Notifications | Alert + sound alert | `POST_NOTIFICATIONS` dialog (13+) |
| 2. Health | One HealthKit sheet, every type | One Health Connect screen, every type |
| 3. Exact alarms | n/a | "Alarms & reminders" settings page (14+, skipped when already held) |

Neither OS can merge these into a single dialog; one tap runs them back to
back. Whatever the user declines stays declined until they change it in system
settings: nothing else in the app prompts. `NotificationService.init()` asks
for nothing, every Health read and write just attempts the operation, and the
Apple Watch shares the phone's HealthKit grant. The Wear OS app asks for its
own sensor permissions on the watch, because they belong to that device.

`HealthService.requestWorkoutHealthPermissions()` is the single Health
request, for the full union of types.

On iPhone it asks to read heart rate as well as write it. The phone never
does, but the Apple Watch app's live heart rate is a HealthKit read under this
grant, and HealthKit gives nothing, silently, without it. Versions 1.0.2 to
26.52.6 left it out: an install they set up is shown `PermissionsScreen` once
more (`HealthService.heartRateNeverAsked`).

> Do not add a second `requestAuthorization` path, or any other prompt outside
> `PermissionsService`. iOS shows the permission sheet once per permission
> set; a second partial request produces a sheet the user has no reason to
> expect and can silently fail. iOS also hides read status (`hasPermissions`
> is null for reads), so reads treat null as "try it" and get nothing back
> when declined.

### Saving a finished workout

Ending a workout writes it into Health in one native call (Android
`health/HealthWorkout.kt`, iOS `HealthWorkoutPlugin.swift`). It is owed
before its end is even recorded: `HealthSaves`
(`lib/services/health_saves.dart`) keeps the workouts this phone still owes
Health in device storage, per account, and `WorkoutProvider` tries them
again each time the account opens and the app comes back on screen, until
the write lands (one not yet ended waits, untried). Each try builds the
write from the workout as the account records it (its times, its lifts, the
heart rate saved with it) and the body weight it ended with, so a retry
writes what the first would have; the records carry the workout's id
(Health Connect `clientRecordId`, HealthKit sync identifier), so a retry of
a write that did land adds no copy. A write Health refuses (declined, no
Health, a workout it can't hold) is dropped with a log; one that fails is
given up on after ten tries.
A write not answered within a minute has failed: the answer can be lost if
the app is paused mid-write, and the writes after it wait their turn. Only
the workout that just ended is spoken of on screen; one written later goes
in quietly.

The heart rate it writes is the store's (`app/native/src/store/heart_rate.rs`): the
watch's batches are appended there as each arrives (the bridge acks a batch
once Dart has it, so nothing waits in memory), gathered until the end and
then recorded as one `HeartRateRecorded`, and kept apart from the account
in `workout_heart_rate`, which the account whole the server sends never
touches. `ServerFill` (`services/server_fill.dart`) fills in what the server
holds that the phone doesn't keep: heart rate, and session rosters.

Calorie estimation uses a MET-based formula (`_strengthTrainingMet = 3.5`) with a
flat `_fallbackKcalPerMin = 5.0` when body weight is unknown. The body weight is
`BodyProvider`'s: the account's latest reading, Health's taken when it is
newer (on opening the account, signing in and each workout's start). Derivation is in
[`docs/calorie_maths.md`](../calorie_maths.md).

## Theming

Every colour, font, text size, weight and radius comes from one `ThemeSpec`
(`lib/theme/theme_spec.dart`), and the app's values are in
`lib/theme/schlift_spec.dart`: warm grey, signal orange, DM Sans and DM
Mono, the stacked SCH/LIFT wordmark (`Wordmark`), Phosphor icons
(`AppIcons`, `lib/theme/app_icons.dart`), a little rounding on every box,
sections square and edge to edge.

```mermaid
flowchart LR
  P[schlift_spec.dart<br/>the values] --> B[AppTheme.build]
  B --> T[ThemeData<br/>+ the spec as an extension]
  T --> W[widgets:<br/>Theme.of / context.tokens]
```

`AppTheme.build` maps the spec onto Material's components and attaches the
spec as a `ThemeExtension`, so widgets read `context.tokens`:

| Token | For |
|---|---|
| `tokens.size.caption` … `tokens.size.giant` | Every text size (a 12-step scale; nothing under 12pt) |
| `tokens.weight.regular/medium/bold/heavy` | Every font weight |
| `tokens.resting`, `tokens.primary`, … | Colours beyond the colour scheme |
| `tokens.brXs` … `tokens.brXl` / `tokens.radiusXs` … `tokens.radiusXl` | Corners (a five-step scale) |
| `tokens.mono(style)` / `tokens.wordmark(style)` | Counting numbers; the SCHLIFT wordmark |
| `tokens.label()` | A figure's label: small, bold, quiet |

**Type rules.** Words are always DM Sans: text, headings, labels, buttons.
DM Mono is for figures only (a weight, a count, a clock, a code) through
`tokens.mono`; it stops at medium, so `tokens.mono` draws a figure asked
for bolder at medium (`monoHeaviest`) rather than a faked bold. Every
weight, rep count, sets × reps, plate count, max, volume and clock is a
figure. A line of words with figures in it ("Today · 175 lb × 5", a row's
subtitle) is drawn with `Text.rich(tokens.figuresIn(text, style))`, which
puts each figure in mono and leaves the words alone; a sentence that only
mentions a number ("Weight down to 175 lb") stays in words. The
wordmark is Space Mono, the logo's face. Nothing is written in capitals
except the wordmark, and no widget sets `letterSpacing`. `heavy` and `bold`
are the same weight (DM Sans's bold).

**Plain pages.** A page is a title and lines (`FlatRow`, `flat.dart`), a
hairline between them. Where a page needs a heading it is `FlatHeading`,
plain bold text, never a filled bar. Something with a value to set is one
line saying what it is now, and a tap changes it: one of a few is a
`Choice` (below); a number is a `NumberLine`
(`widgets/common/number_line.dart`), a slider and a box to type in set on
the line itself, kept once it settles (a range too wide to slide through
is the box alone); anything else opens a page to change it (`askText`,
`editRows` for a few together).

**No bottom sheets.** On an iPhone a tall sheet can't be pulled away: a
pull down from its top opens Control Center. Anything that would have been
one is a page pushed over the one it's opened from (`pushPage` and
`FlatPage` in `flat.dart`; `pushWorkoutPage` mid-workout, on the
tutorial's sandbox provider when the tutorial opened it), with
the app bar's back arrow, Android's back and iOS's swipe back.

**Choices** (`widgets/common/choice.dart`) are one of a few picked. Two or
three short options with nothing more to say are a toggle on the row
itself; the rest open a menu anchored under the row tapped, which always
lands whole on screen (under it, else over it, else on the side with more
room, scrolling). `Choice` and `ChoiceLine` decide which, so how a choice
looks lives in that one file. Long pickers (exercises, workouts, import
mapping) are pages.

**Another palette** is `ThemeSpec.copyWith` of the spec with other colours:
whether it is light or dark follows from its background, and `inkOn` picks
the text that reads on a fill. What is drawn for a light ground whatever the
theme (stickers, plates) sits in `InLight`.

> Never hard-code a colour, font family, text size, weight or radius in a
> widget; if a token is missing, add it to `ThemeSpec`. Code without a
> `BuildContext` takes the colours or the spec as a parameter; native UI
> with no widget tree (Fluttertoast) reads `schliftSpec` directly. Data
> colours a user picks (plate and profile colours) are the exception.

Fonts come from Google Fonts and are bundled in `assets/google_fonts/`
(DM Sans, DM Mono and Space Mono, static weights with their OFL
licences; the files google_fonts would fetch, the same hashes), so they work offline and in tests. A new family needs its files
bundled the same way.

## Component layout

Screens with real surface area are folders, one component per file, all public:

```
screens/home/          home_screen, template_card, volume_card, template_editor, template_library_sheet
screens/onboarding/    onboarding_screen + steps/ (one file per step)
                       + widgets/ (selection cards, profile marker)
screens/workout/       workout_screen, section_workout, exercise_section,
                       set_circle, live_set_circle, workout_panels,
                       workout_clock_page (the Time page), workout_breakdown,
                       timer_row, fullscreen_timer
share/                 share_screen, share_stickers (the Sticker widget),
                       sticker_* (what they share), *_stickers (a family each)
widgets/workout_bar/   workout_bottom_bar, workout_focus
widgets/heart_rate/    heart_rate_chart, models (zones/viewport — pure),
                       zone_summary, legend
widgets/dialogs/       end-workout, participant workout,
                       template update, weight adjust, workout page
widgets/common/        flat, choice, number_line, horizontal_shaker, primary_button,
                       weight_selector — generic, screen-agnostic
```

The rule of thumb: a widget goes in `widgets/common/` only when nothing about
it is specific to one screen; otherwise it lives with its screen.

## Testing

- `test/providers/` — `WorkoutProvider` and auth startup against the
  **real core**: `test/support/provider_harness.dart` loads the host build
  of `app/native` (`target/debug/libschlift_native.so`) and opens an
  in-memory account. Build it first: `make test-app` does
  `cargo build -p schlift_native` then `flutter test`.
- `test/logic/` — the display helpers: plate calculator, weight units,
  exercise blocks, plan wording, rotation text, session state, utils.
- `test/screenshots/` — real screens at phone size; see
  [`docs/testing/app-harness.md`](../testing/app-harness.md).
- `test/grpc_recovery_test.dart` — channel reset/retry behaviour.

The rules themselves are tested in Rust; see [testing.md](testing.md).

```bash
make test-app
cd app && flutter analyze
```

## Alerts for what ends

A rest, a timed set and a Time page timer all go through `EndAlerts`
(`services/end_alerts.dart`). On screen the app gives the cue and nothing is
booked; off screen the alert is booked with the phone, which rings even if the
app has been closed. `NotificationService.book` books those and the reminders.
If the phone won't book to the second (Android's exact alarms are off), it may
ring minutes late, so an app still running has the alert shown on time instead.

On Android a booked notification shows only through the plugin's receiver,
declared in our manifest. `BookedAgainReceiver` books them again after a
restart or an update, leaving out what is more than a minute overdue.

## Notification sounds

The rest-over sounds are real recordings (Pixabay, no attribution needed;
`app/assets/sounds/SOURCES.md` lists each), one WAV per preset in
`app/assets/sounds/sound_<id>.wav`, mono 44.1 kHz, at most five seconds,
loudness-normalised. The picker's list and names come from `sounds:` in
`app/copy.yaml`; the first entry is the default, and an id stored by an
older install that no longer exists falls back to it. Previews play the
Flutter asset with just_audio. The OS notification systems can't read
Flutter assets, so `make sounds` (`scripts/sync_sounds.py`) mirrors the
files into `android/app/src/main/res/raw/` and `ios/Runner/sounds/` and
rewrites the Xcode project entries; CI fails if the mirrors are stale or
the YAML and the files disagree. To add a sound: drop the WAV in
`assets/sounds`, list it in `copy.yaml`, run `make copy sounds`.

## Copy in YAML

User-facing text goes in `app/copy.yaml`, one key per string, grouped by
screen. `make copy` runs `scripts/gen_copy.py`, which generates `app/lib/gen/copy.dart`: one
`const copy = Copy(...)` tree of classes with a field per key, so a string
the code uses but the YAML lost is a compile error, and a stale generated
file fails CI (`gen_copy.py --check` in the tests workflow). What belongs in
it is anything that could have a voice, down to a button's one word; facts
(months, body parts, units) stay in the code. `scripts/check_app_text.py`
catches the clear cases.

The watch apps' own words are its `watch` section, which `make copy` writes
into both instead of the phone's: `WearCopy` (`WearCopy.kt`) and `WatchCopy`
(`WatchCopy.swift`). Most of what a watch shows comes from the phone already
worded.

No error reaches the screen in the server's, the core's or the platform's
words: each goes through `sayError` (`logic/say_error.dart`), which answers
only from `copy.yaml` and logs the original. Where the cause matters the
server names it (`refused` in `src/server/support.rs`, the `x-reason`
trailer); a reason the app doesn't know falls back to the status code's
words. Lists of maps
(the tutorial's `pages`) become a list of a generated item class.

The tutorial's pages are driven entirely by its YAML list. Rename nothing in
the YAML; reword anything.

The workout page has a walkthrough of its own
(`screens/workout_tutorial_screen.dart`), shown the first time an
account opens a workout on a device (`TutorialSeen`, as home's is) and again
from Settings. It is the real page and bar on a pretend
workout (`tutorial/workout_tutorial_account.dart`), and most of its steps wait
for the real thing to be done: the set tapped, the clock opened, the note
submitted. Its order and what each step points at (a `TutorialTarget`) are in
the code; its words are `workout_tutorial` in the YAML. `SandboxPages` around
it keeps its pages on a navigator of its own rather than the router, and
anything of the person's real workout or phone out of it; a sandbox
`WorkoutProvider` has its own timers for the same reason.

