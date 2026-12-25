#!/usr/bin/env bash
# The Wear rig: a phone emulator and a Wear OS emulator running this repo's
# debug apps, with the watch's heart rate flowing to the phone, and checks of
# what the phone wrote to Health Connect. "Wear rig" in docs/android_dev.md.
#
#   wear-rig.sh start          AVDs, emulators, backend, both debug apps, relay
#   wear-rig.sh relay          carry messages between the apps (start runs it)
#   wear-rig.sh hr [seconds]   a changing heart rate on the watch's sensor
#   wear-rig.sh health-check [since ms]
#                              what the app wrote to Health Connect, checked
#   wear-rig.sh workout        start home's workout, lift a set on the watch
#   wear-rig.sh kill-check     workouts ended and the app killed while it
#                              saves: is the save whole, and after the app
#                              is opened again?
#   wear-rig.sh login [name]   Dev Name Login on the phone
#   wear-rig.sh texts phone|watch
#                              what is on the screen, with where to tap it
#   wear-rig.sh tap phone|watch <text>
#   wear-rig.sh status | screenshot [name] | stop
#   wear-rig.sh ci             start, sign up, a workout with heart rate
#                              ended from the watch and checked in Health
#                              Connect, then kill-check: what CI runs
#
# The phone and the watch are not paired: that needs Play Services and the
# Wear OS companion app, so a Google account. The debug builds' relay
# (DebugWearRelay.kt, DebugRelay.kt) stands in for Play Services' Data
# Layer: each app writes what it would send to logcat, and `relay` hands it
# to the other's debug receiver, which gives it to the same handler as the
# Data Layer.
#
# Only the emulators this starts are touched: every adb call names its
# serial, and nothing is installed on, killed on or stopped on an emulator
# that isn't running this rig's AVD.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
SDK=${ANDROID_SDK:-$HOME/android-sdk}
ADB=$SDK/platform-tools/adb
EMULATOR=$SDK/emulator/emulator
AVDMANAGER=$SDK/cmdline-tools/latest/bin/avdmanager
SDKMANAGER=$SDK/cmdline-tools/latest/bin/sdkmanager
FLUTTER=${FLUTTER:-$HOME/flutter-sdk/bin/flutter}
# An adb server this starts never connects to devices it finds on the network.
export ADB_MDNS_AUTO_CONNECT=0
# Where avdmanager writes the AVDs and the emulator finds them: said, not
# left to each tool's default (newer ones differ; CI's runner sets its own).
export ANDROID_AVD_HOME=${ANDROID_AVD_HOME:-$HOME/.android/avd}

PHONE_PORT=${RIG_PHONE_PORT:-5560}
WEAR_PORT=${RIG_WEAR_PORT:-5562}
PHONE=emulator-$PHONE_PORT
WEAR=emulator-$WEAR_PORT
PHONE_AVD=${RIG_PHONE_AVD:-lift_rig_phone}
WEAR_AVD=${RIG_WEAR_AVD:-lift_rig_wear}
PHONE_IMAGE='system-images;android-34;google_apis;x86_64'
WEAR_IMAGE='system-images;android-34;android-wear;x86_64'
# The rig's own backend, beside any other on 50051: the phone's
# localhost:50051 (where the debug app looks) is mapped to it.
BACKEND_PORT=${RIG_BACKEND_PORT:-50061}
STATE=$ROOT/.tmp/wear-rig

PKG=com.brensch.schlift.debug
PHONE_ACTIVITY=$PKG/com.brensch.schlift.MainActivity
WEAR_ACTIVITY=$PKG/com.brensch.schlift.wear.MainActivity
PHONE_RELAY=$PKG/com.brensch.schlift.wearbridge.DebugWearRelayReceiver
WEAR_RELAY=$PKG/com.brensch.schlift.wear.DebugRelayReceiver
HEALTH_CHECK=$PKG/com.brensch.schlift.health.DebugHealthCheckActivity
PHONE_APK=$ROOT/app/build/app/outputs/flutter-apk/app-debug.apk
WEAR_APK=$ROOT/app/build/wear/outputs/apk/debug/wear-debug.apk
PROTO=(python3 -I "$ROOT/scripts/wear_rig_proto.py")

# Health Connect's permissions for the debug app: what it writes, and what
# its rig reader (DebugHealthCheckActivity) reads back.
HEALTH_PERMISSIONS=(
	READ_EXERCISE WRITE_EXERCISE READ_HEART_RATE WRITE_HEART_RATE
	READ_ACTIVE_CALORIES_BURNED WRITE_ACTIVE_CALORIES_BURNED
	WRITE_TOTAL_CALORIES_BURNED READ_RESTING_HEART_RATE READ_WEIGHT
)

