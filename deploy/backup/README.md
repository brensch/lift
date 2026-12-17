# Backups

Every night production makes an encrypted copy of everything the server
owns, and a machine at another provider fetches it and keeps thirty nights.

| | Where | When (UTC) | What |
|---|---|---|---|
| `make-backup.sh` | production (Oracle) | 09:10 | The database whole, and each ledger file (`events/`, `heart_rate/`) and telemetry archive (`telemetry/`) once, encrypted into `/opt/schlift-backup/outbox` |
| `fetch-backup.sh` | backup machine (`bsscrape`, Google) | 10:10 | Mirrors the outbox into `/opt/schlift-backup/nights/<date>`; files that didn't change are shared between nights |
| `watch-site.sh` | backup machine | every minute | Whether the website and the apps' port answer |
| `restore-backup.sh` | anywhere with the key | by hand | One night, decrypted, checked and laid out as `data/` |

The backup also holds what the kernel recorded ([`guard/`](../guard/README.md)).

What goes wrong is said in Discord (`say.sh`): a backup not made, not
fetched or too old, the site down for three minutes, a disk 80% full. Each
machine notices when the other stops.

## Who can do what

- **Nobody can read a backup but the owner.** Files are encrypted with `age`
  to a public key on production (`recipient.txt`). The private key is in the
  owner's 1Password and on neither machine. Without it every backup is
  useless: keep a second copy offline.
- **Production can't touch a backup.** It is never given a way into the
  backup machine, which fetches.
- **The backup machine can read the outbox and nothing else.** Its SSH key
  runs `serve-backup.sh` whatever it asks for.
- The server's secrets (`schlift.env`, the push and TLS keys) are not in the
  backup. They are in 1Password.

Old telemetry is kept for good
([`analytics.md`](../../docs/architecture/analytics.md#the-archive)): once
fetched, an archive is in every later night, whatever nights go and even if
production loses it (which is said in Discord).

A deleted account is in the nights made before it went, and so is gone from
every backup thirty nights later.

A ledger file the database's index doesn't name is copied like the rest: the
server keeps one only while it holds events the index lacks
([`local-first.md`](../../docs/architecture/local-first.md)), and checks it
again when a restored night starts.

## Restoring

```sh
# On the backup machine: which nights are there?
sudo ls /opt/schlift-backup/nights
# Bring one here, and open it with the key from 1Password.
ssh <backup machine> 'sudo tar -C /opt/schlift-backup/nights -cf - 2026-12-17' | tar -xf -
deploy/backup/restore-backup.sh 2026-12-17 key.txt restored
```

To read only the old page views of a night (DuckDB opens the result):

```sh
for f in 2026-12-17/files/telemetry/page_views/*.age; do age -d -i key.txt "$f" >"$(basename "$f" .age)"; done
```

`restore-backup.sh` fails unless every file matches the sums made on production. To put it
live: stop `schlift`, move `/opt/schlift/shared/data` aside, copy `restored`
there owned by `opc`, start `schlift`. Phones send again whatever they
recorded since that isn't in it; sign-ups and passkeys made since are lost.

Last proven 2026-12-17: the night restored, its counts matched production's,
and a server started on it.

## Setting up

`make servers` puts all of this on both machines ([`../README.md`](../README.md)).
A deploy doesn't.
