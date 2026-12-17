---
name: submit-build
description: Build and submit the Lift app to TestFlight / Google Play. Use when asked to "submit for a build", "make a build", "push to TestFlight", "ship a build", or release the app.
---

# Submit a Lift app build

Releases are tags on `main`; [`docs/releasing.md`](../../../docs/releasing.md)
is the runbook. Never build a release by dispatching a workflow on a branch: it
would reach the stores unreviewed.

1. Land the change: `make land PR=<n>` from its branch.
2. Pick the version, `YY.WW.N`: `date +%g.%-V` gives the year and week; `N`
   counts releases within that week from 0 (`git tag -l 'v*' --sort=-creatordate | head`).
3. Build onto the testing tracks, and give the run URLs; don't wait for them:
   ```bash
   git fetch origin && git tag v<version> origin/main && git push origin v<version>
   gh run list --event push --limit 5
   ```
4. Only when asked, promote to production (what users get): `make cut-release
   VERSION=<version>`, rewrite `release-notes/<version>.md` (500 characters,
   plain text), land that, then:
   ```bash
   git fetch origin && git tag prod-v<version> origin/main && git push origin prod-v<version>
   ```

A staged rollout, one platform, a dry run, or the store listing and
screenshots: see the runbook.