log() { printf '[wear-rig] %s\n' "$*" >&2; }
die() {
	log "$*"
	exit 1
}

# adb on one of the rig's emulators, never reading this script's stdin.
on() {
	local serial=$1
	shift
	"$ADB" -s "$serial" "$@" </dev/null
}

now_ms() { date +%s%3N; }

# Whether SERIAL is up and running AVD.
running() {
	local serial=$1 avd=$2 name
	name=$(on "$serial" emu avd name 2>/dev/null | head -n 1 | tr -d '\r') || return 1
	[ "$name" = "$avd" ]
}

# Stops unless SERIAL is running the rig's AVD: guards every install and kill.
ours() {
	running "$1" "$2" || die "$1 is not running $2: not touching it"
}

images() {
	local image
	for image in "$PHONE_IMAGE" "$WEAR_IMAGE"; do
		if [ ! -d "$SDK/${image//;//}" ]; then
			log "installing $image"
			# yes dies of SIGPIPE once sdkmanager stops reading: not a failure.
			{ yes || true; } | "$SDKMANAGER" "$image" >/dev/null
		fi
	done
}

# Creates AVD from IMAGE if it is missing. The data partitions are what the
# apps need and no more; the watch gets the emulator's heart-rate sensor.
avd() {
	local avd=$1 image=$2 device=$3 data=$4 ram=$5 config
	config=$ANDROID_AVD_HOME/$avd.avd/config.ini
	mkdir -p "$ANDROID_AVD_HOME"
	if ! "$EMULATOR" -list-avds | grep -qx "$avd"; then
		log "creating AVD $avd"
		printf 'no\n' | "$AVDMANAGER" create avd -n "$avd" -k "$image" -d "$device" >/dev/null
	fi
	sed -i \
		-e '/^disk.dataPartition.path/d' -e '/^sdcard.size/d' \
		-e 's/^hw.sdCard=.*/hw.sdCard=no/' \
		-e "s/^disk.dataPartition.size=.*/disk.dataPartition.size=$data/" \
		-e "s/^hw.ramSize=.*/hw.ramSize=$ram/" \
		-e 's/^hw.sensors.heart_rate=.*/hw.sensors.heart_rate=yes/' \
		"$config"
}

boot() {
	local avd=$1 port=$2 serial=emulator-$2
	if running "$serial" "$avd"; then
		log "$serial already running $avd"
		return
	fi
	if on "$serial" get-state >/dev/null 2>&1; then
		die "$serial is taken by another emulator: set RIG_PHONE_PORT / RIG_WEAR_PORT"
	fi
	mkdir -p "$STATE"
	log "booting $avd as $serial"
	# RIG_WIPE=1: as if new, apps and accounts gone (ci on a reused AVD).
	local wipe=()
	[ "${RIG_WIPE:-0}" = 1 ] && wipe=(-wipe-data)
	nohup "$EMULATOR" @"$avd" -port "$port" -no-window -no-audio -no-boot-anim \
		"${wipe[@]}" -no-snapshot -gpu swiftshader_indirect -camera-back none -camera-front none \
		>"$STATE/$avd.log" 2>&1 &
	echo $! >"$STATE/$avd.pid"
}

