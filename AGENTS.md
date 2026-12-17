# Working in this repo

Start with [`docs/architecture/`](docs/architecture/README.md) for how the
system works, [`docs/makefile.md`](docs/makefile.md) for how to run, build and
ship it, and [`docs/linting.md`](docs/linting.md) for formatting and linting. This file is only the rules that are easy to get wrong.

- **Build locally.** To put a build on a phone or emulator, use the Makefile on
  this machine and `adb`. `make dev` is the fast loop: local backend, debug app,
  hot reload on save. `make deploy-android-dev` is the release dev app. Do not
  push a tag and wait for CI to produce an APK. CI is for PR checks, backend
  deploys and store uploads.
- **Never uninstall `com.brensch.schlift` from a phone.** `make deploy-android`
  cannot install over the Play build (signature mismatch) and stops there; do
  not "fix" that by uninstalling the real app.
- **A pull request you open is yours to land on `main`.** Getting the
  change to `main` is the job; an open PR is unfinished work. Watch its CI,
  fix what fails, keep it rebased, and merge it once it is green, unless the
  owner said to hold it. Never end a session with your PR open and
  unexplained. If it truly can't land, close it, or tell the owner what
  blocks it. Before starting new work, run `gh pr list`: an open PR that has
  gone stale (conflicting, red, or days old) is landed or closed first, since
  each day it sits makes it harder to rebase.
- **Merge with `make land PR=<number>`**, from the branch checked out here: it
  merges a green pull request and signs the commit, and production takes
  nothing unsigned. If `main` has commits nobody signed, read them before
  `make sign-deploy`. Never sign what you haven't looked at. See "Who can
  deploy" in [`deploy/README.md`](deploy/README.md).
- **Format and lint before you push: `make fmt`, then `make lint-check`.**
  Every language has a formatter and a linter (Dart, Rust, TypeScript, Python,
  shell, Kotlin, Swift, protobuf) and CI fails on anything unformatted or
  unlinted. It is the same command CI runs, with pinned tool versions, so
  clean locally means clean in CI. Details: [`docs/linting.md`](docs/linting.md).
- **Fix findings in the code. Never suppress them.** No `// ignore:`,
  `# noqa`, `#[allow(...)]`, `eslint-disable`, `swiftlint:disable`,
  `buf:lint:ignore`, per-file excludes or loosened thresholds to make a check
  pass. If a rule is genuinely wrong for this codebase, that is a project-level
  config change with the reason written beside it, called out in the PR — not
  something to slip in.
- **In a fresh git worktree run `flutter pub get` before any Dart tooling**, or
  `dart format` picks the wrong language version and restyles everything.
- **`web/` has two lockfiles** (`bun.lock` for local work, `package-lock.json`
  for `npm ci` in CI and the production deploy). Change dependencies in both;
  see `docs/linting.md` for how to regenerate `package-lock.json` safely.
- **Swift cannot be compiled on this machine.** After editing Swift, run
  `gh workflow run ios-debug-compile.yml --ref <branch>`. A new `.swift` file
  must also be registered in the committed Xcode project with
  `scripts/xcode_add_swift.py` (CI checks this). Keep the empty `RunnerTests`
  target: Flutter's generated Podfile names it, and `pod install` fails
  without it.
- **`flutter`, `dart`, `bun` and `adb` are not on `PATH`.** Paths are in
  `docs/makefile.md`.
- **A git worktree has no signing files** (`app/android/key.properties`, the
  keystore — gitignored). Copy them from the main checkout for a release build
  and remove them afterwards.
- **Every gRPC handler calls `authed_user_id` (or `authed_admin_id`) itself**;
  there is no middleware. The deliberate exception is `report_auth_failure`
  (besides the passkey handshake, which includes the recovery request and
  its status) — do not copy it.
- **Account state lives in the core, not the server or Dart.** A new write
  is a new `Fact` in `core/src/events.rs`, a branch in `Account::apply`
  (`core/src/account.rs`) and a method in `core/src/api.rs` that decides it;
  never a new server RPC or a rule in a provider. A fact is what was
  decided (times filled in, plans and library entries as they were), never
  the request; it must fold deterministically: no clock, no randomness, ids
  from the event's id.
  See [`docs/architecture/local-first.md`](docs/architecture/local-first.md).
