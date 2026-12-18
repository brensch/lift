# Android Development

Everything for running Schlift on Android — emulator and physical device, phone
and Wear OS. Written so an automated agent starting from a fresh shell can
follow it end to end.

- [Quick start (emulator)](#quick-start-emulator)
- [Physical phone](#physical-phone)
- [Wear OS](#wear-os)
- [Screenshots and input automation](#screenshots-and-input-automation)
- [Java toolchain](#java-toolchain)
- [Troubleshooting](#troubleshooting)

## Why `adb reverse` is always needed

An Android device or emulator cannot reach the host's `localhost`. The Flutter
debug app points at `localhost:50051`, which on the device means *the device*.
`adb reverse` maps the device's `localhost:50051` back to the host:

```bash
~/android-sdk/platform-tools/adb reverse tcp:50051 tcp:50051
```

`make dev`, `make run-android`, `make run-app` and `make android-agent-start` all do this
automatically. Nearly every "connection refused" is this mapping missing.

```bash
adb reverse --list              # verify
adb reverse --remove tcp:50051  # remove
```

## Quick start (emulator)

One target does everything:

```bash
make android-agent-start
```

This starts the Rust backend on `127.0.0.1:50051` (SQLite under
`.tmp/agent-android/data`), creates the `lift_api34` phone AVD if missing, boots
it headlessly, waits for boot, runs `adb reverse`, installs and launches the
Flutter debug app with `--no-resident`, and captures
`.tmp/screenshots/android-agent-start.png`.

```bash
make android-agent-stop           # stop backend + emulator
tail -f .tmp/agent-android/backend.log
```

Headless is the default. For a window: `make android-emulator-stop`, then
`make android-emulator-start ANDROID_EMULATOR_WINDOW=1` (only one instance of
an AVD may run at a time).

## Physical phone

Enable USB debugging: **Settings → About phone**, tap **Build number** seven
times, then **Settings → Developer options → USB debugging**. Connect over USB
and accept the prompt on the device.

```bash
make dev    # backend + debug app + hot reload on save, one terminal
```

What reloads and what needs a fresh `make dev`: [`makefile.md`](makefile.md#the-fast-loop).
With several devices attached, `PHONE_SERIAL=<serial> make dev`.

### Passkeys in the debug app

The debug build is its own package (`com.brensch.schlift.debug`, so it sits
beside the Play app), and Android only lets an app use a site's passkeys if
the site's `/.well-known/assetlinks.json` lists that package and signing key.
`dev.schlift.com` lists it (`ANDROID_PACKAGE_NAMES` in
`deploy/servers/production/schlift-dev.env`, with this machine's debug key and
the upload key that signs the dev app in `ANDROID_CERT_SHA256`), so the local backend runs as `dev.schlift.com`
(`BACKEND_DEV_ENV` in the Makefile). The phone fetches that file from the real
dev server (Google caches it, so a change can take a while to be seen); every
RPC still goes to the local backend through `adb reverse`.

So in "Schlift Debug" both work: Create account / Sign in with a passkey, and
Dev Name Login. The passkeys are filed under `dev.schlift.com` in the password
manager beside the dev server's own. One made against the local backend is
unknown to the dev server and the other way round; picking the wrong one is
refused as "not linked to an account".

A debug build signed with another machine's debug key needs that key's
fingerprint on the dev host too.

### Wireless debugging

**Developer options → Wireless debugging → Pair device with pairing code**:

```bash
~/android-sdk/platform-tools/adb pair <ip>:<pairing port> <code>
~/android-sdk/platform-tools/adb connect <ip>:<port on the main Wireless debugging screen>
```

The connect port changes whenever wireless debugging restarts. Release builds
on a phone: [`makefile.md`](makefile.md#getting-a-build-onto-a-phone).

## Wear OS

### Emulator

```bash
make android-wear-run-emulator
```

Creates and boots a Wear AVD, builds the Wear module, installs and launches it.
This proves the watch app runs and can be screenshotted and tapped over adb. It
does **not** connect it to a phone: for that, use the Wear rig below.

### Wear rig: a phone and a watch emulator together

The rig runs the debug phone app and the debug watch app on two emulators
of their own, with their messages carried between them, a heart rate on the
watch's sensor that rises and falls like a lifter's, and checks of what the
phone wrote to Health Connect. It is for catching phone↔watch bugs before a
release. `scripts/wear-rig.sh` does the work; the Make targets are in
`make/wear-rig.mk`.

```bash
make wear-rig-start          # AVDs, emulators, a backend, both apps, the relay
make wear-rig-login          # Dev Name Login on the phone, a new account
# finish the phone's sign-up (wear-rig.sh texts phone / tap phone <text>)
make wear-rig-hr &           # the watch's heart rate (HR_SECONDS=<n> to stop)
make wear-rig-workout        # start home's workout, lift a set on the watch
make wear-rig-screenshot NAME=lifting   # both screens, under .tmp/wear-rig/screenshots
# ... end the workout on the phone, or on the watch's Done screen ...
make wear-rig-health-check   # the latest workout in Health Connect: WHOLE or not
make wear-rig-health-check KILL=1       # end workouts and kill the app mid-save
make wear-rig-stop           # emulators, backend, relay and heart rate
```

Or all of it unattended, as CI does on every release tag
(`.github/workflows/wear-rig.yml`, also run by hand from Actions): a new
account signed up, a workout with heart rate ended from the watch and
checked in Health Connect, then `kill-check`. `RIG_WIPE=1` starts reused
AVDs as new; screenshots of each step land in `.tmp/wear-rig/screenshots`.

```bash
RIG_WIPE=1 make wear-rig-ci
```

What each piece is:

- **Emulators.** `lift_rig_phone` (Android 14, Google APIs, no Play Store)
  on `emulator-5560` and `lift_rig_wear` (Wear OS 5, the emulator's
  heart-rate sensor on) on `emulator-5562`. `RIG_PHONE_PORT` and
  `RIG_WEAR_PORT` move them. Every adb call names its serial, and the
  script installs on or kills nothing that isn't running the rig's AVD, so
  other emulators (and a real phone or watch on adb) are left alone.
  Animations are turned off on both. The system images take about 8 GB,
  the AVDs a few more; `make wear-rig-stop` keeps the AVDs, and
  `avdmanager delete avd -n lift_rig_phone` (and `lift_rig_wear`) removes
  them.
- **Backend.** Its own, on `127.0.0.1:50061` (`RIG_BACKEND_PORT`) with its
  data under `.tmp/wear-rig/data`, so it runs beside `make dev`'s on 50051.
  The phone's `localhost:50051`, where the debug app looks, is mapped to it
  with `adb reverse`.
- **The relay, in place of pairing.** A phone and watch emulator are paired
  by the Wear OS companion app on the phone, which comes only from the Play
  Store, so it needs a Google account; the rig uses none. Android Studio's
  *Pair Wearable* does no more than script that app: it forwards the
  phone's port 5601 to the watch (`adb forward` / `adb reverse`), refreshes
  the watch's Play Services (`am broadcast -a
  com.google.android.gms.wearable.EMULATOR --es operation
  refresh-emulator-connection`) and starts the companion's
  `EmulatorActivity`. In its place, the debug builds carry a relay that
  stands in for Play Services' Data Layer and for nothing else:
  `DebugWearRelay.kt` on the phone and `DebugRelay.kt` on the watch (in
  the `debug` source sets, so a release build has none of it). Turned on
  (the rig does), each app writes what it would send through the Data Layer
  to logcat under `SchliftRelay`, and `wear-rig.sh relay`, which
  `wear-rig-start` runs in the background, hands each message to the other
  app's relay receiver. That receiver gives it to the same handler the
  Data Layer's listener does (`WearBridgeManager.onWearMessageReceived` on
  the phone, `PhoneMessages.handle` on the watch). Snapshots, intents,
  heart-rate batches and their acks, clock syncs and the watch's launch all
  go through the real code. What it doesn't cover: Play Services itself
  (node discovery, the capability query, delivery when the watch is out of
  reach). `.tmp/wear-rig/relay.log` has a line per message, the snapshots
  and heart-rate batches decoded (`scripts/wear_rig_proto.py`).
- **Heart rate.** The watch app reads the platform heart-rate sensor
  (`HeartRateStreamer`), which on the emulator is the emulator's own:
  `wear-rig.sh hr` sets it each second (`adb emu sensor set heart-rate`),
  up to about 150 over each 40 s set and back down to about 100 over the
  rest after. Health Services' synthetic data does not reach the app: on
  Wear OS 4 and later it is generated for an exercise's own metrics, which
  the app does not read (it starts the exercise only to keep the sensor
  and its service alive), and the `whs.USE_SYNTHETIC_PROVIDERS` broadcasts
  are Wear OS 3's.
- **Health Connect.** Android 14 has it built in, and the rig grants the
  debug app its permissions with `pm grant`. `wear-rig.sh health-check`
  opens `DebugHealthCheckActivity` (debug builds only), which reads back
  every session, active-calories record and heart-rate record the app
  wrote and saves them as JSON (`.tmp/wear-rig/health-check.json`). The
  check passes (`WHOLE`) when the latest workout has one strength-training
  session with a title, one active-calories record over the same range,
  and heart-rate samples all inside the session. The activity starts no
  Flutter, so reading never runs the app's own code.
- **Killed mid-save.** `make wear-rig-health-check KILL=1` (or
  `wear-rig-kill-check`) does, for each delay in `RIG_KILL_DELAYS` (ms,
  default `60 90 120 150 200`): starts a workout and lifts a set from the
  watch, ends it as the watch's End does, kills the phone app that many ms
  later (`RIG_KILL=force-stop`, or `remove-task` as a swipe away in Recents
  does), reads Health Connect, opens the app again and reads it again
  after `RIG_RELAUNCH_WAIT` seconds. The save takes the phone well under a
  second, so only some delays land inside it.

Driving the screens: `wear-rig.sh texts phone` lists what is on screen with
where to tap it, and `wear-rig.sh tap phone "Dev Login"` taps it (the watch
works the same). `uiautomator` can't read a screen with a running timer
(the phone's lifting and resting clocks); tap by position there, as
`wear-rig.sh workout` does on the watch.

### Physical watch (wireless debugging)

Modern Wear OS debugging is wireless, and `adb pair` alone is **not** enough —
you must also `adb connect`. The pair port and debug port differ.

On the watch: enable **Developer options**, **ADB debugging**, then open
**Wireless debugging → Pair new device** and note the pairing endpoint, pairing
code, and (back on the main Wireless debugging screen) the debug endpoint.

Then `adb pair` and `adb connect`, as for a phone above.

Then run the Wear app:

```bash
make run-wear                                          # first connected device
WEAR_SERIAL=<watch_ip>:<debug_port> make run-wear      # explicit target
make run-wear-logs                                     # tail logs
```

## Screenshots and input automation

```bash
make android-screenshot ANDROID_SCREENSHOT_OUT=.tmp/screenshots/current.png
make android-tap X=540 Y=1300
make android-text TEXT=codex
```

Turn the emulator's animations off before driving it. The app holds its
moving parts still (the wordmark, exercise drawings) when the phone asks for
no animation, so the screen settles. `uiautomator dump`, which finds
elements by their text, otherwise fails with "could not get idle state":

```bash
for k in window_animation_scale transition_animation_scale animator_duration_scale; do
  $ADB -s emulator-5554 shell settings put global $k 0
done
$ADB -s emulator-5554 shell uiautomator dump /sdcard/ui.xml   # text + bounds of every element
```

A real phone with wireless debugging on can join adb by itself (mDNS):
start the adb server with `ADB_MDNS_AUTO_CONNECT=0` and always pass `-s`.

Useful raw adb:

```bash
ADB=~/android-sdk/platform-tools/adb
$ADB -s emulator-5554 shell input keyevent 111    # hide soft keyboard
$ADB -s emulator-5554 shell input keyevent 4      # back
$ADB -s emulator-5554 shell dumpsys window | rg 'mCurrentFocus|mFocusedApp'
```

Hide the keyboard with `keyevent 111` before tapping buttons it covers —
otherwise taps land on the keyboard.

## Java toolchain

A full JDK, 21 or newer (`make setup` installs one). The Make targets take
`JAVA_HOME` from `javac`; `make check-android-java` refuses anything older, and
`make android-sdk-check` looks for the rest.

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `Connection refused ... localhost ... 50051` | Backend not running, or `adb reverse tcp:50051 tcp:50051` missing |
| Device not detected | `adb devices`; if `unauthorized`, re-accept the USB prompt on the device |
| Multiple devices | `adb -s <serial> reverse tcp:50051 tcp:50051` |
| Gradle: Java lacks `JAVA_COMPILER` | `JAVA_HOME` points at a JRE — run `make check-android-java` |
| No visible emulator | Expected when started with `-no-window`; use `ANDROID_EMULATOR_WINDOW=1` |
| Watch not listed | `adb pair …` **then** `adb connect …` |
| Watch app installs but phone can't see it | The emulators aren't paired: use the Wear rig's relay (`make wear-rig-start`) |