wait_boot() {
	local serial=$1 i
	for i in $(seq 1 180); do
		if [ "$(on "$serial" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; then
			log "$serial booted"
			return
		fi
		sleep 2
		[ "$i" = 180 ] && die "$serial did not boot"
	done
}

# Animations off (uiautomator and screenshots need them still), the screen
# kept on and unlocked.
settle() {
	local serial=$1 scale
	for scale in window_animation_scale transition_animation_scale animator_duration_scale; do
		on "$serial" shell settings put global "$scale" 0
	done
	on "$serial" shell svc power stayon true
	on "$serial" shell settings put system screen_off_timeout 2147483647
	on "$serial" shell input keyevent KEYCODE_WAKEUP
	on "$serial" shell wm dismiss-keyguard >/dev/null 2>&1 || true
}

backend() {
	local pid
	mkdir -p "$STATE/data"
	if [ -f "$STATE/backend.pid" ] && pid=$(cat "$STATE/backend.pid") && kill -0 "$pid" 2>/dev/null; then
		log "backend already running (pid $pid) on $BACKEND_PORT"
	else
		if (exec 3<>"/dev/tcp/127.0.0.1/$BACKEND_PORT") 2>/dev/null; then
			die "port $BACKEND_PORT is in use: set RIG_BACKEND_PORT"
		fi
		log "building the backend"
		(cd "$ROOT" && cargo build -q --bin schlift --features test-auth)
		log "starting the backend on $BACKEND_PORT"
		(
			cd "$ROOT"
			PORT=$BACKEND_PORT DATA_DIR="$STATE/data" LEDGER_QUIET_MS=1000 \
				nohup target/debug/schlift >"$STATE/backend.log" 2>&1 &
			echo $! >"$STATE/backend.pid"
		)
		local i
		for i in $(seq 1 60); do
			curl -fsS "http://127.0.0.1:$BACKEND_PORT/api/health" >/dev/null 2>&1 && break
			sleep 1
			[ "$i" = 60 ] && die "backend did not come up: $STATE/backend.log"
		done
	fi
	on "$PHONE" reverse tcp:50051 "tcp:$BACKEND_PORT" >/dev/null
}

build() {
	if [ "${RIG_SKIP_BUILD:-0}" = 1 ]; then
		log "RIG_SKIP_BUILD=1: installing the APKs already built"
		return
	fi
	log "building the phone's debug app"
	(cd "$ROOT/app" && "$FLUTTER" build apk --debug --target-platform android-x64 >"$STATE/phone-build.log" 2>&1) ||
		die "phone build failed: $STATE/phone-build.log"
	log "building the watch's debug app"
	local javac
	javac=$(readlink -f "$(command -v javac)") || die "no javac: install a JDK 21+"
	(cd "$ROOT/app/android" && JAVA_HOME=$(dirname "$(dirname "$javac")") ./gradlew -q :wear:assembleDebug >"$STATE/wear-build.log" 2>&1) ||
		die "watch build failed: $STATE/wear-build.log"
}

install() {
	ours "$PHONE" "$PHONE_AVD"
	ours "$WEAR" "$WEAR_AVD"
	log "installing on $PHONE and $WEAR"
	on "$PHONE" install -r -g "$PHONE_APK" >/dev/null
	on "$WEAR" install -r -g "$WEAR_APK" >/dev/null
	local permission
	for permission in "${HEALTH_PERMISSIONS[@]}"; do
		on "$PHONE" shell pm grant "$PKG" "android.permission.health.$permission" 2>/dev/null ||
			log "could not grant $permission"
	done
	on "$PHONE" shell am broadcast -n "$PHONE_RELAY" --ez on true >/dev/null
	on "$WEAR" shell am broadcast -n "$WEAR_RELAY" --ez on true >/dev/null
}

launch() {
	on "$PHONE" shell am start -n "$PHONE_ACTIVITY" >/dev/null
	on "$WEAR" shell am start -n "$WEAR_ACTIVITY" >/dev/null
}

relay_running() {
	local pid
	[ -f "$STATE/relay.pid" ] && pid=$(cat "$STATE/relay.pid") && kill -0 "$pid" 2>/dev/null
}

relay_background() {
	if relay_running; then
		log "relay already running"
		return
	fi
	setsid nohup "$0" relay >"$STATE/relay.log" 2>&1 </dev/null &
	echo $! >"$STATE/relay.pid"
	log "relay running: $STATE/relay.log"
}

# One direction: each OUT line FROM writes under SchliftRelay goes to the
# receiver on TO, its parts put back together first.
relay_one_way() {
	local from=$1 to=$2 receiver=$3 name=$4 since
	local -A parts=()
	local kind id part count path chunk data summary
	since=$(on "$from" shell "date '+%m-%d %H:%M:%S.000'" | tr -d '\r')
	on "$from" logcat -v raw -T "$since" -s SchliftRelay:I |
		while read -r kind id part count path chunk; do
			[ "$kind" = OUT ] || continue
			parts[$id]="${parts[$id]:-}$chunk"
			[ "$part" = "$count" ] || continue
			data=${parts[$id]}
			unset "parts[$id]"
			on "$to" shell am broadcast -n "$receiver" --es path "$path" --es data "$data" >/dev/null
			summary=""
			case "$path" in
			/schlift/phone/snapshot)
				printf '%s\n' "$data" >"$STATE/last-snapshot.b64"
				summary=$("${PROTO[@]}" snapshot "$data")
				;;
			/schlift/wear/sensor_batch)
				summary=$("${PROTO[@]}" sensor-batch "$data" |
					jq -c '{workout_id, n: (.samples | length), bpm: ([.samples[][1]] | [min, max])}')
				;;
			esac
			printf '%s %s %s %s\n' "$(date +%T)" "$name" "$path" "$summary"
		done
}

relay() {
	ours "$PHONE" "$PHONE_AVD"
	ours "$WEAR" "$WEAR_AVD"
	trap 'kill 0' EXIT
	relay_one_way "$WEAR" "$PHONE" "$PHONE_RELAY" watch→phone &
	relay_one_way "$PHONE" "$WEAR" "$WEAR_RELAY" phone→watch &
	wait
}

