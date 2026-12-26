# Wearable Companions

Wear OS and Apple Watch apps act as a remote control and heart-rate sensor. They
**never talk to the backend** — everything goes through the phone, which
answers from the account it holds (see [local-first.md](local-first.md)), so
the watch works with no network as long as the phone is in reach.

## Topology

```mermaid
graph LR
    subgraph watch["Watch"]
        ui["Watch UI<br/>renders WearWorkoutSnapshot"]
        hr["Heart rate sensor"]
        outbox["Sensor batch outbox<br/>durable, dedup by batch_id"]
    end

    subgraph phone["Phone"]
        bridge["WearableBridgeService"]
        coord["WearableSyncCoordinator"]
        wp["WorkoutProvider"]
    end

    core["core on the phone<br/>(app/native)"]

    ui -->|"WearIntent"| bridge
    hr --> outbox -->|"WearSensorBatch"| bridge
    bridge -->|"WearSensorBatchAck"| outbox
    coord -->|"WearWorkoutSnapshot"| ui
    bridge <--> coord
    coord <--> wp
    wp --> core
```

The phone is authoritative. The watch holds no workout state of its own — it
renders whatever snapshot it was last given and sends intents back.

## Transport

One abstract interface, two platform implementations:

| Platform | Transport | Native code |
|---|---|---|
| Wear OS | Data Layer API | `app/android/app/src/main/kotlin/.../wearbridge/`, `app/android/wear/` |
| watchOS | `WatchConnectivity` | `app/ios/Runner/WearBridge/`, `app/ios/SchliftWatch/` |

`WearableBridgeService` (`app/lib/services/wearable_bridge_service.dart`) is the
Dart-side abstraction; `PlatformWearableBridgeService` implements it over one
`MethodChannel` plus two `EventChannel`s (intents, sensor batches).
`NoopWearableBridgeService` is used where no watch exists, so the rest of the app
never branches on platform.

Payloads are protobuf messages from `proto/workout/v1/wearable.proto`, so the
same contract is generated for Dart, Kotlin and Swift.

## Snapshot: phone → watch

`WearWorkoutSnapshot` is a fully-rendered view model, not raw domain state:

```mermaid
graph TD
    snap["WearWorkoutSnapshot"]
    snap --> ids["workout_id, emitted_at_ms, state"]
    snap --> times["workout_started_at_ms, rest_until_ms<br/>(the rest's end, kept through yapping),<br/>lifting_started_at_ms, lifting_target_seconds"]
    snap --> you["you_card: WearStatusCard"]
    snap --> acts["actions: [WearAction]"]
    snap --> comp["completion_summary (optional)"]
    snap --> circles["circles: [WearSetCircle]<br/>(the exercise in hand's sets)"]
    snap --> more["last_set_ended_at_ms, up_next_text,<br/>ambient_copy"]
```

A `WearStatusCard` carries `state_label`, `exercise_name`, `set_line`
("Set 2 of 3"), `weight_text` / `unit_text` / `reps_text` (the set in the
user's unit; the watch never formats a weight) and the plates for the
weight (`plates`, `plates_text`) — strings the watch prints directly. The
timers and the workout's length are not sent as text: the watch counts
them from the snapshot's times. Each
`WearSetCircle` is a set as the phone's circle draws it: its number and its
state (pending, next, lifting, full, short, zero, skipped). A `WearAction`
carries its own `label` and `set_id`.

A tap shows at once. The snapshot's `after_tap` says what tapping the set in
hand leads to (Start: lifting; Done: its circle filled and how long the rest
is), and the watch draws that from the tap's moment until the phone's own
picture answers it: one whose `last_intent_id` is the tap's. With no answer
the face goes back, with a buzz, after 15 s (going back sooner drew the old
face and then, the answer in, the new one again); on Wear OS at once if the tap
couldn't be sent. With nothing shown ahead, the buttons wait 2 s. An Apple Watch's taps are queued out of reach, so its face
stays while one still waits to go. The phone's answer to a later tap counts too:
taps are taken in order. The phone leaves `after_tap` out when
it can't say before the tap (a set that asks how it went, one on an interval,
the last); the core works the rest out (`rest_if_done_ms`), so no rule is
written on the watch. A tap also carries the circle as it was seen
(`seen_state`, `seen_text`), and the phone ignores one on a set that has moved
on since: a late tap never takes a rep off a set just done.

A set just done is held on the face it was done on until its window for reps is
over (1.25 s, the ring), whatever comes meanwhile, on both watches: the face
changes once, not twice. A question or a set started ends it at once.

