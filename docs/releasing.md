# Operations runbook: deploy, release, promote, store listing

This is the one place for everything that moves code or content out of the
repo: backend deploys, app builds, production promotion, and the store
listings. Each step is a tag push or a workflow dispatch; nothing is versioned
or uploaded by hand.

## Everything at a glance

| What | Trigger | Workflow | Result |
|---|---|---|---|
| Deploy the prod backend | merge to `main` | `backend-deploy.yml` | `schlift.com`, migration runs at boot |
| Deploy the dev backend + dev app | push `dev-<anything>` | `dev-backend-deploy.yml`, `android-dev-release.yml` | `dev.schlift.com`, side-by-side APK ([dev channel](dev-channel.md)) |
| Build the apps | push `vX.Y.Z` | `android-release.yml`, `ios-build.yml` | Play internal/alpha/beta + TestFlight |
| Promote to production | push `prod-vX.Y.Z` | `store-promote.yml` | Play live after Google's review; App Store live once Apple approves |
| Release a held promote | dispatch | `store-go-live.yml` | Only for a promote dispatched with `hold` |
| Update the store listing | dispatch `store-assets.yml` | `store-assets.yml` | text + screenshots on both stores |
| Refresh raw screenshots | `make store-capture` (local) | — | `store/screenshots/raw/` to commit |

Files you edit, all checked in CI on every pull request:

| File | What it is | Limit check |
|---|---|---|
| `changes/next.md` | Every change since the last release, one `- ` line each, added by the change itself | `scripts/changes.py check` (a product change without a line fails the PR) |
| `changes/<version>.md` | The same list, filed under the release it shipped in; the website's `/changes` page | `scripts/changes.py check` |
| `release-notes/<version>.md` | "What's new" for one release, as the stores show it | `scripts/check_release_notes.py` (500 chars) |
| `store/listing.yaml` | Listing text for both stores + screenshot captions | `scripts/check_store_text.py` (every field) |
| `store/screenshots/raw/*.png` | Raw app captures the framed slides are made from | referenced by `listing.yaml` |
| `marketing/` | Icon and Play feature graphic | — |

A normal release, start to finish:

```bash
# 1. code lands on main → prod backend deploys itself
# 2. build the apps onto the testing tracks
git tag v26.51.0 origin/main && git push origin v26.51.0
# 3. file the changes under the release and write its store notes: this
#    moves changes/next.md to changes/26.51.0.md (dated today) and drafts
#    release-notes/26.51.0.md from it. Rewrite the draft, merge, then promote
make cut-release VERSION=26.51.0
git tag prod-v26.51.0 origin/main && git push origin prod-v26.51.0
# 4. (only when the listing changed) push text + screenshots
gh workflow run store-assets.yml -f action=push -f dry_run=true   # then dry_run=false
```

### The change log

Two files describe a release, and they are different things:

- **`changes/<version>.md`** is everything that changed: the date, then one
  line per change. Nobody writes it at release time. Each change adds its own
  line to `changes/next.md` when it lands (CI fails a pull request that
  touches the product without one), and `make cut-release VERSION=x.y.z`
  files that list under the release. The website shows the latest release
  under "What's new" and all of them at `/changes`
  (`web/scripts/sync-content.mjs`), so it reaches the site with the next
  deploy of `main`.
- **`release-notes/<version>.md`** is the 500 characters the stores show.
  `cut-release` drafts it from the top of the list; rewrite it.

Releases from before this (through 0.18.2) were backfilled from the commit
subjects between their tags (`scripts/changes.py backfill`), so they read
like commit messages. A released file is not edited afterwards.

The version comes from the tag (`v26.51.0` ships as `26.51.0`, build number
`1000 + run number`). `app/pubspec.yaml` stays at its `0.0.0+1` placeholder.

### Version numbers: year.week.release

