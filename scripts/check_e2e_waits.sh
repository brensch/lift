#!/usr/bin/env bash
# The e2e scenarios never sleep: an action waits for its target and for the
# app to go quiet, a check polls for what it expects, and time a scenario
# needs to pass is run on with Clock.advance. A fixed wait (a timed pump, a
# delay, a sleep) fails the lint: it is how a suite gets slow and flaky.
set -euo pipefail
cd "$(dirname "$0")/.."
found=$(git ls-files 'app/integration_test/*.dart' |
	xargs grep -nE 'pump\((const )?Duration\(|Future\.delayed|\bsleep\(|pumpAndSettle\(' || true)
if [ -n "$found" ]; then
	echo "$found"
	echo "Wait for a condition (Scenario.until / eventually / quiet, quietApp) or move the clock (Clock.advance); never for a while."
	exit 1
fi