This keeps watch logic minimal and means UI changes usually need no watch
release. The cost is that snapshots are chunky and must be republished on every
state change. `WearableSyncCoordinator._publishSnapshot({force})` rebuilds via
`WearableSnapshotBuilder` whenever the workout changes.

Timers are sent as **moments** in unix ms on the phone's clock
(`rest_until_ms`, `lifting_started_at_ms`, `workout_started_at_ms`), not
durations, so the watch counts them on its estimate of the phone's clock
(below) without drifting as messages are delayed. There is no 1 Hz tick:
each readout redraws when its own displayed second flips, counted from its
own origin (a count-up from its start, a countdown from its end). When the
countdown reaches zero the watch flips to yapping on its own (pink,
counting up from `rest_until_ms`, labelled with the snapshot's
`yapping_label`) until the next snapshot arrives.

The watch has one face for every live state: the phone's status box stacked
for the wrist. From the top: the exercise's set circles, the status band
(stage, UP NEXT! when you lift next in a session, its timer; the rest drains
the band from `last_set_ended_at_ms` to `rest_until_ms`), the exercise and set, the
weight (tap for the plates) × the reps in the set's circle, then workout
length and the time, and heart rate (under them on Wear OS, in the narrow foot
of a round face; beside them on the Apple Watch). A tap on any circle is a `TapSetIntent`: the
phone does what a tap on its own circle does (start, done, a rep off, undone),
so the watch knows no workout rules. The rep circle taps the set in hand.
The first set of an exercise never done (`first_time`, until it is started)
waits on the phone, which asks for your weight or tests you: the band shows
the state as usual, the weight row shows `first_time_text` ("Open phone!")
in place of weight × reps, and nothing on the face taps a set. Once the
phone starts the set, the face is the usual one again. A set that asks how
it went (a ramp set done in full, or a lift's last set with an effort
target) puts the phone banner's question on the watch too: the snapshot's
`question` (its title, Easy and Hard in the phone's words, and the reps
logged as a one-less button) is a screen of buttons that answer with
`AnswerQuestionIntent`, and a skip that puts it away on the watch. While it
asks, the status card is the asked set's (its lift, circles and reps), not
the set up next's: on a first workout the next set is often a new lift's
first, and its "Open phone!" would hide Easy and Hard. Nothing on the watch
starts a first-time set (the snapshot offers no Start for it), and Wear OS
puts a question's answers in the weight row even over a first-time card. A rep off
leaves only the reps button, for 1.25 seconds from the last tap. Answered
with Easy or Hard, that window over, or the next set started, it's gone.
Done (on `ALL_DONE`, with `END_WORKOUT`) and Idle (no snapshot, or on Wear OS
an ended one: "Start a workout on your phone") are their own screens. Hardware keys (the crown) never act on the face.

Always-on draws the same face dimmed: grey lines and text on black, the sets'
circles in their colours, and the band as an outline and words in its colour.
Google asks an always-on app to keep 85% of the screen black: a filled band
broke that (up to 21% average light), the outline doesn't (at most 14.3%, on a
last set with large text). It is redrawn once a minute, so its timers
show their minutes and no seconds (`27:--`, or `<1`), and as each comes to another
minute (`msToNextMinute`), by an alarm, since a wait stops while the watch
sleeps.

