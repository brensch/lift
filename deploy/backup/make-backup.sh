#!/usr/bin/env bash
# On the production server, nightly as root: put an encrypted copy of
# everything the server owns in the outbox, for the backup machine to fetch
# (fetch-backup.sh). Encrypted to a public key: this machine can't read its
# own backups. See deploy/backup/README.md.
set -euo pipefail
umask 027

DATA=${DATA:-/opt/schlift/shared/data}
ROOT=${ROOT:-/opt/schlift-backup}
OUTBOX=$ROOT/outbox
RECIPIENT=$ROOT/recipient.txt
# The tree is hard-linked, so this has to be on the data's filesystem.
WORK=$(mktemp -d "$ROOT/work.XXXXXX")

say() { "$ROOT/say.sh" "$1" || true; }
finish() {
	local code=$?
	rm -rf "$WORK"
	[ "$code" = 0 ] || say "🔴 Backup: production couldn't make tonight's. See: journalctl -u schlift-backup"
}
trap finish EXIT

# The ledger's files, and the old telemetry's (telemetry/, rows no longer in
# the database). The first never change once written, but compaction swaps
# them for others. Those there before and after the database is copied, together,
# hold every file the copied index names. One it doesn't name is copied too: it
# is there because it holds events the index lacks (Ledger::reconcile).
link_files() {
	local trees=() tree
	for tree in events heart_rate telemetry; do
		[ ! -d "$DATA/$tree" ] || trees+=("$tree")
	done
	[ "${#trees[@]}" -gt 0 ] || return 0
	(cd "$DATA" && find "${trees[@]}" -name '*.parquet' -print0 2>/dev/null) |
		while IFS= read -r -d '' file; do
			[ -e "$WORK/files/$file" ] && continue
			mkdir -p "$WORK/files/$(dirname "$file")"
			# Gone since it was listed: compacted, and its replacement is
			# in the second pass.
			ln "$DATA/$file" "$WORK/files/$file" || [ ! -e "$DATA/$file" ]
		done
}
mkdir -p "$WORK/files"
link_files
sqlite3 -readonly "$DATA/server.sqlite" ".timeout 30000" ".backup '$WORK/server.sqlite'"
link_files
[ "$(sqlite3 "$WORK/server.sqlite" 'PRAGMA integrity_check')" = ok ]

# Every file the copied index names is in hand.
sqlite3 "$WORK/server.sqlite" "SELECT DISTINCT 'events/'||file FROM event_files UNION SELECT DISTINCT 'heart_rate/'||file FROM heart_rate_files" |
	while IFS= read -r file; do
		[ -e "$WORK/files/$file" ] || { echo "missing $file" >&2 && exit 1; }
	done

encrypt() { # from, to
	mkdir -p "$(dirname "$2")"
	age -R "$RECIPIENT" -o "$2.tmp" "$1"
	touch -r "$1" "$2.tmp"
	mv "$2.tmp" "$2"
}
mkdir -p "$OUTBOX/files"
# A file is encrypted once and stays as it is, so the backup machine fetches
# it once: until it is newer than its copy, a telemetry archive that a
# deleted account was taken out of.
(cd "$WORK/files" && find . -type f -printf '%P\0') | while IFS= read -r -d '' file; do
	[ -e "$OUTBOX/files/$file.age" ] && [ ! "$WORK/files/$file" -nt "$OUTBOX/files/$file.age" ] && continue
	encrypt "$WORK/files/$file" "$OUTBOX/files/$file.age"
done
# Ones the ledger no longer has go from here too; the nights already
# fetched keep theirs. Not a telemetry archive: nothing removes one, so one
# that is gone was lost, and the copy here stays.
(cd "$OUTBOX/files" && find . -type f -printf '%P\0') | while IFS= read -r -d '' file; do
	[ -e "$WORK/files/${file%.age}" ] && continue
	case "$file" in
	telemetry/*) say "🔴 Backup: production has lost $file. Its backup is kept." ;;
	*) rm "$OUTBOX/files/$file" ;;
	esac
done
find "$OUTBOX/files" -mindepth 1 -type d -empty -delete

(cd "$WORK" && sha256sum server.sqlite && cd files && find . -type f -printf '%P\0' | sort -z | xargs -0r sha256sum) >"$WORK/SHA256SUMS"
zstd -q --rm "$WORK/server.sqlite"
encrypt "$WORK/server.sqlite.zst" "$OUTBOX/server.sqlite.zst.age"
encrypt "$WORK/SHA256SUMS" "$OUTBOX/SHA256SUMS.age"
# What the kernel recorded (deploy/guard), out of reach of whoever was here.
# The log grows while it is read, which tar says with a 1: what it held when
# it was opened is all here. Anything worse is still a failure.
audit_log() {
	local code=0
	tar -C /var/log --warning=no-file-changed -cf - audit || code=$?
	[ "$code" -le 1 ]
}
audit_log | zstd -q | age -R "$RECIPIENT" -o "$OUTBOX/audit.tar.zst.age.tmp"
mv "$OUTBOX/audit.tar.zst.age.tmp" "$OUTBOX/audit.tar.zst.age"
# Last: a fetch takes the stamp for the whole being here.
date +%s >"$OUTBOX/STAMP.tmp"
mv "$OUTBOX/STAMP.tmp" "$OUTBOX/STAMP"
chgrp -R schlift-backup "$OUTBOX"
chmod -R g+rX,o= "$OUTBOX"

# The two machines watch each other: this one notices fetches that stop.
last=$(stat -c %Y "$ROOT/fetched/last" 2>/dev/null || stat -c %Y "$RECIPIENT")
if [ $(($(date +%s) - last)) -gt $((50 * 3600)) ]; then
	say "🔴 Backup: the backup machine hasn't fetched one in two days."
fi
used=$(df --output=pcent "$DATA" | tail -1 | tr -dc 0-9)
[ "$used" -lt 80 ] || say "🟠 Production's disk is ${used}% full."
echo "backup made: $(find "$OUTBOX" -type f | wc -l) files, $(du -sh "$OUTBOX" | cut -f1)"