- **Stored events are JSON, and changing their shape is a rewrite.** A
  fact, or a proto message a fact holds (a template, a decision, a
  workout), may gain, rename or drop a field when it is a real improvement,
  but only with a step in `core/src/rewrite.rs` that moves what is stored
  to the new shape (the server runs it once over every account, the phone
  over the events it still holds unsent) and a `MIN_APP_VERSION` bump in
  the same release, so no app writes the old shape again. Without that,
  only add. `core/tests/stored_events.rs` fails on a shape that no longer
  reads, and a new fact goes in its `testdata/stored_events.json`.
  Changing how an existing fact folds changes every stored account: the
  phone and the server must fold the same events to the same account. An
  older app keeps a fact it doesn't know and folds it as nothing; nothing
  may write a new kind into accounts until the app that knows it is
  required. Never reuse a removed proto field's number.
- **Every moment is unix ms, in a field named `*_ms`** (`at_ms`,
  `started_at_ms`), in facts, protos, the core and every client; a duration
  keeps its unit in its name (`rest_seconds`). A tap's time is taken where
  the tap happens and sent, never stamped later. Only what the server owns
  (users, logins, telemetry columns) keeps seconds.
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
  opening on an account without one would be sent it empty. A new
  `Account` field goes in `core/src/snapshot.rs` (it won't compile until
  it does).
- **Server schema changes are a new step in `src/db/migrate.rs`**: an
  `if version < N` block at the end of `migrate`, run once at startup and
  tracked by `PRAGMA user_version`. Never edit a step that has shipped.
- **After changing `app/native/src/api/`, run `flutter_rust_bridge_codegen
  generate` in `app/`** and commit the regenerated `app/lib/gen/native/` and
  `app/native/src/frb_generated.rs`.
- **Dart tests load the host build of the core**: run them with
  `make test-app` (or `cargo build -p schlift_native` first).
- **A table with a `user_id` column references `users(id) ON DELETE
  CASCADE`**: deleting the user deletes their rows. A test fails if one does
  not.
- **A page opens whole: read, then open** (`openLoaded`), never a page
  that opens on a spinner and reads in `initState`. See "Pages open
  whole" in [`docs/architecture/app.md`](docs/architecture/app.md).
- **No hard-coded colours, fonts, text sizes, weights or radii in widgets.**
  Read them from the theme (`context.tokens`, the colour scheme); new tokens
  go in `ThemeSpec`, values in `schlift_spec.dart`.
  See "Theming" in [`docs/architecture/app.md`](docs/architecture/app.md).
- **User-visible text lives in `app/copy.yaml`**, read through `copy`; the
  owner writes it, so new strings are placeholders for them to replace.
  The test is whether the words could have a voice: a button's "OK" could
  be "Nice", so it goes in; a month, body part or unit stays in the code.
  Errors are shown through `sayError`, never in the server's or core's words. Run
  `make copy` to regenerate `app/lib/gen/copy.dart`, and never edit or
  `dart format` that file: CI checks it is exactly what the generator writes.
- **The servers are set up from `deploy/servers`, never by hand.** A setting
  (`MIN_APP_VERSION` too), service, package or port is changed there, merged,
  and applied with `make servers`; `make servers-check` shows any difference.
  Secrets never go in the repo, which is public. See
  [`deploy/README.md`](deploy/README.md).
- **Releases are tag-driven**; never hand-bump `pubspec.yaml`. See
  [`docs/releasing.md`](docs/releasing.md).
- **A change someone could notice adds a line to `changes/next.md`**, in the
  same commit: one `- ` sentence in plain words, said to the person using the
  app, the website or the admin page. CI fails a pull request that changes the
  product (`app/`, `core/`, `src/`, `web/src/`, `proto/`, `templates/`)
  without one. Never edit a released `changes/<version>.md`; `make cut-release
  VERSION=x.y.z` files `next.md` under a release. The website lists every
  release from these files.