Wear OS keeps to Google's quality rules for watch apps, which Play reviews
([wear-app-quality](https://developer.android.com/docs/quality-guidelines/wear-app-quality)),
so its face differs from the Apple Watch's, which shares its colours (black
behind, `WearPalette` and `WatchPalette` alike) but not its sizes: a target is
at least 48dp, and text is at least 12sp (10sp for the bottom line) and grows with the
watch's text size, the clock or the drawn bar giving way when there is no
room. Two things are narrower than 48dp on purpose: the set circles, four of
which show at once, close together, and the rest scroll; and the question's
answers, which sit in the weight row. The rows are worked out from the face
(`FaceRows`): the circles as high and the bottom two lines as low as they
clear the rim, their text as big as leaves the rows between their room. Permissions are asked for once each time the app is opened, never on a
resume: a refusal for good comes straight back, and asking again would loop.
Check a change to it on a 192dp and a 227dp round emulator, at text size 1.0
and 1.24.

Wear OS draws it in `WearScreens.kt` (`FaceScreen`); watchOS in
`FaceScreen.swift` and `ContentView+WorkoutComplete.swift`.

### Old snapshots

Only the latest snapshot means anything, so none is ever queued. The iPhone
sends one live while the watch is in reach, and the next only once that one is
there, with only the latest waiting (`WatchBridgeManager+Exchange.swift`). With
the watch out of reach, or the live one lost, the latest is set as the
application context, of which iOS keeps only the latest. The queue
(`transferUserInfo`) delivers everything, in order, so it is only for what must
all arrive with the watch out of reach: taps, the last heart rate and the end
command.

The Apple Watch keeps to the Wear OS app's pattern: the latest snapshot only, one send
at a time, heart rate every 10 s lit and 30 s dimmed and not sent again while its ack may
be on the way. Its acks come as replies, not messages of their own, as iOS can refuse the
phone's messages but not its replies. It has one ask on its way at a time
(`PhoneConnector+Exchange.swift`). The ask carries the heart rate and log lines the
phone hasn't got, and the answer brings the snapshot and the ids of the heart rate
taken. All messages share one line over Bluetooth: until 26.52.10 each unacked batch
was queued again with every snapshot, each with an ack of its own, and the line was
so full that a snapshot reached the watch over a minute late.

The link can still stall, and what waited then comes in turn (iOS delivers contexts
that way too, once they are on their way). So while a workout is on its face and the
phone is in reach, an Apple Watch doesn't draw a pushed snapshot more than 8 s old: it
asks for the one of now, and draws the late one only if no answer comes in 5 s. A phone
whose live snapshot isn't there in 6 s puts nothing behind it. An end is never held, and is
always left as the context too, for a watch app started again out of reach.

Two ways can still cross, so a watch passes over any snapshot emitted before
the one it has, whichever workout it is of, unless the one it
has is from ahead of the watch's own clock (the phone's was wrong, and put
right). The queued end command names its workout, and a watch on another by then
leaves that one's session alone; so does one whose app the phone has launched
since for the next workout, which the watch hasn't been shown yet.

On Android snapshots go as messages, one at a time, only the latest waiting. A
message that can't go is lost, so the snapshot is then also put as a data item,
and so is one that says the workout is over: the Data Layer brings it when the
watch is in reach, though the phone's app be gone.

### The Apple Watch's session

One `HKWorkoutSession` at a time (`WorkoutSessionManager.swift`). HealthKit takes
a moment to end one and answers late, on its own threads: each answer is taken on
the main thread and only if it is about the session held now, and a workout begun
while the last one's session ends gets its own when that one has gone. A workout
that is over (`endedWorkoutID`, kept through a launch) is never started again, and
an answer saying so stops a session still running.

### An iPhone started by its watch

iOS starts the phone's app off screen for a tap. `WatchBridgeManager` listens from
`didFinishLaunching`, keeps taps through a launch until Dart takes them, and says
heart rate has arrived only once Dart has it, again with each answer. No page is
drawn there, so nothing the watch waits for may wait for a frame: the coordinator
starts at once, and ending a workout doesn't wait for its summary to slide in.

iOS refuses every push, context and queue too, while it believes the watch app
isn't installed, which it can get wrong. The watch's own asks are still
answered, so a watch asks for a tap's answer that hasn't come after 1,
2.5, 5 and 9 s, and a watch heard in the last week counts as installed.

### The watch's log in a problem report

An Apple Watch notes what it heard, by which way and how old, what it made of
it, and each tap sent (`WatchLog.swift`). The lines go with its asks for a
snapshot, every 10 s of a workout; the phone keeps the latest 600 with its own
sends beside them, and what iOS says of the watch, in a file
(`WatchBridgeManager+Log.swift`). A problem report carries them after the app's
log.

## Intents: watch → phone

```mermaid
sequenceDiagram
    participant W as Watch
    participant B as Bridge
    participant C as WearableSyncCoordinator
    participant P as WorkoutProvider
    participant K as core (on the phone)

    W->>B: WearIntent{intent_id, oneof}
    B->>C: intentStream
    alt workout matches and app ready
        C->>P: _executeIntent → StartSet / CompleteSet / …
        P->>K: one core call (an event)
        P->>C: state changed
        C->>W: new snapshot
    else not ready
        C->>C: queue as pending
        Note over C: _replayPendingIntents() on next<br/>workout change
    end
```

