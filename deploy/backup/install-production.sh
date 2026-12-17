#!/usr/bin/env bash
# Set up the production half: make a backup every night and let the backup
# machine's key fetch it. Run as root, from this directory, with the
# owner's public key and the backup machine's SSH public key:
#
#   ./install-production.sh 'age1…' 'ssh-ed25519 …'
#
# Then put the Discord webhook in /opt/schlift-backup/discord-webhook.
# Running it again updates the scripts.
set -euo pipefail
recipient=$1 ssh_key=$2
ROOT=/opt/schlift-backup
[[ $recipient == age1* && $ssh_key == ssh-ed25519\ * ]]

apt-get install -y -q age zstd sqlite3 rsync python3 >/dev/null
id schlift-backup >/dev/null 2>&1 || useradd --system --create-home --shell /bin/sh schlift-backup
install -d -m 755 "$ROOT"
install -d -m 750 -g schlift-backup "$ROOT/outbox"
install -d -m 755 -o schlift-backup "$ROOT/fetched"
install -m 755 make-backup.sh serve-backup.sh say.sh "$ROOT/"
printf '%s\n' "$recipient" >"$ROOT/recipient.txt"
[ -e "$ROOT/discord-webhook" ] || install -m 600 /dev/null "$ROOT/discord-webhook"

# The key runs serve-backup.sh, whatever it asks for. Root's file, so the
# account can't let itself do more.
home=$(getent passwd schlift-backup | cut -d: -f6)
install -d -m 755 "$home/.ssh"
printf 'restrict,command="%s/serve-backup.sh" %s\n' "$ROOT" "$ssh_key" >"$home/.ssh/authorized_keys"
chown -R root:root "$home/.ssh"
chmod 644 "$home/.ssh/authorized_keys"

cat >/etc/systemd/system/schlift-backup.service <<'UNIT'
[Unit]
Description=schlift: make tonight's encrypted backup (deploy/backup)

[Service]
Type=oneshot
ExecStart=/opt/schlift-backup/make-backup.sh
Nice=10
IOSchedulingClass=idle
TimeoutStartSec=2h
PrivateTmp=yes
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
# One path, not one for each directory: each is its own mount, and a hard
# link can't cross from one to another.
ReadWritePaths=/opt
UNIT
cat >/etc/systemd/system/schlift-backup.timer <<'UNIT'
[Unit]
Description=schlift: a backup every night

[Timer]
OnCalendar=*-*-* 09:10:00 UTC
Persistent=true

[Install]
WantedBy=timers.target
UNIT
systemctl daemon-reload
systemctl enable --now schlift-backup.timer
