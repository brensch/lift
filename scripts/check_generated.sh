#!/usr/bin/env bash
# Is the committed generated code what its sources generate today? Runs the
# make targets named and fails if they change a file.
#
#   scripts/check_generated.sh proto-dart bridge proto-web
#
# copy.dart and the sounds have their own checks (gen_copy.py --check,
# sync_sounds.py --check), which need no toolchain.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

GENERATED=(app/lib/gen app/native/src/frb_generated.rs web/src/gen)

[ $# -gt 0 ] || {
	sed -n '2,5p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
	exit 2
}
[ -z "$(git status --porcelain -- "${GENERATED[@]}")" ] || {
	echo "commit or undo the changes to generated code first" >&2
	exit 1
}
make --no-print-directory "$@" "FLUTTER=$(command -v flutter || echo "$HOME/flutter-sdk/bin/flutter")" \
	"DART=$(command -v dart || echo "$HOME/flutter-sdk/bin/dart")"
stale="$(git status --porcelain -- "${GENERATED[@]}")"
[ -z "$stale" ] || {
	echo "$stale"
	echo "Generated code is out of date: run 'make $*' and commit the result." >&2
	exit 1
}
