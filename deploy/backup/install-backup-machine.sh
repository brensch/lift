#!/usr/bin/env bash
# Set up the backup machine's half: fetch every night, keep thirty, and
# watch that the site is up. Run as root, from this directory, with the
# production server's address and its SSH host key (one line, as in
# `ssh-keyscan -t ed25519 <address>`, checked on the server itself):
#
#   ./install-backup-machine.sh 203.0.113.7 '203.0.113.7 ssh-ed25519 …'
#
# It prints the public key install-production.sh wants. Then put the
# Discord webhook in /opt/schlift-backup/discord-webhook. Running it again
# updates the scripts.
set -euo pipefail
address=$1 host_key=$2
ROOT=/opt/schlift-backup

command -v rsync python3 curl >/dev/null
install -d -m 700 "$ROOT" "$ROOT/nights"
install -m 755 fetch-backup.sh watch-site.sh say.sh "$ROOT/"
[ -e "$ROOT/id" ] || ssh-keygen -q -t ed25519 -N '' -C schlift-backup-machine -f "$ROOT/id"
printf '%s\n' "$host_key" >"$ROOT/known_hosts"
[ -e "$ROOT/discord-webhook" ] || install -m 600 /dev/null "$ROOT/discord-webhook"
cat >"$ROOT/ssh_config" <<CONF
Host prod
	HostName $address
	User schlift-backup
	IdentityFile $ROOT/id
	IdentitiesOnly yes
	UserKnownHostsFile $ROOT/known_hosts
	StrictHostKeyChecking yes
	BatchMode yes
	ConnectTimeout 30
CONF

cat >/etc/systemd/system/schlift-backup-fetch.service <<'UNIT'
[Unit]
Description=schlift: fetch tonight's backup (deploy/backup)
Wants=network-online.target
After=network-online.target

[Service]
Type=oneshot
Environment="RSYNC_RSH=ssh -F /opt/schlift-backup/ssh_config"
ExecStart=/opt/schlift-backup/fetch-backup.sh
TimeoutStartSec=3h
Nice=10
NoNewPrivileges=yes
ProtectSystem=strict
ReadWritePaths=/opt/schlift-backup
UNIT
cat >/etc/systemd/system/schlift-backup-fetch.timer <<'UNIT'
[Unit]
Description=schlift: fetch the backup every night

[Timer]
OnCalendar=*-*-* 10:10:00 UTC
Persistent=true

[Install]
WantedBy=timers.target
UNIT
cat >/etc/systemd/system/schlift-watch.service <<'UNIT'
[Unit]
Description=schlift: is the site up?

[Service]
Type=oneshot
ExecStart=/opt/schlift-backup/watch-site.sh
TimeoutStartSec=100
NoNewPrivileges=yes
ProtectSystem=strict
ReadWritePaths=/opt/schlift-backup
UNIT
cat >/etc/systemd/system/schlift-watch.timer <<'UNIT'
[Unit]
Description=schlift: check the site every minute

[Timer]
OnCalendar=minutely
AccuracySec=5s

[Install]
WantedBy=timers.target
UNIT
systemctl daemon-reload
systemctl enable --now schlift-backup-fetch.timer schlift-watch.timer
cat "$ROOT/id.pub"
