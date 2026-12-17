# Dev channel: dev.schlift.com + side-by-side dev app

Run WIP on a real phone over the air, against an isolated dev backend, installed
**alongside** the prod app — no cable, no wiping your real install.

## What it is

| | Production | Dev |
|---|---|---|
| Host | `schlift.com` | `dev.schlift.com` |
| Backend instance | `/opt/schlift`, `schlift.service`, port `50051` | `/opt/schlift-dev`, `schlift-dev.service`, port `50052` |
| Database | `/opt/schlift/shared/data` | `/opt/schlift-dev/shared/data` (separate, starts empty) |
| WebAuthn RP | `schlift.com` | `dev.schlift.com` (separate passkeys) |
| Website | `/opt/schlift/web`, from `main` | `/opt/schlift-dev/web`, built from the same commit as the dev backend |
| App package | `com.brensch.schlift` | `com.brensch.schlift.dev` ("Schlift Dev") |
| App delivery | tag `v*` → Play internal/alpha/beta | tag `dev-*` → signed APK at `https://dev.schlift.com/schlift-dev.apk` |
| Backend code | `main` (`Backend Deploy`) | tag `dev-*`, or any branch on demand (`Dev Backend Deploy`), once signed |

Both backend instances live on the same box, fronted by the same Caddy; the dev
vhost just reverse-proxies to `:50052`. TLS is automatic because `*.schlift.com`
resolves to the box.

The dev app has a **distinct applicationId** (`com.brensch.schlift.dev`) so it
installs next to prod, but is signed with the **same key**. It's a sideloaded
APK, not a Play upload (a different package would be a different Play app, which
defeats side-by-side). Passkeys still work because the dev backend's
`/.well-known/assetlinks.json` lists the `.dev` package (`ANDROID_PACKAGE_NAMES`)
with the same signing fingerprints.

## Routine

**With the phone on adb, build the app here:** `make deploy-android-dev`, about
80 s. The hosted APK is for a phone that isn't plugged in: allow installing
unknown apps for the browser and open `https://dev.schlift.com/schlift-dev.apk`.

**The backend**, from any branch pushed to GitHub:

```bash
make sign-deploy REF=<commit>      # the server takes nothing the owner hasn't signed, here too
gh workflow run dev-backend-deploy.yml --ref <branch>
```

**Both from one commit:** sign it as above, then push a `dev-*` tag:

```bash
T=dev-$(date +%Y%m%d-%H%M); git tag "$T" && git push origin "$T"
```

That runs `Dev Backend Deploy` and `Android Dev Release` (which can also be
dispatched alone). The in-app build-info screen shows `SERVER_HOST` and
`GIT_HASH`.

The service and settings (`deploy/servers/production/schlift-dev.env`) are put
on the server by `make servers`; the vhost is in production's `Caddyfile`.

## Notes / gotchas

- **Side-by-side:** dev and prod are different packages, so they coexist with
  independent data, passkeys, and notifications. Uninstalling one leaves the
  other alone.
- **Passkeys are per-domain.** Register a fresh passkey the first time on
  `dev.schlift.com`; the dev DB is empty so it's a clean account anyway.
- **`test-auth` is NOT enabled on dev** — real passkeys, same as prod. (Dev Login
  stays a debug-build-only convenience.)
- **Join deep-links** still point at `schlift.com`, so tapping a join link opens
  the prod app, not dev. Fine for solo dev testing; revisit if link-join needs
  testing on dev.
- **versionCode** is `500000 + run_number` in CI; the make target uses one more
  than what is installed. So once a local build is on the phone, a CI APK is
  refused as a downgrade: keep using the make target, or uninstall the dev app.
- **Rollback:** `deploy/puller/release.sh` keeps the previous release symlinked and
  auto-rolls-back if the new binary fails its healthcheck.
