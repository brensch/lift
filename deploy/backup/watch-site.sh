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
# Every five minutes: is production's guard (deploy/guard) still looking?
if [ $((10#$(date +%M) % 5)) = 0 ]; then
	rm -f "$ROOT/GUARD"
	rsync -e "ssh -F $ROOT/ssh_config" schlift-backup@prod:/GUARD "$ROOT/GUARD" 2>/dev/null || true
	if [ $(($(date +%s) - $(cat "$ROOT/GUARD" 2>/dev/null || echo 0))) -lt 600 ]; then
		[ ! -e "$ROOT/guard-silent" ] || "$ROOT/say.sh" "🟢 Production's guard is looking again."
		rm -f "$ROOT/guard-silent"
	elif [ ! -e "$ROOT/guard-silent" ]; then
		"$ROOT/say.sh" "🔴 Production's guard has gone quiet: nobody is watching that machine. A fault, or someone turned it off."
		touch "$ROOT/guard-silent"
	fi
fi

if up; then
	[ "$failures" -lt 3 ] || "$ROOT/say.sh" "🟢 Schlift is back, after about $failures minutes."
	echo 0 >"$STATE"
else
	failures=$((failures + 1))
	echo "$failures" >"$STATE"
	[ "$failures" != 3 ] || "$ROOT/say.sh" "🔴 Schlift is down: three checks in a row failed."
fi
