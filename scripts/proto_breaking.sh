#!/usr/bin/env bash
# The protos against main's, by what is on the wire (buf's WIRE rules): a
# field renumbered, retyped or deleted without its number reserved breaks
# every event already stored and every app already out. A shape changed on
# purpose keeps the numbers and moves what is stored with a rewrite
# (core/AGENTS.md). Needs main in the history (CI: fetch-depth 0).
set -euo pipefail

cd "$(dirname "$0")/.."
BUF="$(realpath "${BUF:-.tools/bin/buf}")"
base="$(git merge-base HEAD "${BASE_REF:-origin/main}")"
git_dir="$(git rev-parse --path-format=absolute --git-common-dir)"
cd proto
"${BUF}" breaking --against "${git_dir}#ref=${base},subdir=proto" \
	--config '{"version":"v2","breaking":{"use":["WIRE"]}}'
echo "the protos read what main's wrote (against ${base:0:10})"
