#!/usr/bin/env bash
# CI only: it rewrites the checkout's file times. A fresh checkout makes
# every file newer than any build, so cargo (and ninja, and cmake) rebuild
# all of this repo's own code even from a warm cache. A cached build dir
# records the commit it was built at (`--record DIR...`, run at the end of a
# job on main, before the cache is saved) as an empty directory,
# DIR/.source/<commit>: the Rust cache keeps directories but deletes loose
# files. Given those dirs, this sets every tracked file to an old time and
# the files changed since that commit back to now, so a build reuses what
# didn't change and rebuilds what did.
#
#   scripts/ci_mtimes.sh --record target     # after building, on main
#   scripts/ci_mtimes.sh target              # after restoring the cache
set -euo pipefail
cd "$(dirname "$0")/.."

if [ "${1:-}" = "--record" ]; then
	shift
	for dir in "$@"; do
		rm -rf "$dir/.source"
		mkdir -p "$dir/.source/$(git rev-parse HEAD)"
	done
	exit 0
fi

if [ -z "${CI:-}" ]; then
	echo "ci_mtimes.sh rewrites file times: CI only" >&2
	exit 1
fi

bases=()
for dir in "$@"; do
	for recorded in "$dir"/.source/*/; do
		[ -d "$recorded" ] && bases+=("$(basename "$recorded")")
	done
done
if [ "${#bases[@]}" -eq 0 ]; then
	echo "no cached build records its commit: everything builds"
	exit 0
fi

git ls-files -z | xargs -0 touch -c -h -d '2000-01-01 00:00:00'
for base in "${bases[@]}"; do
	if git cat-file -e "$base^{commit}" 2>/dev/null ||
		git fetch -q --no-tags --depth=1 origin "$base" 2>/dev/null; then
		count=$(git diff --name-only "$base" HEAD | wc -l)
		git diff -z --name-only "$base" HEAD | xargs -0 -r touch -c -h
		echo "cached build from ${base:0:8}: $count files changed since"
	else
		# The commit is gone (a force-push): trust nothing.
		git ls-files -z | xargs -0 touch -c -h
		echo "cached build from ${base:0:8}, which is gone: everything builds"
		exit 0
	fi
done
