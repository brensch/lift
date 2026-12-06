# Android Development

Everything for running Schlift on Android — emulator and physical device, phone
and Wear OS. Written so an automated agent starting from a fresh shell can
follow it end to end.

- [Quick start (emulator)](#quick-start-emulator)
- [Physical phone](#physical-phone)
- [Wear OS](#wear-os)
- [Screenshots and input automation](#screenshots-and-input-automation)
- [Backend](#backend)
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

### Visible emulator window

Headless is the default because screenshot automation is more reliable under
WSL. For a visible window through WSLg, stop the existing emulator first — only
one instance of an AVD may run at a time:

```bash
make android-emulator-stop
make android-emulator-start ANDROID_EMULATOR_WINDOW=1
make android-emulator-wait
```

## Physical phone

Enable USB debugging: **Settings → About phone**, tap **Build number** seven
times, then **Settings → Developer options → USB debugging**. Connect over USB
and accept the prompt on the device.

```bash
make dev    # backend + debug app + hot reload on save, one terminal
```

`make dev` is the fast loop: the backend rebuilds and restarts about two
seconds after a Rust save, and a save under `app/lib` hot reloads the phone in
under a second. A proto change regenerates the Rust side by itself; run
`make proto-dart` and then `make hot-restart` for the app. Native code,
pubspec changes and `--dart-define`s need a fresh `make dev`. The halves run
on their own as `make run-backend` and `make run-android`.

With several devices attached, `PHONE_SERIAL=<serial> make dev`.

### Passkeys in the debug app

The debug build is its own package (`com.brensch.schlift.debug`, so it sits
beside the Play app), and Android only lets an app use a site's passkeys if
the site's `/.well-known/assetlinks.json` lists that package and signing key.
`dev.schlift.com` lists it (`ANDROID_PACKAGE_NAMES` in
`deploy/schlift-dev.env.example`, with this machine's debug key as
`ANDROID_CERT_SHA256`), so the local backend runs as `dev.schlift.com`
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

### Getting the phone onto adb under WSL2

**USB** goes through `usbipd`: `usbipd.exe list` on the Windows side, then
`usbipd.exe attach --wsl --busid <id>`. The phone's USB mode must be **File
transfer**. It falls back to charging only on every replug, and in that mode
the attach connects and drops at once (`vhci_hcd: connection closed` in
`dmesg`). If it still drops, `usbipd bind --force --busid <id>` in an admin
PowerShell.

**Wireless debugging** avoids usbipd. WSL's NAT network does not see mDNS, so
`adb mdns services` finds nothing: take the addresses from the phone. In
**Developer options → Wireless debugging → Pair device with pairing code**:

```bash
~/android-sdk/platform-tools/adb pair <ip>:<pairing port> <code>
~/android-sdk/platform-tools/adb connect <ip>:<port on the main Wireless debugging screen>
```

The connect port changes whenever wireless debugging restarts.

### Release APK

On a phone that has the real app from Play, install the side-by-side dev app —
it never touches the production install:

```bash
make deploy-android-dev   # com.brensch.schlift.dev → dev.schlift.com
```

A release build of the production package is:

```bash
cd app && flutter build apk --release
adb install app/build/app/outputs/flutter-apk/app-release.apk
```

It will not install over a Play-installed app: Play re-signs the app, so the
signatures differ. `make deploy-android` reports that failure and stops; it
never uninstalls. See
[`makefile.md`](makefile.md). For signed store builds see
[`releasing.md`](releasing.md).

## Wear OS

### Emulator

```bash
make android-wear-run-emulator
```

Creates and boots a Wear AVD, builds the Wear module, installs and launches it.
This proves the watch app runs and can be screenshotted and tapped over adb. It
does **not** pair the watch emulator to a phone emulator.

### Pairing a Wear emulator to a phone emulator

Supported by Android, but the pairing assistant requires a phone running
Android 11+ **with the Google Play Store**, and Android Studio's Device Manager.

```bash
make android-phone-play-avd-create
make android-wear-avd-create
make android-phone-play-emulator-start ANDROID_EMULATOR_WINDOW=1
make android-emulator-wait
make android-wear-emulator-start ANDROID_EMULATOR_WINDOW=1
```

Then in Android Studio: **Device Manager → Pair Wearable**.

> Android Studio is not installed in this WSL environment, so there is no fully
> headless pairing flow here. Command-line automation can boot both emulators,
> install both apps, screenshot and drive input — the missing piece is the Google
> Play Services Wear node pairing between emulated phone and emulated watch.
> Reference: <https://developer.android.com/training/wearables/get-started/connect-phone>

### Physical watch (wireless debugging)

Modern Wear OS debugging is wireless, and `adb pair` alone is **not** enough —
you must also `adb connect`. The pair port and debug port differ.

On the watch: enable **Developer options**, **ADB debugging**, then open
**Wireless debugging → Pair new device** and note the pairing endpoint, pairing
code, and (back on the main Wireless debugging screen) the debug endpoint.

In the same shell you use for `make` — this matters under WSL2:

```bash
~/android-sdk/platform-tools/adb kill-server
~/android-sdk/platform-tools/adb start-server
~/android-sdk/platform-tools/adb pair <watch_ip>:<pair_port>
~/android-sdk/platform-tools/adb connect <watch_ip>:<debug_port>
~/android-sdk/platform-tools/adb devices
```

Then run the Wear app:

```bash
make run-wear                                          # first connected device
WEAR_SERIAL=<watch_ip>:<debug_port> make run-wear      # explicit target
make run-wear-logs                                     # tail logs
```

If a phone is attached over USB (e.g. via `usbipd`), auto-detect may pick the
phone. Pass `WEAR_SERIAL` explicitly in that case.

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

## Backend

The backend is the Rust binary `schlift`, listening on `127.0.0.1:50051` (a device reaches it through `adb reverse`):

```bash
curl http://127.0.0.1:50051/api/health
```

```bash
make run-backend           # foreground
make agent-backend-start   # background (agent use)
make agent-backend-stop
```

Dev targets build with `--features test-auth`, which enables the `TestLogin` RPC
used for dev login without a passkey. Production builds do not enable it and
`TestLogin` returns `permission_denied` — see
[`architecture/auth.md`](architecture/auth.md#test-login).

## Java toolchain

Use a full JDK, 21 or newer, not a JRE: the app and watch compile Java and
Kotlin for 21 (`app/android/*/build.gradle.kts`), so 17 no longer builds
them. `make install-deps` installs `openjdk-21-jdk`
(`/usr/lib/jvm/java-21-openjdk-amd64`); a newer one works too. The Android
Make targets derive `JAVA_HOME` from `javac`, avoiding JRE-only paths, and
`make check-android-java` refuses anything older than 21.

```bash
make android-sdk-check
make check-android-java
```

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `Connection refused ... localhost ... 50051` | Backend not running, or `adb reverse tcp:50051 tcp:50051` missing |
| Device not detected | `adb devices`; if `unauthorized`, re-accept the USB prompt on the device |
| Multiple devices | `adb -s <serial> reverse tcp:50051 tcp:50051` |
| Gradle: Java lacks `JAVA_COMPILER` | `JAVA_HOME` points at a JRE — run `make check-android-java` |
| No visible emulator | Expected when started with `-no-window`; use `ANDROID_EMULATOR_WINDOW=1` |
| Watch not listed under WSL2 | Re-run `adb pair …` **then** `adb connect …` in the WSL shell |
| Watch app installs but phone can't see it | Wear emulator is not paired via the Wear OS pairing assistant |
