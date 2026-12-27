# Rules for `app/`

Beside the ones in [`AGENTS.md`](../AGENTS.md).

- **In a fresh git worktree run `flutter pub get` before any Dart tooling**, or
  `dart format` picks the wrong language version and restyles everything.
- **Swift cannot be compiled on this machine.** CI compiles it on a pull
  request that touches `app/ios/`; before there is one, run
  `gh workflow run ios-debug-compile.yml --ref <branch>`. A new `.swift` file
  must also be registered in the committed Xcode project with
  `scripts/xcode_add_swift.py` (CI checks this). Keep the empty `RunnerTests`
  target: Flutter's generated Podfile names it, and `pod install` fails
  without it.
- **A git worktree has no signing files** (`app/android/key.properties`, the
  keystore — gitignored). Copy them from the main checkout for a release build
  and remove them afterwards.
- **After changing `app/native/src/api/`, run `make bridge`** and
  commit the regenerated `app/lib/gen/native/` and
  `app/native/src/frb_generated.rs`.
- **Dart tests load the host build of the core**: run them with
  `make test-app` (or `cargo build -p schlift_native` first).
- **A page opens whole: read, then open** (`openLoaded`), never a page
  that opens on a spinner and reads in `initState`. See "Pages open
  whole" in [`docs/architecture/app.md`](../docs/architecture/app.md).
- **A finished workout's summary changes nothing but Discard.** It shows
  and opens; anything to set or enter about the workout (rating, notes,
  weight) goes on Save workout, before it ends. Saving a blank workout as a
  template, at the bottom, makes a new template and leaves the workout as
  it was.
- **No hard-coded colours, fonts, text sizes, weights or radii in widgets.**
  Read them from the theme (`context.tokens`, the colour scheme); new tokens
  go in `ThemeSpec`, values in `schlift_spec.dart`.
  See "Theming" in [`docs/architecture/app.md`](../docs/architecture/app.md).
- **A caught error nobody is told of is an `AppLogger` `warn` or `error`**,
  never a `debugPrint`: those are sent to us. Its message is constant words;
  what varies goes in `error:` and `fields:`. A new secret in the app is given
  to `AppLogger.keepOut`. See "What fails in the app" in
  [`docs/architecture/analytics.md`](../docs/architecture/analytics.md).
- **User-visible text lives in `app/copy.yaml`**, read through `copy`.
  Write new strings as real wording that makes sense as it is: short, plain,
  in the app's voice, never marked as a placeholder. The owner tightens them
  later.
  The test is whether the words could have a voice: a button's "OK" could
  be "Nice", so it goes in; a month, body part or unit stays in the code.
  Errors are shown through `sayError`, never in the server's or core's words. Run
  `make copy` to regenerate `app/lib/gen/copy.dart`, and never edit or
  `dart format` that file: CI checks it is exactly what the generator writes.