From 26.51.0 (2026-12-14) a version is `YY.WW.N`: the ISO year's last two
digits, the ISO week (`date +%g.%-V` gives both; no leading zero, so week 2
is `26.2`), and the release within that week from 0 (a second release that
week is `.1`). Every version check compares numbers part by part (the
server's `MIN_APP_VERSION` gate, the change log, the stores), so it sorts
above the old `1.5.0`-style versions, which run up to 1.5.x. Use the ISO
year with the ISO week: the last days of December can be week 1 of the
next year (`27.1`), and the first days of January the last week of the old
one.

---

## Android / Wear (Play Store)

This project publishes two Android artifacts under one package:
- Phone app module: `app/android/app`
- Wear app module: `app/android/wear`

## 1) Create Play Console App Entry

Site:
- https://play.google.com/console

In Play Console, create an app and fill:
- App name: `Schlift` (or your final name)
- Default language
- App or game: `App`
- Free or paid
- Contact email
- Privacy policy URL

Then complete:
- `Store presence > Main store listing`
- `Dashboard > App content` (Data safety, ads, permissions declarations)
  - Data safety must declare **App interactions: collected, not shared** (first-party page views — see `docs/architecture/analytics.md`). The App Store equivalent is App Privacy → Usage Data → Product Interaction, linked to identity, not used for tracking.
- `Testing > Internal testing` (first upload track)

## 2) Choose Package Name (Application ID)

Current package ID is:
- `com.brensch.schlift` in `app/android/app/build.gradle.kts`
- `com.brensch.schlift` in `app/android/wear/build.gradle.kts`

Rules:
- Must use dot-separated Java package format.
- `com:brensch:schlift` is invalid.
- Valid examples: `com.brensch.schlift`, `io.brensch.schlift`.
- You should choose this before first publish. Changing it later means a new Play listing/app.

If you change it later, update both Gradle files above and update your backend domain asset links to match.

## 3) Configure Release Signing

Generate a keystore once:

```bash
keytool -genkeypair -v -keystore ~/upload-keystore.jks -alias upload \
  -keyalg RSA -keysize 2048 -validity 10000
```

Create `app/android/key.properties`:

```properties
storeFile=/home/REPLACE_ME/upload-keystore.jks
storePassword=REPLACE_ME
keyAlias=upload
keyPassword=REPLACE_ME
```

`key.properties` is already gitignored.

## 4) Set Release Version

For CI release builds there is **no manual version step** — the version is
derived from the release tag and run number (see `Resolve version from tag +
run number` in `.github/workflows/android-release.yml`):
- **name** = the `v*` tag with the `v` stripped (`v0.9.6` → `0.9.6`)
- **phone build number** = `1000 + GITHUB_RUN_NUMBER`
- **wear `versionCode`** = `(phoneBuildNumber * 1000) + 1` to avoid collisions

`app/pubspec.yaml` holds a frozen `0.0.0+1` placeholder (local/dev only). The CI
step rewrites it at build time so the phone build and the separate wear gradle
build (which reads the version from `app/android/local.properties`) stay in
sync. For a purely local build, pass the version yourself:
`flutter build appbundle --build-name=x.y.z --build-number=N`.

## 5) Build Release Artifacts

Phone AAB:

```bash
cd app
flutter build appbundle --release
```

Output:
- `app/build/app/outputs/bundle/release/app-release.aab`

Wear AAB:

```bash
cd app/android
./gradlew :wear:bundleRelease
```

Output:
- `app/build/wear/outputs/bundle/release/wear-release.aab`

## 6) Upload and Rollout

CI does this: a `v*` tag uploads both `.aab` files to the `internal`, `alpha`
and `beta` tracks (phone) and `wear:internal` / `wear:beta watch` (watch),
rolled out to testers immediately. A `prod-v*` tag then promotes the `beta`
release to `production` — see [Promote to production](#promote-to-production).

For a one-off manual upload, use Play Console → Testing → Internal testing,
upload both bundles, add notes, resolve warnings, roll out.

## 7) WebAuthn / Passkey Production Values

This app uses asset links and Android signing identity.
Before production, ensure backend and site use release values:
- Update your `assetlinks.json` `package_name` to your final application ID.
- Add release certificate SHA-256 fingerprint.
- Keep debug and release environments separate.

You can print certificate hashes with:

```bash
make print-cert-hashes DEBUG_KEYSTORE=/path/to/upload-keystore.jks DEBUG_ALIAS=upload DEBUG_STOREPASS=...
```

## 8) GitHub Actions Release Builder

Workflow file:
- `.github/workflows/android-release.yml`

It builds signed release AABs for both phone and wear, uploads them as workflow artifacts, and then uploads both bundles to the Google Play testing tracks (`internal`, `alpha`, `beta` for the phone; `wear:internal`, `wear:beta watch` for the watch) via `scripts/upload_google_play.py`.

Create these GitHub repository secrets before running:
- `RELEASE_KEYSTORE_BASE64`: base64 of your JKS keystore file
- `RELEASE_KEYSTORE_PASSWORD`
- `RELEASE_KEY_ALIAS`
- `RELEASE_KEY_PASSWORD`
- `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`: raw JSON contents of a Google Cloud service-account key with Play Console app access

Create base64 keystore value:

```bash
base64 -w 0 ~/upload-keystore.jks
```

Run options:
- Manual: Actions tab -> `Android Release` -> `Run workflow` (test builds only;
  versioned `0.0.0-dev`)
- Tag trigger: push a `v*` tag (e.g. `git tag v0.9.6 origin/main && git push
  origin v0.9.6`)
  - This builds artifacts and uploads both AABs to the Play testing tracks.

## iOS (App Store)

Workflow file: `.github/workflows/ios-build.yml`, triggered on `v*` tags or
manual dispatch. It builds the committed `Runner.xcodeproj`, then:

- **If Apple signing secrets are present:** imports the distribution
  certificate into a temporary CI keychain, installs the iPhone + watch
  provisioning profiles, archives the signed app, and exports an IPA artifact.
- **If they are missing:** builds an unsigned app with `--no-codesign` and
  uploads `Runner.app.zip`.

When the App Store Connect API key secrets are also present, the signed IPA
is uploaded with `altool`, which lands it in TestFlight once Apple has
processed it (usually 5–15 minutes).

Required for real iOS distribution (Apple Developer Program needed):
- Distribution certificate (`.p12`) and password
- iPhone app provisioning profile
- watch app provisioning profile
- Apple Team ID
- App Store Connect API key (App Manager role) for upload and promotion

Required GitHub Actions secrets:
- `IOS_CERT_P12_BASE64`
- `IOS_CERT_PASSWORD`
- `IOS_APP_PROVISION_PROFILE_BASE64`
- `IOS_WATCH_PROVISION_PROFILE_BASE64`
- `IOS_LIVE_STATUS_PROVISION_PROFILE_BASE64`: an App Store profile for the
  App ID `com.brensch.schlift.LiveStatus` (the Live Activity's widget
  extension). Without it the build is not signed or uploaded.
- `APPLE_TEAM_ID`
- `APP_STORE_CONNECT_KEY_ID`
- `APP_STORE_CONNECT_ISSUER_ID`
- `APP_STORE_CONNECT_PRIVATE_KEY_BASE64` (base64 of the `.p8` file)

## Versions in the field, and each store as soon as it can

The backend deploys on every merge to `main`; the apps reach people when
each store releases them, Play in hours and the App Store after a review of
a day or more. Two things keep that safe:

- **The server serves every app version** (`src/server/sync.rs`): a phone
  whose core folds by other rules than the server's is caught up with
  events, not the server's snapshot, and folds them itself
  ([local-first.md](architecture/local-first.md#sync)). An older core
  reads every event a newer one wrote (a kind it doesn't know folds as
  nothing), so nobody sees "Update needed" because a release is part-way
  out. `MIN_APP_VERSION` (`deploy/servers/production/schlift.env`, applied with `make servers`) is the deliberate
  gate, set when a new kind of fact is about to be written that an older
  app would drop, and in the release that changes a stored shape (a step
  in `core/src/rewrite.rs`). Once it is set, a native call without
  `x-app-version` is refused as too old; the website (grpc-web) sends none
  and passes.
- **Each store releases as soon as it can; neither waits for the other.**
  A `prod-v*` tag sends Play's production release out (Google reviews it,
  usually within hours, then it is live) and submits the App Store version
  for review with an automatic release, so it is live the moment Apple
  approves it, a day or more later. Android is normally out first, and
  that is intended: don't hold Play back for Apple.

To stage a release instead (both written but not released), dispatch Store
Promote with `hold=true`, then dispatch Store Go Live with the `version`
when you want it out: it releases Play's draft and, once Apple has
approved, the App Store version (`android_only=true` releases Play's draft
alone).

## Promote to production

Workflow file: `.github/workflows/store-promote.yml`. It **does not build
anything**. It takes a version that a `v*` tag already built and uploaded,
and moves it to production on both stores by API:

- **Google Play:** reads the `beta` track (phone) and the `wear:beta watch`
  track (watch), finds the release for that version, and writes its version
  codes to `production` / `wear:production` with release notes, optionally as
  a staged rollout. Same service account as the upload.
  Script: `scripts/promote_google_play.py`.
- **App Store:** finds the processed TestFlight build for that version,
  creates (or reuses) the App Store version record, attaches the build, sets
  "What's New", optionally enables phased release, and submits it for review.
  Apple still reviews it, and it goes live as soon as approved
  (`AFTER_APPROVAL`); held (a dispatch with `hold`), it waits after
  approval for `store-go-live.yml` (`MANUAL`).
  Script: `scripts/promote_app_store.py`.

Both jobs run in the `production` GitHub environment, so any reviewers or
wait timers configured there apply.

### 1. Write the release notes

Create `release-notes/<version>.md` (plain text; Play allows 500 characters,
the App Store 4000) and commit it to `main`. This is what users read in the
store. CI validates every file in that directory on each pull request
(`scripts/check_release_notes.py`: name is `X.Y.Z.md`, not empty, 500
characters or under), so a bad note fails the PR rather than the promotion.
The promote workflow refuses to run without the file.

### 2. Trigger

Tag flow, the normal path — promotes both stores, full rollout:

```bash
git fetch origin
git tag prod-v0.10.1 origin/main && git push origin prod-v0.10.1
```

Tag the **current** `main` (which must contain the release-notes file and
this workflow), not the commit the `v0.10.1` build came from. The version is
parsed from the tag name.

Manual flow — Actions → **Store Promote** → *Run workflow* — adds options:

| Input | Meaning |
|---|---|
| `version` | e.g. `0.10.1`; must already be on the testing tracks |
| `platforms` | `both`, `android` or `ios` |
| `play_rollout` | Play rollout fraction, `0.1` = 10 % of users; `1` = everyone |
| `ios_phased_release` | App Store 7-day phased release after approval |
| `hold` | Stage it on both stores for `store-go-live.yml` instead of releasing (default off) |
| `dry_run` | Do every lookup and print the plan without committing |

Or from the terminal:

```bash
gh workflow run store-promote.yml -f version=0.10.1 -f platforms=both \
  -f play_rollout=1 -f ios_phased_release=false -f dry_run=true
gh run list --workflow store-promote.yml --limit 1
```

Run it with `dry_run=true` first if you are unsure: it validates the plan
against both stores' APIs and writes nothing.

### 3. Afterwards

- **Play:** the release is live (or rolling out) once Google has reviewed
  it, usually within hours of the edit committing. If the account has
  managed publishing on, it waits for you in the console. To widen a
  staged rollout, rerun with a larger `play_rollout`.
- **App Store:** the version sits in *Waiting for Review*. Apple's review
  takes hours to days; you get the usual emails. Once approved it is
  released on its own. Rejections come back to App Store Connect and the
  workflow can be rerun once fixed.
- **Held (a dispatch with `hold`):** nothing is live yet. Play shows a
  draft production release; the App Store version waits in *Pending
  Developer Release* after approval. Dispatch `store-go-live.yml` to
  release them.

### What can go wrong

- *No release named vX.Y.Z-\* on track 'beta'* — the `v*` build has not
  finished uploading, or that tag never built. Check the Android Release run.
- *No build for version X.Y.Z in App Store Connect* — the iOS Release run
  failed or the upload was skipped. The script waits up to 30 minutes for
  Apple to finish processing a build that did upload.
- *App Store version X.Y.Z is already WAITING_FOR_REVIEW* — it was already
  submitted; nothing to do.
- *A review submission is already IN_REVIEW* — resolve or cancel it in App
  Store Connect first.
- Export compliance never blocks: `ITSAppUsesNonExemptEncryption` is `false`
  in `app/ios/Runner/Info.plist`.

## Store listing and screenshots

Workflow file: `.github/workflows/store-assets.yml`. It never builds the app.
It frames committed screenshots and pushes text + images to both stores by
API, from two committed sources:

- **`store/listing.yaml`** — the single source of listing text: `name`,
  `tagline` (the website's byline),
  `tagline_apple` (the App Store's subtitle, 30 max, no price words),
  `feature_byline` (the feature graphic's byline, 30 max), `promotional_text` (App Store promo, and Play's one-liner
  on its own, 80 max), `keywords` (App Store), and the description
  as typed pieces: `about` (paragraphs), `testimonials_heading` +
  `testimonials` (quote, name), `other_features` (heading, items). The
  stores get those composed into one description in that order
  (`compose_description` in `scripts/check_store_text.py`); the website
  uses each piece as its own section. The same text goes to every language
  the listing has. Screenshot captions live here too.
- **`store/screenshots/raw/`** — raw captures: `store_NN.png` phone slides
  (1080×2337, dark mode), `wear_*.png` Wear OS captures (454×454, round),
  `apple_watch_*.png` Apple Watch captures (396×484, from the simulator).
  A slide with `device: watch` frames a Wear capture as a watch on a
  phone-sized image.

CI checks `listing.yaml` on every pull request against both stores' limits
(`scripts/check_store_text.py`), including that each referenced screenshot
file exists.

### Icon and feature graphic

`make brand` renders the app icon master (`marketing/icon.png`, 1024×1024)
and the Play feature graphic (`marketing/feature_graphic.png`, 1024×500)
from `scripts/render_brand.py`: SVG in the app's own palette and faces, so a
change to a shape or a colour is a diff, not a design-tool export.

To put the icon on every platform (iOS, watchOS, macOS, Android legacy +
adaptive, Wear OS, Windows, and the Play store icon):

```bash
make icons
```

The master is full bleed: the Android adaptive foreground fills the 72dp a
launcher shows and stretches its edges over the rest of the canvas, so a
round mask crops it the way the store's circle does.

Both are pushed to Play by the Store Assets workflow (the App Store icon
ships inside the build). Commit the results with the `v*` release that
should carry them.

### The website says the same thing

schlift.com's landing page has no copy of its own. At build time
`web/scripts/sync-content.mjs` reads `store/listing.yaml` (tagline,
promotional text, `about`, `testimonials`, `other_features`, the slides and
their captions, the `website:` section for the few site-only lines), the
latest `release-notes/<version>.md`, the raw
screenshots, the store icon (apple-touch-icon) and the feature graphic (link
preview), draws the SVG favicon, and writes them under `web/src/generated/` and `web/public/generated/`
(gitignored). The pictures it uses are the small WebP copies `make web-assets` made; a capture retaken
since is served as it is, and the build says so. `npm run dev` and `npm run build` run it automatically. The
site deploys with the backend on every push to `main`, so a listing edit is
live on schlift.com as soon as it merges, before either store has reviewed
it.

### Refresh the screenshots

```bash
make store-capture      # seeded backend → store/screenshots/raw/store_NN.png
make store-frame        # optional: render the framed slides locally to store/screenshots/out/
make web-assets         # the website's small copies of them → web/src/assets/pictures/
```

`store-capture` starts a throwaway backend on `:50051` with dev login and the seeded `demo`
account (`SEED_DEMO_USER=demo`; nine weeks of progressing history, compiled
only with `--features test-auth`, see `src/demo_seed.rs`), then runs
`app/integration_test/store_shots_test.dart` headless on Linux at the
phone's size (1080 × 2337 at 420 dpi, as the e2e scenarios do), which takes
one shot per slide.
Add, remove or reorder slides there and in `listing.yaml` together. Commit the
new PNGs.

Watch captures need no phone. Both debug watch apps take a
`WearWorkoutSnapshot` as the phone would send it, plus a heart rate (a
simulator or emulator has no sensor), through a hook that is never in a
release build: on Wear OS a broadcast receiver
(`app/android/wear/src/debug/.../DebugSnapshotReceiver.kt`), on the Apple
Watch the launch environment (`PhoneConnector.applyDebugLaunch`, and
`SCHLIFT_PLATES=1` opens the plate screen). `scripts/capture_watch_screenshots.py`
holds the store scenes (lifting, resting, the plates), sets their times from
now and shoots each one.

Wear OS, on this machine:

```bash
make android-wear-emulator-start            # lift_wear_api34, 454×454 round
(cd app/android && ./gradlew :wear:assembleDebug)
adb -s <watch> install -r app/build/wear/outputs/apk/debug/wear-debug.apk
ADB=adb python3 scripts/capture_watch_screenshots.py wear --serial <watch>
```

Apple Watch, on a macOS runner (Swift does not build here): Actions →
**Watch Screenshots** → *Run workflow*. It builds the debug watch app for a
watchOS simulator (Apple Watch Series 9 45mm, 396×484, the size
`store_listing_app_store.py` uploads), shoots the same scenes and uploads
them as the `apple-watch-screenshots` artifact:

```bash
gh workflow run watch-screenshots.yml
gh run download <run id> --name apple-watch-screenshots --dir store/screenshots/raw
```

Commit the new PNGs.

### Render and review

Actions → **Store Assets** → *Run workflow* with `action = render`, or:

```bash
gh workflow run store-assets.yml -f action=render
gh run download --name store-screenshots   # framed PNGs + preview.html
```

`scripts/frame_store_screenshots.py` renders each slide with its caption above
a phone frame at every size the stores need: Play 1080×1920, App Store 6.9"
1320×2868. Watch captures go up at their native sizes.

### Push

```bash
gh workflow run store-assets.yml -f action=push -f platforms=both -f dry_run=true
gh workflow run store-assets.yml -f action=push -f platforms=both -f dry_run=false
```

| Input | Meaning |
|---|---|
| `platforms` | `both`, `android`, `ios` |
| `ios_version` | App Store version to write to. Blank = the newest version still editable. Given and missing = created (text and screenshots then ride the next promotion). |
| `text_only` | Push the listing text only; screenshots, feature graphic and icon stay as they are on the store. |
| `ios_remove_from_review` | If `ios_version` is waiting for review, cancel that submission first (same as *Remove from Review* in App Store Connect; the build stays attached, the queue place is lost). Push, then run the promotion again to resubmit. |
| `dry_run` | Play: does every write in an edit and discards it. App Store: prints every write. |

- **Play** replaces the phone screenshots, Wear screenshots, feature graphic
  and icon wholesale, and sets title, short and full description, in one
  committed edit. Live immediately (or after review if the account uses
  managed publishing).
- **App Store** sets name and subtitle on the app record (only when it is not
  locked by a review), and promotional text, keywords, description and the
  iPhone + Apple Watch screenshot sets on the version. A version waiting for
  review cannot be edited: pull it from review, or target the next version.
  It uploads one iPhone size (6.9", `APP_IPHONE_67`), which Apple scales down
  for smaller phones, and then **deletes any other iPhone or Watch screenshot
  set on the version**. A smaller set left from a hand upload is not scaled
  from ours, it is shown as-is — which is how the listing once kept its old
  screenshots through several pushes. iPad sets are left alone.

**A push log is not proof.** After pushing screenshots, run `inspect` and read
what Apple actually holds.

### Pull and inspect

`action = pull` prints what each store currently has (text per language, image
counts) and saves it as the `store-listing-pull` artifact. Use it to seed
`listing.yaml` from the live listing or to check the two are in sync.

`action = inspect` (App Store) is the one to use when the listing looks wrong.
It is read-only and works on a version in **any** state, including one waiting
for review: every version and its state, then every screenshot set on
`ios_version` with each image's file name, dimensions and processing state,
flagging sets the script does not manage.

```bash
gh workflow run store-assets.yml -f action=inspect -f platforms=ios -f ios_version=0.10.3
```

### Screenshots and a release, in order

Screenshots belong to an App Store *version*, and only an editable version can
be changed, so the order matters:

1. `v*` tag, wait for both builds.
2. If a version is waiting for review, push with `ios_version=<that version>`
   and `ios_remove_from_review=true` (this gives up its place in the queue).
3. `inspect` — confirm only the managed sets remain and every image is `COMPLETE`.
4. `prod-v*` tag (or Store Promote), which reuses or renames that version,
   attaches the build and submits.

### What can go wrong

- *FAIL description: 4123 characters, both allows 4000* — the checker; fix the
  file.
- *store_03.png is not in store/screenshots/raw* — a slide in `listing.yaml`
  without a capture; run `make store-capture`.
- *No App Store version is editable right now* — every version is in review or
  live; pass `ios_version` for the next one.
- *App-level record (name, subtitle) is not editable right now* — Apple locks
  it during review; the rest still pushes.
- *You cannot create a new version of the App in the current state* — Apple
  will not open the next version while one is waiting for review. Either
  wait for that review to finish, or push onto the waiting version with
  `ios_version` set to it and `ios_remove_from_review` on, then promote again.
- *Play: The caller does not have permission* on commit — the service
  account can publish releases but not edit the store listing. In Play
  Console → Users and permissions → the service account → App permissions,
  grant **Manage store presence** (edit store listing, store settings).
  The dry run cannot catch this: Play only checks it at commit.
