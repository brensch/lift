#!/bin/sh
# Runs a Flutter build backend with GIT_HASH in DART_DEFINES, so every build
# knows the commit it was made from without anyone passing --dart-define:
# flutter run, Xcode, CMake, CI. The app shows it in the menu and Build Info.
#
#   with_git_hash.sh <command> [args...]
#
# A non-empty GIT_HASH already in DART_DEFINES wins; an empty one (a CI job
# whose git refused the checkout, as on Play's 1.0.0) is replaced. GITHUB_SHA
# comes first because git in a container can refuse a checkout it doesn't own.
# DART_DEFINES is Flutter's: comma-separated, each entry base64 of KEY=VALUE.
# Android does the same in app/android/app/build.gradle.kts.
set -eu
set -f

hash=""
if [ -n "${GITHUB_SHA:-}" ]; then
	hash=$(printf '%s' "$GITHUB_SHA" | cut -c1-7)
else
	hash=$(git -C "$(dirname "$0")" rev-parse --short=7 HEAD 2>/dev/null || true)
fi

defines=""
has_hash=false
old_ifs=$IFS
IFS=,
for entry in ${DART_DEFINES:-}; do
	[ -n "$entry" ] || continue
	decoded=$(printf '%s' "$entry" | base64 -d 2>/dev/null || true)
	case "$decoded" in
	GIT_HASH=) continue ;;
	GIT_HASH=*) has_hash=true ;;
	esac
	defines="${defines:+$defines,}$entry"
done
IFS=$old_ifs

if [ "$has_hash" = false ] && [ -n "$hash" ]; then
	encoded=$(printf 'GIT_HASH=%s' "$hash" | base64 | tr -d '\n')
	defines="${defines:+$defines,}$encoded"
fi
DART_DEFINES=$defines
export DART_DEFINES
exec "$@"