# A lifter's heart rate on the watch's sensor: up while a set is lifted,
# down over the rest after it, a little noise on top, a new reading each
# second. The watch app reads it like a real watch's sensor.
hr() {
	local seconds=${1:-0} t=0 bpm
	ours "$WEAR" "$WEAR_AVD"
	echo $$ >"$STATE/hr.pid"
	log "heart rate on $WEAR (${seconds}s; 0 is until stopped)"
	while [ "$seconds" = 0 ] || [ "$t" -lt "$seconds" ]; do
		bpm=$(awk -v t="$t" -v r="$RANDOM" 'BEGIN {
			c = t % 120
			if (c < 40) { b = 95 + 55 * (c / 40) ^ 0.7 }
			else { b = 100 + 50 * exp(-(c - 40) / 25) }
			printf "%d", b + (r % 7) - 3
		}')
		on "$WEAR" emu sensor set heart-rate "$bpm" >/dev/null
		t=$((t + 1))
		sleep 1
	done
}

# What the app has in Health Connect since SINCE_MS, as JSON on stdout.
health_read() {
	local since=$1 i out
	ours "$PHONE" "$PHONE_AVD"
	on "$PHONE" shell am start -W -n "$HEALTH_CHECK" --el since_ms "$since" >/dev/null
	for i in $(seq 1 30); do
		# Until it is written, cat's complaint comes back in its place.
		if out=$(on "$PHONE" exec-out run-as "$PKG" cat files/health-check.json 2>/dev/null) && [[ $out == "{"* ]]; then
			printf '%s\n' "$out"
			return
		fi
		sleep 1
		[ "$i" = 30 ] && die "no answer from $HEALTH_CHECK"
	done
}