Intent types: `TapSetIntent` (a tap on a set's circle), `StartSetIntent`
and `CompleteSetIntent` (the rep circle when no circle is in hand),
`AnswerQuestionIntent`, `EndWorkoutIntent`.

Every intent carries a client-generated `intent_id` for dedupe, because the
platform transports can deliver more than once. `TapSetIntent.at_ms`,
`StartSetIntent.started_at_ms`, `CompleteSetIntent.completed_at_ms` and
`EndWorkoutIntent.ended_at_ms` carry **the time of the tap**, taken in the
tap handler on the phone's clock, so a delayed delivery records when you
actually started or finished, not when the message arrived.

Intents arriving while the phone app isn't ready are queued and replayed rather
than dropped. They are done one at a time, in the order they came, since what a
tap on a circle does depends on the one before it.

### A set done at a pace

While one is lifted the snapshot carries `lifting_rep_ms` with its count-in,
target and whether it is open-ended (as does `after_tap`). The watch counts and
buzzes it by itself (`PaceCues` on each) and sends `CueingIntent` as it
begins and every ten seconds after, so the phone ticks but doesn't buzz. The
phone gives no answer to one, and buzzes again itself 45 s after the last. A
watch buzzes only while the system is sure to let it run on: its workout service
or session is running, or it is on screen. The end of a timed or a paced set
uses the rest-end buzz and its timer. Wear OS holds one wakelock from tick to
tick; Apple Watch uses a strict dispatch timer inside the workout session.

## Heart rate

```mermaid
sequenceDiagram
    participant HR as Sensor
    participant O as Outbox (watch)
    participant P as Phone
    participant K as core (on the phone)

    HR->>O: samples
    O->>O: batch, persist to disk
    loop until acked
        O->>P: WearSensorBatch{batch_id, heart_rate}
        P->>O: WearSensorBatchAck{batch_id}
        O->>O: drop batch
    end
    P->>P: dedupe by batch_id and timestamp, buffer
    P->>K: AppendWorkoutHeartRate (each batch as it arrives): gathered
    K->>K: workout ends: recorded whole, one HeartRateRecorded
```

The outbox (`WatchSensorBatchOutbox.swift`, `WearSensorBatchOutbox.kt`) is
**durable** — batches survive the watch app being killed and are retried until
acked. Readings join the last batch until it is sent, so a long spell out of reach is a
few batches, not hundreds. The disk is why heart-rate data survives a watch app crash
mid-workout. An
Apple Watch's batches go with its asks and their acks come in the answers (see
"Old snapshots").

