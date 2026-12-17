# Bare-Metal Backend Deploy

`make land PR=<n>` merges a pull request and signs the commit; the rest follows. The deploy builds the backend on a GitHub-hosted arm64 runner and uploads the `schlift` binary as an artifact. The server pulls it: a small agent on the box ([`puller/`](puller/)) checks for a new GitHub Deployment every 20 seconds, downloads the build with a read-only token, deploys it, and reports the result back to the deployment. There is no runner on the server, so nothing on GitHub can run a command there.

The dev instance (`dev.schlift.com`) on the same box is described in [`docs/dev-channel.md`](../docs/dev-channel.md).

## The servers as code

[`servers/`](servers/) describes both machines with Ansible: packages,
firewall, SSH, users, directories, settings, systemd units, the deploy agent
and the backups. Nothing is set up by hand on a machine; change it there.

```bash
make servers-check                  # what differs; changes nothing
make servers                        # make the machines match
make servers SECRETS=<directory>    # and put the secrets in place
```

It runs from the owner's computer, over the owner's SSH key. GitHub never
runs it and has no way in. Merging a change to `servers/` does not apply it:
run `make servers` from `main` after. It restarts a backend only when that
backend's settings, service or secrets changed.

| To change | Edit |
|---|---|
| `MIN_APP_VERSION`, a switch, any setting | `servers/production/schlift.env` (dev: `schlift-dev.env`) |
| A service or its sandbox | `servers/production/schlift.service.j2` |
| A port | `servers/production/iptables.v4` and `.v6`, and Oracle's security list |
| The deploy agent | `puller/` |
| The website's routes, TLS | `Caddyfile` (it ships with each build, not from here) |

### Assistants ask first

`ASSISTANTS_ASK=1` makes a person's own assistant ask too: what it changes
waits on their phone for Accept or Deny, as a friend's does. Off (unset), it
changes things at once, as before.

- **Turn it on** in `schlift.env` in the change that raises `MIN_APP_VERSION`
  to the first app after 26.51.2, or any time after: 26.51.2 shows no such
  change during setup, and can't read the new kinds (one sorting a lift stops
  its sync). Dev can have it on as soon as its apps are newer.
- **Delete it** once production has run with it on for a week:
  `src/mcp/at_once.rs` and every call to it, `Mcp::assistants_ask`, the tests
  of the off position in `src/mcp/tests/` (those that write to the person's
  own account and find it done; the ones in `asking.rs` stay, without the
  switch), the variable in the two env files,
  `make/backend.mk` and `.github/workflows/tests.yml`, and this section.

### Secrets

Never in the repo (it is public). The master copy is the owner's 1Password;
each machine has only the ones it uses, readable only by what uses them.

| File | On the machine | What it is |
|---|---|---|
| `secrets.env` | production, `/opt/schlift/shared/` | Discord webhooks; the ids of the Apple push key and team |
| `apns.p8` | production, `/opt/schlift/shared/` | Apple's push key |
| `fcm-sender.json` | production, `/opt/schlift/shared/` | Google's push account |
| `deploy-token` | production, `/etc/schlift-puller/token` | Reads builds and reports deploys: fine-grained, **only** `brensch/lift`, **Actions: read** and **Deployments: read and write** |
| `discord-webhook` | both, `/opt/schlift-backup/` | Where alerts are said |
| `discord-log-webhook` | production, `/opt/schlift-guard/` | Where logins and commands are said (optional) |
| the backup key | neither | Opens the backups ([`backup/`](backup/README.md)) |

To change one, put it in a directory under that name and run
`make servers SECRETS=<directory>`; only the files there are replaced. Delete
the directory after. The deploy token expires; the agent warns in its journal
(`journalctl -u schlift-puller`) two weeks ahead.

### A new machine

Make an arm64 Ubuntu 26.04 VM with the owner's SSH key, put its address in
`servers/hosts.yml`, and open the same ports in the cloud's own firewall. Run
`make servers SECRETS=<directory>` with every secret, restore a backup into
`/opt/schlift/shared/data`, point DNS at it, and run the `Backend Deploy`
workflow.

## Server layout

```text
/opt/schlift/                   # production; /opt/schlift-dev is the same
  current -> releases/<git-sha>
  releases/                     # the last five
  web/
  shared/                       # the service's working directory
    data/                       # SQLite and the ledger's files
    schlift.env                 # settings, from servers/production/
    secrets.env
/opt/schlift-puller/            # the deploy agent
/opt/schlift-backup/            # the nightly backup
```

## Who can deploy

Only the owner's computer, whatever happens to the GitHub account.

A commit may be deployed once it is **signed**: a tag, `signed/<commit>`, made
with `~/.ssh/schlift_release`, a key GitHub never has. The agent on the server
runs a build only if

1. its commit is signed, by a key in `/opt/schlift-puller/allowed_signers`
   (from `servers/production/`, put there over SSH, not by a deploy);
