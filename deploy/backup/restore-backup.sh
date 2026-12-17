#!/usr/bin/env bash
# Open one night's backup, with the owner's key, into a new directory laid
# out as the server's data/. Checks every file against the sums made on the
# server.
#
#   deploy/backup/restore-backup.sh <night> <key file> <new directory>
set -euo pipefail
night=$1 key=$2 to=$3
[ ! -e "$to" ] || { echo "$to is already there" >&2 && exit 1; }
umask 077
mkdir -p "$to"

open() { age -d -i "$key" "$1"; }
open "$night/server.sqlite.zst.age" | zstd -dq >"$to/server.sqlite"
(cd "$night/files" && find . -type f -name '*.age' -printf '%P\0') | while IFS= read -r -d '' file; do
	mkdir -p "$to/$(dirname "$file")"
	open "$night/files/$file" >"$to/${file%.age}"
done
open "$night/SHA256SUMS.age" | (cd "$to" && sha256sum --check --quiet --strict -)
[ "$(sqlite3 "$to/server.sqlite" 'PRAGMA integrity_check')" = ok ]
echo "restored to $to: $(sqlite3 "$to/server.sqlite" 'SELECT count(*) FROM users') accounts, $(find "$to" -name '*.parquet' | wc -l) ledger files"
