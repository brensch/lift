#!/usr/bin/env bash
# Whatever this build records for an account must be read by the oldest app
# still let in. The core's API tests keep each account they make
# (KEPT_LOGS), and this build and that app's core say what they make of
# each: the two must be the same.
#
#   scripts/released_reads.sh [revision]
#
# The revision is the release servers ask for (MIN_APP_VERSION) unless given.
set -euo pipefail
cd "$(dirname "$0")/.."

oldest=$(sed -n 's/^MIN_APP_VERSION=//p' deploy/servers/production/schlift.env)
revision=${1:-v$oldest}
root=$PWD
work=$root/target/released
rm -rf "$work/src" "$work/logs"
mkdir -p "$work/src" "$work/logs"

KEPT_LOGS=$work/logs cargo test -q -p schlift-core --test api
git rev-parse -q --verify "$revision^{commit}" >/dev/null ||
	git fetch -q --depth 1 origin "refs/tags/$revision:refs/tags/$revision"
git archive "$revision" | tar -x -C "$work/src"
mkdir -p "$work/src/core/examples"
cp core/examples/reads.rs "$work/src/core/examples/reads.rs"

cargo run -q -p schlift-core --example reads -- "$work/logs" >"$work/this.txt"
(
	cd "$work/src"
	CARGO_TARGET_DIR=$work/target cargo run -q -p schlift-core --example reads -- "$work/logs"
) >"$work/then.txt"

[ -s "$work/this.txt" ] || {
	echo "no accounts were kept" >&2
	exit 1
}
diff "$work/then.txt" "$work/this.txt" || {
	echo "$revision (<) reads what this build (>) writes otherwise" >&2
	exit 1
}
echo "$(wc -l <"$work/this.txt") accounts, read the same by $revision"