A batch's readings are `WorkoutHeartRatePoint`s (`sampled_at_ms`, `bpm`),
each stamped on the phone's clock by the watch. Only readings a heart can
give, 25 to 250 bpm, are kept (`isPlausibleBpm`, `app/lib/logic/heart_rate.dart`):
a sensor's first reading of a session is often 0. Both watches drop the
rest before sending, and the phone drops them again as batches arrive and
as stored heart rate is read back, so an older watch's 0, or one already
in the account, is never charted, counted in the lowest or average, or
written to Health (`HealthSaves.recordFor`, which reads it back from the
account). The phone hands heart rate
to its store in 5-second batches, which gathers it in a table of its own
(`heart_rate`, this device's alone) until the workout ends, then records the
whole workout's readings as one compact event (`HeartRateRecorded`: the
first reading's time, the gaps, every bpm), so a workout is one event of
heart rate, not hundreds. Every reading is kept: the chart, after the
workout or opened from History, reads them from the account, the event syncs
like any other, and an exported file's `workout_heart_rate_samples` table has
a row per sample.

## The phone's clock

Every time the watch shows or sends is on the phone's clock. The watch keeps
one offset to it (`PhoneClock`: `PhoneClock.kt`, `PhoneClock.swift`),
from the snapshots: each is stamped `emitted_at_ms` by the phone, and the
offset is the largest `emitted_at_ms − arrival` (the arrival on the watch's
clock) over the last ten minutes: the least-delayed snapshot, so delivery
lag never runs the clock behind. Phone now = watch clock + offset. With no
snapshot yet the watch's own clock stands in. The window lets a watch
clock that is set or drifts be followed. What counts is when the copy was
sent (`sent_at_ms`): a watch that asks is sent the last snapshot again, and its
`emitted_at_ms` is when that was made.

`getWatchClockSync()` (the phone's debug and build-info screens) is a
separate diagnostic: the watch's clock reading with the send and receive
times, and a midpoint estimate of the difference.

## A phone and a watch on different versions

Play ships the phone and Wear OS apps apart, and a watch app can lag its
iPhone's too, so either side may run the older version for hours or days.
Each snapshot says what its fields mean (`wire_version`, the phone's
`WearableSnapshotBuilder.wireVersion`); a watch shows only a snapshot of
the version it knows (`WearProtocol.kt`, `WearProtocol` in
`PhoneConnector.swift`). For any other, a workout's screen is "Update
Schlift on your phone" (or "on this watch"), and the watch sends that phone
no taps and keeps no rest alert. A field never changes its meaning or unit
in place: a change is a new field number and the old one is reserved, so an
older watch reads nothing there rather than something wrong. (Before 1.0
the times were seconds at 4, 6, 15 and 16, and 1.0 put milliseconds at the
same numbers, so each side read the other's times 1000 times off; they
moved to 25 to 28.) Intents' tap times are checked on the phone
(`tapMs`): one unset, ahead of now, or before the workout (or the set it
finishes) began is taken as now. One that is only late stands: an Apple
Watch keeps a tap until it can reach the phone, minutes later if need be.

## Ending a workout

Ending from the phone is the awkward case: the phone **cannot** stop the watch's
`HKWorkoutSession` directly. `endWatchWorkout(workoutId)` sends a dedicated
guaranteed-delivery command that the watch acts on. On platforms where the OS
already stops tracking reliably this is a no-op.

This is why the watch keeps a lock so that a late-arriving snapshot cannot
restart an ended session — a stale snapshot must not resurrect a workout the
user finished on their phone.

A watch can also miss the end: the phone app killed between recording it
and telling the watch. Opened again, the phone has no workout under way and
nothing would tell the watch, which would go on showing the workout with
its sensor on. So the phone says what its account has, from both sides:

- Once the account is read with no workout under way, and each time the
  app comes back to the front, the phone publishes an ended snapshot
  (`ALL_DONE`, no End action): the last workout it told the watch ended,
  or with none, the id `none` (`WearableSyncCoordinator.noWorkoutId`; not
  empty, since an Apple Watch before this draws an empty face for an empty
  id). Both watches read any ended snapshot as the end of the workout they
  have. It is also what the phone answers a snapshot request with.
- Heart rate for a workout that isn't the phone's tells the phone the
  watch is behind: with no workout under way the watch is told that one
  ended (and gets the end command); with another under way it is sent
  that one's snapshot. Once per workout id.
- While tracking, the Wear OS watch's foreground service asks for a
  snapshot every minute while the face is lit, every 5 minutes while it is
  dimmed, and as it lights; the Apple Watch's heart-rate watchdog asks
  every 10 s lit and 30 s dimmed. The answer, ended or
  another workout, stops the session and the sensor.

## Battery (Wear OS)

A lit screen, the heart rate sensor and the radio are what a workout costs.

- **Screen.** The face is kept lit only while there is something to look at or
  tap (`KeepLit`): a while after each step, a question, a timed set, the last
  seconds of a rest. Otherwise the watch dims it to the always-on face.
- **Rest's end** is an exact alarm, not a wait in the app, which stops while
  the watch sleeps.
- **Heart rate** comes from the watch's own exercise (Health Services
  `ExerciseClient`, strength training; `WatchExercise`): the sensor hub tracks
  it and hands the readings over in batches. The watch ends an exercise nobody
  has listened to for 5 minutes, so the callback is set before it starts and
  kept until the workout ends. One exercise runs on a watch at a time:
  the first time a workout is tracked, starting it ends another app's. One
  started in another app after that is the later choice: it is left alone, and
  ours starts again once it ends. There is no second way: with no exercise
  there is no heart rate.
- **Drawing.** Everything that ticks turns over in the same frame, one a second.
  Dimmed, the face is drawn on the watch's own minute and at most twice more, as
  its two timers' minutes change.
- **Sending** it is at most every 10 s lit and about 30 s dimmed: each send
  wakes both radios and the phone, and is acked.

To see what wakes the watch: `adb shell dumpsys batterystats --history`, its
wakeup attribution by subsystem and uid at the end and `wake_reason`. Wi-Fi adb
wakes it too (`bcmsdh_sdmmc`), so the current drawn while connected says little.

## Battery (Apple Watch)

The `HKWorkoutSession` keeps the app running and the sensor on, so what is left
to save is the radio. Heart rate goes every 10 s lit and 30 s dimmed, as
on Wear OS, and the ask that carries it also brings the workout: one exchange for both. The same
snapshot again doesn't redraw the face. A session left running by a crash is
taken back up (`handleActiveWorkoutRecovery`).

## Building and running

```bash
make watch-setup        # one-time: install swift-protobuf, generate the Swift protos
make watch-build        # build the watchOS app
make watch-sim          # run in the watch simulator
make run-wear           # Wear OS on a connected device/emulator
make run-wear-logs      # tail Wear OS logs
```

A phone and a watch emulator need no pairing for testing: the debug builds
carry a relay that stands in for Play Services' Data Layer, carrying each
message to the same handler (`make wear-rig-start`; "Wear rig" in
[`docs/android_dev.md`](../android_dev.md)).

After editing the proto, `make proto-swift` regenerates the Swift for
watchOS. The Java for Wear OS is generated by its Gradle build.