# The verdict on one workout in Health Connect's JSON: the latest session's,
# or WORKOUT_ID's. Prints a report; returns 0 only when the workout is there
# whole (session, calories and heart rate together, in its time range).
verdict() {
	local json=$1 workout=${2:-}
	printf '%s' "$json" | jq -r --arg workout "$workout" --arg expect_hr "${RIG_EXPECT_HR:-1}" '
		def fmt: (. / 1000 | strflocaltime("%H:%M:%S"));
		if .error then "ERROR \(.error)" else
		(if $workout == "" then (.sessions | max_by(.startMs) | .clientRecordId // "" | ltrimstr("schlift_workout_"))
		 else $workout end) as $id
		| ("schlift_workout_" + $id) as $cid
		| [.sessions[] | select(.clientRecordId == $cid)] as $s
		| [.calories[] | select(.clientRecordId == $cid + ":active")] as $c
		| [.heartRate[] | select((.clientRecordId // "") | startswith($cid + ":hr:"))] as $h
		| [$h[].samples[]] as $samples
		| ($s[0] // {}) as $session
		| [$samples[] | select(.[0] < $session.startMs or .[0] > $session.endMs)] as $outside
		| [
			"workout \($id)",
			"  sessions: \($s | length)" + (if $session.startMs then
				"  \($session.startMs | fmt)–\($session.endMs | fmt) (\((($session.endMs - $session.startMs) / 60000 * 10 | round) / 10) min)  type \($session.exerciseType)  title \($session.title | tojson)" else "" end),
			"  active calories: \($c | length) record(s)" + (if ($c | length) > 0 then
				"  \($c[0].kcal | . * 10 | round / 10) kcal  same range as the session: \($c[0].startMs == $session.startMs and $c[0].endMs == $session.endMs)" else "" end),
			"  heart rate: \($h | length) record(s), \($samples | length) samples" + (if ($samples | length) > 0 then
				"  \([$samples[][1]] | min)–\([$samples[][1]] | max) bpm  \($samples | min_by(.[0])[0] | fmt)–\($samples | max_by(.[0])[0] | fmt)  outside the session: \($outside | length)  records ending after it: \([$h[] | select(.endMs > $session.endMs)] | length)" else "" end),
			(if ($s | length) == 1 and ($session.title // "") != "" and $session.exerciseType == 70
				and ($c | length) == 1 and $c[0].kcal > 0
				and (($samples | length) > 0 or $expect_hr == "0") and ($outside | length) == 0
			 then "WHOLE"
			 elif ($s | length) == 0 and ($c | length) == 0 and ($h | length) == 0 then "MISSING"
			 else "PARTIAL" end)
		] | .[] end'
}

health_check() {
	local since=${1:-${RIG_SINCE_MS:-$(($(now_ms) - 6 * 3600 * 1000))}} json report
	json=$(health_read "$since")
	printf '%s\n' "$json" >"$STATE/health-check.json"
	report=$(verdict "$json")
	printf '%s\n' "$report"
	[ "$(printf '%s\n' "$report" | tail -n 1)" = WHOLE ]
}

# The phone's workout under way, asked for as the watch asks (the phone
# answers only when it has one) and read from the snapshot it sends back.
current_snapshot() {
	local seen i
	seen=$(wc -l <"$STATE/relay.log")
	on "$PHONE" shell am broadcast -n "$PHONE_RELAY" --es path /schlift/wear/snapshot_request --es data - >/dev/null
	for i in $(seq 1 10); do
		if tail -n "+$((seen + 1))" "$STATE/relay.log" | grep -q /schlift/phone/snapshot; then
			"${PROTO[@]}" snapshot "$(cat "$STATE/last-snapshot.b64")"
			return
		fi
		sleep 1
	done
	die "the phone has no workout under way (or the relay is not running)"
}

kill_app() {
	local how=$1 task
	case "$how" in
	force-stop) on "$PHONE" shell am force-stop "$PKG" ;;
	remove-task)
		# What swiping it away in Recents does.
		task=$(on "$PHONE" shell am stack list | tr -d '\r' |
			sed -n "s/.*taskId=\([0-9]*\): $PKG\/.*/\1/p" | head -n 1)
		[ -n "$task" ] || die "no task of $PKG to remove"
		on "$PHONE" shell am stack remove "$task"
		;;
	*) die "RIG_KILL is force-stop or remove-task, not $how" ;;
	esac
}

# A new account's first workout opens on a tour of it, over the workout and
# in front of home once the workout has ended: skipped, if it shows.
skip_workout_tour() {
	local i t
	for i in 1 2 3 4 5; do
		t=$(texts phone) || t=
		if has Skip "$t"; then
			tap_exact Skip
		elif [ -n "$t" ]; then
			return
		fi
		sleep 2
	done
	die "the workout's tour did not close"
}

# Starts the workout home offers (the phone on its home screen) and lifts
# its first set from the watch: the rep circle tapped to start it and again
# to finish it.
workout() {
	local size x y
	ours "$WEAR" "$WEAR_AVD"
	tap_scrolling Start
	sleep 6
	skip_workout_tour
	size=$(on "$WEAR" shell wm size | tr -d '\r' | sed 's/.* //')
	x=$((${size%x*} * 86 / 100))
	y=$((${size#*x} * 63 / 100))
	on "$WEAR" shell input tap "$x" "$y"
	sleep 10
	on "$WEAR" shell input tap "$x" "$y"
	sleep 3
	current_snapshot
}

# For each delay in RIG_KILL_DELAYS (ms): a workout started (`workout`),
# then kill_once. The save takes the phone well under a second, so the
# delays that land in it are few; several make one likely. Fails if any
# workout ended without reaching Health Connect whole.
kill_check() {
	local delay result failed=0 summary=""
	for delay in ${RIG_KILL_DELAYS:-60 90 120 150 200}; do
		workout >/dev/null
		result=0
		kill_once "$delay" || result=$?
		case "$result" in
		0) summary+="${delay}ms: whole"$'\n' ;;
		2) summary+="${delay}ms: killed before the end was recorded"$'\n' ;;
		*)
			summary+="${delay}ms: NOT WHOLE"$'\n'
			failed=1
			;;
		esac
	done
	printf '%s' "$summary"
	return "$failed"
}

# Ends the workout under way the way the watch's End button does (an
# EndWorkoutIntent through the relay), then kills the phone app DELAY ms
# later (RIG_KILL: force-stop, or remove-task as a swipe away in Recents
# does), mid-save. Reports Health Connect straight after, and again once
# the app has been opened again. 0 whole, 2 killed before the end was
# recorded, 1 otherwise.
kill_once() {
	local delay=$1 how=${RIG_KILL:-force-stop} wait=${RIG_RELAUNCH_WAIT:-30}
	local snapshot workout started since ended after_kill after_open seen
	ours "$PHONE" "$PHONE_AVD"
	relay_running || die "the relay is not running: wear-rig.sh start"
	snapshot=$(current_snapshot)
	workout=$(jq -r .workout_id <<<"$snapshot")
	started=$(jq -r '.workout_started_at_ms // 0' <<<"$snapshot")
	[ -n "$workout" ] && [ "$(jq -r .state <<<"$snapshot")" != ALL_DONE ] ||
		die "no workout under way (last snapshot: $snapshot)"
	since=$((started - 60000))
	ended=$(now_ms)
	log "ending workout $workout from the watch, then $how after ${delay}ms"
	on "$PHONE" shell am broadcast -n "$PHONE_RELAY" --es path /schlift/wear/intent \
		--es data "$("${PROTO[@]}" end-intent "$workout" "$ended")" >/dev/null
	sleep "$(awk -v d="$delay" 'BEGIN { print d / 1000 }')"
	kill_app "$how"
	sleep 3
	log "Health Connect after the kill (the app's code not run since)"
	after_kill=$(verdict "$(health_read "$since")" "$workout")
	printf '%s\n' "$after_kill"
	log "opening the app again, then waiting ${wait}s"
	seen=$(wc -l <"$STATE/relay.log")
	on "$PHONE" shell am start -n "$PHONE_ACTIVITY" >/dev/null
	sleep "$wait"
	log "Health Connect after opening the app again"
	after_open=$(verdict "$(health_read "$since")" "$workout")
	printf '%s\n' "$after_open"
	# Asked as the watch asks, the phone answers with its workout under way,
	# if it has one.
	on "$PHONE" shell am broadcast -n "$PHONE_RELAY" --es path /schlift/wear/snapshot_request --es data - >/dev/null
	sleep 3
	if tail -n "+$((seen + 1))" "$STATE/relay.log" | grep "/schlift/phone/snapshot" |
		grep "\"workout_id\": \"$workout\"" | grep -vq ALL_DONE; then
		log "the workout is still under way: the kill came before the end was recorded; nothing to save yet"
		return 2
	fi
	# The phone tells the watch ALL_DONE once the end is in its account; a
	# kill straight after the end can come before it does.
	if grep -q "\"workout_id\": \"$workout\", \"state\": \"ALL_DONE\"" "$STATE/relay.log"; then
		log "the end was recorded (the phone sent the watch ALL_DONE)"
	fi
	log "after the kill: $(tail -n 1 <<<"$after_kill"); after opening again: $(tail -n 1 <<<"$after_open")"
	if [ "$(tail -n 1 <<<"$after_open")" = MISSING ]; then
		log "LOST: the workout ended but never reached Health Connect"
	fi
	[ "$(tail -n 1 <<<"$after_open")" = WHOLE ]
}

status() {
	local serial avd
	for serial in "$PHONE:$PHONE_AVD" "$WEAR:$WEAR_AVD"; do
		avd=${serial#*:}
		serial=${serial%%:*}
		if running "$serial" "$avd"; then echo "$serial: $avd"; else echo "$serial: not running"; fi
	done
	if [ -f "$STATE/backend.pid" ] && kill -0 "$(cat "$STATE/backend.pid")" 2>/dev/null; then
		echo "backend: 127.0.0.1:$BACKEND_PORT"
	else
		echo "backend: not running"
	fi
	if relay_running; then echo "relay: running ($STATE/relay.log)"; else echo "relay: not running"; fi
}

screenshot() {
	local name=${1:-rig} out
	mkdir -p "$STATE/screenshots"
	for out in "phone:$PHONE:$PHONE_AVD" "watch:$WEAR:$WEAR_AVD"; do
		IFS=: read -r label serial avd <<<"$out"
		ours "$serial" "$avd"
		on "$serial" exec-out screencap -p >"$STATE/screenshots/$name-$label.png"
		echo "$STATE/screenshots/$name-$label.png"
	done
}

# The serial and AVD of `phone` or `watch`.
device() {
	case "$1" in
	phone) echo "$PHONE $PHONE_AVD" ;;
	watch) echo "$WEAR $WEAR_AVD" ;;
	*) die "phone or watch, not $1" ;;
	esac
}

# Every text and description on WHO's screen, one per line, with the centre
# of its box: `x y text`.
texts() {
	local serial avd
	read -r serial avd <<<"$(device "$1")"
	ours "$serial" "$avd"
	on "$serial" exec-out uiautomator dump /dev/tty |
		grep -o '<node [^>]*>' |
		sed -n 's/.*text="\([^"]*\)".*content-desc="\([^"]*\)".*bounds="\[\([0-9]*\),\([0-9]*\)\]\[\([0-9]*\),\([0-9]*\)\]".*/\3 \4 \5 \6 \1\2/p' |
		awk '$5 != "" { x = int(($1 + $3) / 2); y = int(($2 + $4) / 2); $1 = $2 = $3 = $4 = ""; sub(/^ +/, ""); print x, y, $0 }'
}

# Taps the first thing on WHO's screen whose text or description has TEXT.
tap() {
	local who=$1 text=$2 serial avd x y _
	read -r serial avd <<<"$(device "$who")"
	read -r x y _ <<<"$(texts "$who" | grep -F -m 1 -- "$text")"
	[ -n "$y" ] || die "no \"$text\" on the $who's screen"
	on "$serial" shell input tap "$x" "$y"
}

# Dev Name Login as NAME, a new account each time by default.
login() {
	local name=${1:-rig$(date +%m%d%H%M%S)} x y
	ours "$PHONE" "$PHONE_AVD"
	# The last text field on the sign-in screen is Dev Name Login's.
	read -r x y <<<"$(fields | tail -n 1)"
	[ -n "$y" ] || die "no text field on the phone's screen"
	on "$PHONE" shell input tap "$x" "$y"
	sleep 1
	on "$PHONE" shell input text "$name"
	on "$PHONE" shell input keyevent KEYCODE_ESCAPE
	sleep 1
	tap phone "Dev Login"
	log "signed in as $name"
}

# The centre of each text field on the phone's screen, `x y`, top to bottom.
fields() {
	on "$PHONE" exec-out uiautomator dump /dev/tty |
		grep -o '<node [^>]*class="android.widget.EditText"[^>]*>' |
		sed -n 's/.*bounds="\[\([0-9]*\),\([0-9]*\)\]\[\([0-9]*\),\([0-9]*\)\]".*/\1 \2 \3 \4/p' |
		awk '{ print int(($1 + $3) / 2), int(($2 + $4) / 2) }'
}

# Whether the phone's screen has something whose whole text is TEXT.
has() { grep -qE -- " $1\$" <<<"$2"; }

# Taps what on the phone's screen reads exactly TEXT, the last one if there
# are several.
tap_exact() {
	local x y _
	read -r x y _ <<<"$(texts phone | grep -E -- " $1\$" | tail -n 1)"
	[ -n "$y" ] || die "no \"$1\" on the phone's screen"
	on "$PHONE" shell input tap "$x" "$y"
}

# tap_exact, scrolling the phone's screen down until TEXT is on it.
tap_scrolling() {
	local text=$1 i
	for i in 1 2 3 4 5 6; do
		if texts phone | grep -qE -- " $text\$"; then
			tap_exact "$text"
			return
		fi
		on "$PHONE" shell input swipe 540 1800 540 900 300
		sleep 1
	done
	die "no \"$text\" on the phone's screen, scrolled to the end"
}

# A new account's first run, from the sign-in screen to home: a name, an
# icon, the intro pages, a program picked, the home tour skipped.
onboard() {
	local i t x y _ logins=0
	# From wherever sign-up is, the app maybe still starting (a CI runner is
	# slow): signed in whenever the sign-in screen shows, a few times at most.
	for i in $(seq 1 "${RIG_ONBOARD_TRIES:-60}"); do
		sleep 3
		# A dump fails now and then while the app starts: nothing read yet,
		# not the end of the run.
		t=$(texts phone) || t=
		# Home: its Start button and the More chip of the workouts.
		if has Start "$t" && has More "$t" && ! has Skip "$t"; then
			log "onboarded: on home"
			return
		elif has "Dev Login" "$t" && [ "$logins" -lt 3 ]; then
			logins=$((logins + 1))
			login "${1:-}"
			sleep 5
		elif grep -q "How do you identify" <<<"$t"; then
			# Any icon will do: the first one below the heading.
			read -r x y _ <<<"$(grep -vE "identify|hardest question" <<<"$t" | sed -n 2p)"
			on "$PHONE" shell input tap "$x" "$y"
			sleep 1
			tap_exact Next
		elif grep -q "Which looks most like you" <<<"$t"; then
			# Next waits for one of the two to be picked.
			tap_exact M
			sleep 1
			tap_exact Next
		elif has "Start lifting" "$t"; then
			tap_exact "Full Body"
			sleep 1
			tap_exact "Start lifting"
		elif has "Grant permissions" "$t"; then
			tap_exact "Grant permissions"
		elif has "Allow setting alarms and reminders" "$t"; then
			# Android's exact-alarm page (rest timers): on, then the app.
			tap_exact "Allow setting alarms and reminders"
			sleep 1
			on "$PHONE" shell am start -n "$PHONE_ACTIVITY" >/dev/null
		elif has "Get started" "$t"; then
			tap_exact "Get started"
		elif has "Allow all" "$t"; then
			# Health Connect's own screen: everything, then Allow.
			tap_exact "Allow all"
			sleep 1
			tap_exact Allow
		elif has "While using the app" "$t"; then
			tap_exact "While using the app"
		elif has Allow "$t"; then
			tap_exact Allow
		elif has "I'll pick my own" "$t"; then
			tap_exact "I'll pick my own"
		elif has Skip "$t"; then
			tap_exact Skip
		elif has Next "$t"; then
			tap_exact Next
		fi
	done
	screenshot onboard-stuck >/dev/null
	die "sign-up did not reach home: $STATE/screenshots/onboard-stuck-phone.png"
}

# Ends the workout under way as the watch's End button does.
end_from_watch() {
	local workout=$1
	on "$PHONE" shell am broadcast -n "$PHONE_RELAY" --es path /schlift/wear/intent \
		--es data "$("${PROTO[@]}" end-intent "$workout" "$(now_ms)")" >/dev/null
}

# What CI runs on a release: the rig started on fresh emulators, a new
# account, a workout with the watch's heart rate flowing for HR_SECONDS,
# ended from the watch, the summary's heart chart screenshotted and the
# save checked in Health Connect, then kill-check. Screenshots and logs are
# left in $STATE for CI to keep.
ci() {
	start
	sleep 10
	onboard
	checks
}

# ci's checks, from home on a rig already signed up.
checks() {
	local snapshot workout started seconds=${RIG_CI_HR_SECONDS:-90} failed=0
	screenshot home >/dev/null
	setsid nohup "$0" hr 0 >"$STATE/hr.log" 2>&1 </dev/null &
	workout >/dev/null
	snapshot=$(current_snapshot)
	workout=$(jq -r .workout_id <<<"$snapshot")
	started=$(jq -r '.workout_started_at_ms // 0' <<<"$snapshot")
	log "workout $workout under way; heart rate for ${seconds}s"
	sleep "$seconds"
	screenshot during >/dev/null
	grep -q /schlift/wear/sensor_batch "$STATE/relay.log" ||
		{
			log "FAIL: no heart rate reached the phone"
			failed=1
		}
	end_from_watch "$workout"
	sleep 8
	screenshot summary >/dev/null
	log "Health Connect after ending from the watch"
	health_check "$((started - 60000))" || {
		log "FAIL: the workout is not whole in Health Connect"
		failed=1
	}
	on "$PHONE" shell input keyevent KEYCODE_BACK
	sleep 3
	log "kill-check"
	kill_check || {
		log "FAIL: kill-check"
		failed=1
	}
	screenshot end >/dev/null
	[ "$failed" = 0 ] && log "PASS"
	return "$failed"
}

stop_pid() {
	local file=$1 pid
	if [ -f "$file" ]; then
		pid=$(cat "$file")
		kill -- "-$pid" 2>/dev/null || kill "$pid" 2>/dev/null || true
		rm -f "$file"
	fi
}

stop() {
	stop_pid "$STATE/relay.pid"
	stop_pid "$STATE/hr.pid"
	stop_pid "$STATE/backend.pid"
	if running "$PHONE" "$PHONE_AVD"; then on "$PHONE" emu kill >/dev/null || true; fi
	if running "$WEAR" "$WEAR_AVD"; then on "$WEAR" emu kill >/dev/null || true; fi
	rm -f "$STATE/$PHONE_AVD.pid" "$STATE/$WEAR_AVD.pid"
	log "stopped (the AVDs stay; delete them with avdmanager delete avd -n $PHONE_AVD / $WEAR_AVD)"
}

start() {
	mkdir -p "$STATE"
	images
	avd "$PHONE_AVD" "$PHONE_IMAGE" pixel_6 6G 3072M
	avd "$WEAR_AVD" "$WEAR_IMAGE" wearos_large_round 2G 2048
	# Everything compiled before the emulators boot, and Gradle's daemons
	# gone after: both at once starved CI's four cores until the runner
	# stopped answering.
	build
	log "building the backend"
	(cd "$ROOT" && cargo build -q --bin schlift --features test-auth) || die "backend build failed"
	(cd "$ROOT/app/android" && ./gradlew --stop >/dev/null 2>&1) || true
	boot "$PHONE_AVD" "$PHONE_PORT"
	boot "$WEAR_AVD" "$WEAR_PORT"
	wait_boot "$PHONE"
	wait_boot "$WEAR"
	settle "$PHONE"
	settle "$WEAR"
	backend
	install
	launch
	relay_background
	log "ready: sign in on the phone with Dev Name Login (a new name), start a workout"
}

case "${1:-}" in
start) start ;;
relay) relay ;;
hr) hr "${2:-${RIG_HR_SECONDS:-0}}" ;;
health-check) health_check "${2:-}" ;;
workout) workout ;;
kill-check) kill_check ;;
status) status ;;
screenshot) screenshot "${2:-}" ;;
texts) texts "${2:-phone}" ;;
tap) tap "${2:-}" "${3:-}" ;;
login) login "${2:-}" ;;
stop) stop ;;
ci) ci ;;
onboard) onboard "${2:-}" ;;
checks) checks ;;
*)
	sed -n '2,33p' "$0" | sed 's/^# \{0,1\}//'
	exit 2
	;;
esac