2. it was signed no earlier than what is running, so an old commit with a hole
   since fixed can't be brought back; and
3. the build came from this repo's own deploy workflow, for that commit and,
   for production, on `main`.

```bash
make land PR=123        # merge the green pull request checked out here, and sign it
make sign-deploy        # look at what main has unsigned, and sign it
```

`make land` signs only if what GitHub merged is, to the byte, what was checked
out here on top of a signed `main`. After a merge any other way the deploy
fails with "not signed by the owner": look with `make sign-deploy`, then re-run
the `Backend Deploy` workflow. To go back to an older
commit, `scripts/release_signing.sh again <commit>` and re-run its deploy. `make servers` refuses a `main` that isn't signed, too.

GitHub says these tags are "unverified": it doesn't know the key, and needn't.
A lost key is replaced: make another, change `allowed_signers`, `make servers`.

What this leaves to trust: this computer, and what the build itself runs
(GitHub's runners, the pinned actions, Cargo's and Bun's locked packages).
Builds that are released use no caches and run no package's install script. The
apps' signing and store keys are GitHub secrets, so the GitHub account can
still publish to the stores.

## Backups and the uptime check

A machine at another provider fetches an encrypted backup every night and
checks every minute that the site is up: [`backup/`](backup/README.md).

## Who does what on production

[`guard/`](guard/README.md) says every login, its commands and anything that
looks like a break-in in Discord.

## Hardening

- **systemd sandbox**: `ProtectSystem=strict`, no capabilities,
  `ReadWritePaths` limited to the instance's `shared/`, and the rest. A
  compromised backend can't write the machine, start a program, gain
  privileges or reach the kernel.
- **Dev and production are different users**, and neither can read the
  other's `shared/`. The agent tries a new build out as that same user, with
  no secrets.
- **SSH** takes keys only, and fail2ban bans hosts that hammer it.
- **Firewall**: 22, 80, 443, 8443 and 8444, and nothing else.

## TLS / Reverse Proxy

The build artifact carries the `Caddyfile`: when it differs from `/etc/caddy/Caddyfile`, the agent validates it and reloads Caddy gracefully (open connections are not dropped); when it is unchanged, Caddy is not touched.

The server is the Oracle Cloud VM `instance-20261115-2204` (us-sanjose-1, shape
VM.Standard.A1.Flex: 4 Ampere cores, 24 GB; public IP `170.9.26.227`, Ubuntu 26.04, aarch64),
so CI builds on `ubuntu-24.04-arm`. SSH is `ssh ubuntu@170.9.26.227`; the service user is
`opc`. Two firewalls must both pass tcp/80 and tcp/443: the VCN's Default Security List
(already open) and the VM's own iptables (`/etc/iptables/rules.v4`, which Oracle's Ubuntu
image closes to everything but 22).

Do not expose `50051` publicly. Let Caddy proxy `schlift.com` to `127.0.0.1:50051`.

## The apps' own TLS listener

Phones connect to the backend directly over TLS: `schlift.com:8443` (dev:
`dev.schlift.com:8444`), set by `TLS_PORT`, `TLS_CERT` and `TLS_KEY` in the
env file (`src/tls.rs`). Behind Caddy each phone's Sync stream cost Caddy
about 85 KB and more CPU than the backend spent on it. Caddy keeps the
website (its gRPC-Web calls still go through Caddy), the assistants'
`/api/*`, and getting and renewing the certificates. Native gRPC that still
reaches Caddy on 443 is an app from before this, and is answered "update
required" (the `update_required` snippet in the `Caddyfile`).

- The certificate is Caddy's: `schlift-tls-sync.path` copies it to
  `shared/tls/` (owned by the service user) whenever Caddy renews it, and the
  backend picks the new one up within ten minutes.
- Ports 8443 and 8444 must be open in the box's firewall (iptables) and in
  the Oracle Cloud security list.

## Downtime model

Users should not see a deploy:

1. **Pre-flight.** Before the live service is touched, the agent starts the new build on a spare port (50061 prod, 50062 dev) against a consistent copy of the live database: its migrations must apply and `/api/health` must answer. A build that fails never reaches users.
2. **Restart under a held line.** The live unit then restarts in place (one process: SQLite and the in-memory state allow only one). While it is down, Caddy holds incoming requests and retries the upstream for up to 30 s (`lb_try_duration` in the shared `backend` snippet of the `Caddyfile`), so requests see a short pause instead of a 502.
3. **Streams reconnect.** Open Sync streams are cut by the restart; the app redials with backoff and resends anything pending, so nothing is lost.
4. **Rollback.** If the new release fails to start or its health check, the deploy script puts the previous release back.

Two processes side by side (blue/green) are deliberately not used: both would write the one SQLite file, and the new one's migrations could break the old one.
