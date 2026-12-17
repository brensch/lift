# Working in this repo

Start with [`docs/architecture/`](docs/architecture/README.md) for how the
system works, [`docs/makefile.md`](docs/makefile.md) for how to run, build and
ship it, and [`docs/linting.md`](docs/linting.md) for formatting and linting.
This file is only the rules that are easy to get wrong. Read the ones beside
what you change too: [`app/`](app/AGENTS.md), [`core/`](core/AGENTS.md),
[`src/`](src/AGENTS.md).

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
  `# noqa`, `#[allow(...)]`, `oxlint-disable`, `swiftlint:disable`,
  `buf:lint:ignore`, per-file excludes or loosened thresholds to make a check
  pass. If a rule is genuinely wrong for this codebase, that is a project-level
  config change with the reason written beside it, called out in the PR — not
  something to slip in.
- **`web/` runs on Bun**, the version pinned in `scripts/install_tools.sh`
  (`.tools/bin/bun`), here, in CI and in the deploy. No Node or npm.
- **`flutter`, `dart` and `adb` are not on `PATH`.** Paths are in
  `docs/makefile.md`. `make setup` readies a new machine or worktree.
- **Generated code is committed and CI checks it**: after changing its source
  run `make proto-dart proto-web`, `make bridge` or `make copy`.
- **Account state lives in the core, not the server or Dart**, as events whose
  stored shape can't just be changed. Before adding a write, or editing a
  proto message, read [`core/AGENTS.md`](core/AGENTS.md).
- **Every moment is unix ms, in a field named `*_ms`** (`at_ms`,
  `started_at_ms`), in facts, protos, the core and every client; a duration
  keeps its unit in its name (`rest_seconds`). A tap's time is taken where
  the tap happens and sent, never stamped later. Only what the server owns
  (users, logins, telemetry columns) keeps seconds.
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
