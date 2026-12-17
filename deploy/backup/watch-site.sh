#!/usr/bin/env bash
# On the backup machine, every minute: is Schlift up, for the website and
# for the apps (which connect straight to 8443)? Says so once when it has
# failed three times running, and once when it is back.
set -euo pipefail
ROOT=${ROOT:-/opt/schlift-backup}
STATE=$ROOT/site-failures
failures=$(cat "$STATE" 2>/dev/null || echo 0)

up() {
	curl -fsS -m 15 -o /dev/null https://schlift.com/api/health &&
		curl -sS -m 15 -o /dev/null https://schlift.com:8443/
}
if up; then
	[ "$failures" -lt 3 ] || "$ROOT/say.sh" "🟢 Schlift is back, after about $failures minutes."
	echo 0 >"$STATE"
else
	failures=$((failures + 1))
	echo "$failures" >"$STATE"
	[ "$failures" != 3 ] || "$ROOT/say.sh" "🔴 Schlift is down: three checks in a row failed."
fi
