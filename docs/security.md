# Security scans

They run in the background (`.github/workflows/security.yml`): on every push to
`main` and every night, never on a pull request or a release, and nothing waits
for them.

| Scan | Finds | When |
| --- | --- | --- |
| CodeQL | Injection, leaked data and unsafe handling in the Rust, TypeScript, Python and workflows | `main`, nightly |
| CodeQL, Kotlin | The same in the Wear OS app, which it reads as it compiles | nightly |
| osv-scanner | Packages with known holes, in every lockfile | `main`, nightly |
| cargo-deny (`deny.toml`) | Rust packages withdrawn, or not from crates.io | `main`, nightly |
| gitleaks (`.gitleaks.toml`) | Secrets anywhere in the history | `main`, nightly |
| Fuzzing (`fuzz/`) | Inputs that crash the core | nightly, 20 minutes |

GitHub's own secret scanning and Dependabot are on besides, and zizmor checks
the workflows with the other linters. Nothing free reads Dart well, so the app's
own code is only linted. Swift isn't scanned.

## What they find

`make security` lists what is open, worst first. The repo is public, and so are
CI's logs, so a scan never prints what it found: it goes to the repo's Security
tab, which only people with write access can read. Fix it, or dismiss the alert
there with the reason. An alert closes itself once a scan no longer finds it,
but for a fuzzing one, which is closed by hand: a night that didn't happen on
the crash again hasn't shown it is fixed.

Don't describe a hole in a pull request or a commit before the fix is deployed.

## Fuzzing

`make fuzz-inputs` runs every target for a minute; `FUZZ_TARGET=import
FUZZ_SECONDS=600` runs one for longer. What crashes is kept in
`fuzz/artifacts/<target>/`. An alert has the input in base64: write it to a file
and run it again with

```sh
RUSTC_BOOTSTRAP=1 .tools/bin/cargo-fuzz fuzz run --target x86_64-unknown-linux-gnu event the-file
```

| Target | What it reads |
| --- | --- |
| `event` | An event or a batch, as a phone syncs it |
| `import` | Another app's export, previewed and brought in |
| `program` | An assistant's edits to a programme, then a session trained on it |
| `formula` | A formula in a programme |

Something new that reads what an outsider can send gets a target in
`fuzz/fuzz_targets/`, a line in `fuzz/Cargo.toml` and `scripts/fuzz.py`, and a
few examples in `fuzz/seeds/`.
