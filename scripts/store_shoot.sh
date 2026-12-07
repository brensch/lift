#!/usr/bin/env bash
# Take the store screenshots in store/scenes.yaml with the app already built
# by `scripts/run_e2e.sh --build-only` (`make store-shoot`; the backend is
# already up). The app is launched once per shot, all at once on one
# virtual display, each with a home of its own, so a run takes as long as
# its slowest shot.
#
#   STORE_SCENES  the scene file (default store/scenes.yaml)
#   STORE_SHOTS   comma-separated shot names: only these (default all)
#   E2E_TIMEOUT   seconds a launch may take (default 120)
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCENES="$(realpath "${STORE_SCENES:-$ROOT/store/scenes.yaml}")"
BIN="$ROOT/app/build/linux/x64/debug/bundle/schlift"
OUT="$ROOT/app/test_screenshots"
WORK="$ROOT/.tmp/store-shoot"
XVFB="${XVFB:-Xvfb}"

[ -x "$BIN" ] || {
	echo "no app built: run make store-capture" >&2
	exit 1
}
mkdir -p "$OUT" "$WORK"

display=90
while [ -e "/tmp/.X11-unix/X$display" ] || [ -e "/tmp/.X$display-lock" ]; do display=$((display + 1)); done
"$XVFB" ":$display" -screen 0 1280x1024x24 -nolisten tcp -nolisten unix >"$WORK/xvfb.log" 2>&1 &
xvfb=$!
trap 'kill $xvfb 2>/dev/null' EXIT
for _ in $(seq 50); do
	[ -e "/tmp/.X11-unix/X$display" ] && break
	sleep 0.1
done

# Every shot as "name account", those in STORE_SHOTS if it names any.
mapfile -t shots < <(awk '
	/^shots:/ { on = 1; next }
	on && /^ *- name:/ { name = $3 }
	on && /^ *account:/ { print name, $2 }
' "$SCENES")
want=",${STORE_SHOTS:-},"

pids=()
names=()
for line in "${shots[@]}"; do
	read -r name account <<<"$line"
	[ "$want" = ",," ] || [[ "$want" == *",$name,"* ]] || continue
	home="$WORK/$name"
	rm -rf -- "$home"
	mkdir -p "$home"
	env -u WAYLAND_DISPLAY HOME="$home" XDG_DATA_HOME="$home/data" \
		XDG_CONFIG_HOME="$home/config" XDG_CACHE_HOME="$home/cache" \
		DISPLAY=":$display" GDK_BACKEND=x11 E2E_SCENARIO=store_shots E2E_OUT="$OUT" \
		STORE_SCENES="$SCENES" STORE_ACCOUNT="$account" STORE_SHOTS="$name" \
		timeout "${E2E_TIMEOUT:-120}" "$BIN" >"$OUT/store_shoot.$name.log" 2>&1 &
	pids+=("$!")
	names+=("$name")
done
[ "${#names[@]}" -gt 0 ] || {
	echo "no shots in $SCENES match STORE_SHOTS=${STORE_SHOTS:-}" >&2
	exit 1
}

rc=0
for i in "${!names[@]}"; do
	wait "${pids[$i]}"
	got=$?
	if [ "$got" -ne 0 ]; then
		rc=1
		echo "capture failed for ${names[$i]} (exit $got): see $OUT/store_shoot.${names[$i]}.log"
	fi
done
exit "$rc"
