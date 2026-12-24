#!/usr/bin/env bash
# The package and secret scans of .github/workflows/security.yml, each into a
# SARIF file in the folder named (default .tmp/scans), for GitHub's Security
# tab. Says how much each found, never what: CI's logs are public. Findings
# don't fail it; a scanner that couldn't run does.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
export PATH="$PWD/.tools/bin:$PATH"
out="${1:-.tmp/scans}"
mkdir -p "$out"

# Runs a scanner whose exit code 1 means it found something.
scan() { # name, command...
	local name="$1" code=0
	shift
	"$@" 2>"$out/$name.log" || code=$?
	if [ "$code" -gt 1 ] || [ ! -s "$out/$name.sarif" ]; then
		echo "$name couldn't run (exit $code)" >&2
		tail -5 "$out/$name.log" >&2
		return 1
	fi
	echo "$name: $(jq '[.runs[].results | length] | add' "$out/$name.sarif") found"
}

# cargo-deny's exit code adds up which of its checks found something. Known
# holes and abandoned packages are osv-scanner's to say, so not twice.
deny() {
	cargo-deny --format sarif --all-features check advisories bans sources >"$out/deny.json" || true
	jq '.runs[].results |= map(select(.ruleId | IN("a:vulnerability", "a:unmaintained") | not))' \
		"$out/deny.json" >"$out/cargo-deny.sarif"
	rm "$out/deny.json"
}

scan osv-scanner osv-scanner scan source --format sarif --output-file "$out/osv-scanner.sarif" \
	--lockfile Cargo.lock --lockfile web/bun.lock --lockfile app/pubspec.lock \
	--lockfile deploy/servers/requirements.txt
scan cargo-deny deny
scan gitleaks gitleaks git --redact --no-banner --report-format sarif --report-path "$out/gitleaks.sarif" .
rm -f "$out"/*.log

# The files as the repo names them, not as this machine does.
for sarif in "$out"/*.sarif; do
	jq --arg root "$PWD/" '(.. | objects | select(has("artifactLocation")).artifactLocation.uri) |=
		(ltrimstr("file://") | ltrimstr($root))' "$sarif" >"$sarif.new"
	mv "$sarif.new" "$sarif"
done
