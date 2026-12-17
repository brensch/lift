#!/usr/bin/env bash
# On the backup machine, nightly: fetch the outbox into a directory named by
# the date. A file that hasn't changed since the night before is the same
# file on disk, so thirty nights take little more than one. It can't read
# any of it: the key is the owner's. See deploy/backup/README.md.
set -euo pipefail
umask 077

ROOT=${ROOT:-/opt/schlift-backup}
NIGHTS=$ROOT/nights
KEEP=${KEEP:-30}
SOURCE=${SOURCE:-schlift-backup@prod:/}

say() { "$ROOT/say.sh" "$1" || true; }
trap '[ $? = 0 ] || say "🔴 Backup: tonight'"'"'s fetch failed. See: journalctl -u schlift-backup-fetch"' EXIT

mkdir -p "$NIGHTS"
rm -rf "$NIGHTS"/*.partial
tonight=$NIGHTS/$(date +%F)
previous=$(find "$NIGHTS" -mindepth 1 -maxdepth 1 -type d -name '????-??-??' ! -path "$tonight" | sort | tail -1)
# Times compared to the nanosecond: encrypted files of a kind are often the
# same size, and one taken for another would be last night's.
rsync -rt --modify-window=-1 --timeout=120 ${previous:+--link-dest="$previous"} "$SOURCE" "$tonight.partial/"

[ -s "$tonight.partial/STAMP" ] || { echo "production has made no backup yet" >&2 && exit 1; }
age=$(($(date +%s) - $(cat "$tonight.partial/STAMP")))
[ "$age" -lt $((26 * 3600)) ] || { echo "the newest backup is $((age / 3600)) hours old" >&2 && exit 1; }
[ -s "$tonight.partial/server.sqlite.zst.age" ]
# Old telemetry is kept for good: an archive the night before had and
# tonight's hasn't is carried on, so no night's going takes the last copy.
if [ -n "$previous" ] && [ -d "$previous/files/telemetry" ]; then
	mkdir -p "$tonight.partial/files/telemetry"
	rsync -a --ignore-existing --link-dest="$previous/files/telemetry/" \
		"$previous/files/telemetry/" "$tonight.partial/files/telemetry/"
fi
rm -rf "$tonight"
mv "$tonight.partial" "$tonight"

# Only a good night makes an old one go.
find "$NIGHTS" -mindepth 1 -maxdepth 1 -type d -name '????-??-??' | sort | head -n -"$KEEP" | xargs -r rm -rf
used=$(df --output=pcent "$NIGHTS" | tail -1 | tr -dc 0-9)
[ "$used" -lt 80 ] || say "🟠 The backup machine's disk is ${used}% full."
echo "fetched $tonight: $(find "$tonight" -type f | wc -l) files; $(du -sh "$NIGHTS" | cut -f1) for every night"
