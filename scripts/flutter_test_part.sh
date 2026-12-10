#!/usr/bin/env bash
# One part of the app's Dart tests: `scripts/flutter_test_part.sh I N` runs
# every Nth test file from the Ith (0-based), largest files spread first.
# Flutter's own --total-shards splits the tests but still compiles every
# file in every shard, and compiling is most of the time.
#   scripts/flutter_test_part.sh dst   the daylight-saving tests, in a zone
#                                      that has it (the runner is UTC)
set -euo pipefail
cd "$(dirname "$0")/../app"
FLUTTER=${FLUTTER:-flutter}
if [ "${1:-}" = "dst" ]; then
	TZ=America/Los_Angeles exec "$FLUTTER" test --tags dst
fi
part=$1 parts=$2
mapfile -t files < <(git ls-files 'test/*_test.dart' | xargs wc -l | grep -v ' total$' | sort -rn | awk '{print $2}')
mine=()
for i in "${!files[@]}"; do
	[ $((i % parts)) -eq "$part" ] && mine+=("${files[$i]}")
done
echo "part $part of $parts: ${#mine[@]} files"
exec "$FLUTTER" test --exclude-tags dst "${mine[@]}"
