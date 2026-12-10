#!/usr/bin/env bash
# The app reads the time only through its clock (app/lib/logic/clock.dart),
# so a test can move time on instead of waiting for it. A `DateTime.now()`
# anywhere else in the app (or its e2e scenarios) fails the lint.
set -euo pipefail
cd "$(dirname "$0")/.."
found=$(git ls-files 'app/lib/*.dart' 'app/integration_test/*.dart' |
	grep -v '^app/lib/gen/' |
	grep -v '^app/lib/logic/clock.dart$' |
	xargs grep -n 'DateTime\.now()' || true)
if [ -n "$found" ]; then
	echo "$found"
	echo "Read the time with Clock.now() / Clock.nowMs() (app/lib/logic/clock.dart), not DateTime.now()."
	exit 1
fi
