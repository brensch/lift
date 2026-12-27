#!/usr/bin/env bash
# One entry point for formatting and linting every language in the repo.
# CI runs exactly this, so a clean run here is a clean run there.
#
#   scripts/lint.sh fmt        [lang...]   rewrite files in place
#   scripts/lint.sh fmt-check  [lang...]   fail if anything would be rewritten
#   scripts/lint.sh lint       [lang...]   static analysis, warnings are errors
#   scripts/lint.sh check      [lang...]   fmt-check + lint (what CI enforces)
#
# Languages: dart rust web python shell kotlin swift proto workflows.
# Default: all.
#
# Generated code is excluded, and only generated code: app/lib/gen,
# web/src/gen, app/ios/SchliftWatch/Generated, the watches' WearCopy.kt
# and WatchCopy.swift, and Flutter's GeneratedPluginRegistrant. Everything else is held to the rules —
# fix the code, don't add an ignore.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

# Pinned tools first (scripts/install_tools.sh), then the usual homes of
# the toolchains on this project's machines, then PATH.
export PATH="$ROOT/.tools/bin:$PATH:$HOME/flutter-sdk/bin:$HOME/.cargo/bin"

ALL_LANGS=(dart rust web python shell kotlin swift proto workflows)

need() { # tool, how to get it
	if ! command -v "$1" >/dev/null 2>&1; then
		echo "missing tool: $1 — $2" >&2
		exit 127
	fi
}
need_pinned() { need "$1" "run scripts/install_tools.sh"; }

# Tracked files matching the given pathspecs, NUL-separated, minus generated code.
tracked() {
	git ls-files -z -- "$@" |
		grep -zv -e '^app/lib/gen/' -e '^web/src/gen/' -e '/Generated/' \
			-e 'GeneratedPluginRegistrant' -e '/WearCopy\.kt$' -e '/WatchCopy\.swift$' || true
}

# ── dart ──
dart_files() { tracked 'app/*.dart'; }
fmt_dart() {
	need dart "install the Flutter SDK"
	dart_files | xargs -0 -r dart format
}
fmt_check_dart() {
	need dart "install the Flutter SDK"
	dart_files | xargs -0 -r dart format --output=none --set-exit-if-changed
}
lint_dart() {
	python3 scripts/check_app_text.py
	need flutter "install the Flutter SDK"
	# cargokit's build tool (app/rust_builder) is its own package: analyzed
	# with the app, so its dependencies must be fetched too.
	(cd app/rust_builder/cargokit/build_tool && flutter pub get >/dev/null)
	(cd app && flutter analyze --fatal-infos --fatal-warnings)
	# The time only through the app's clock (a test moves it on).
	scripts/check_clock.sh
	# The e2e scenarios wait for conditions, never for a while.
	scripts/check_e2e_waits.sh
}

# ── rust ──
# fuzz/ is a workspace of its own.
fmt_rust() { cargo fmt --all && cargo fmt --manifest-path fuzz/Cargo.toml -p schlift-fuzz; }
fmt_check_rust() { cargo fmt --all -- --check && cargo fmt --manifest-path fuzz/Cargo.toml -p schlift-fuzz -- --check; }
lint_rust() { cargo clippy --workspace --all-targets -- -D warnings; }

# ── web (TypeScript / React) ──
web_run() { (cd web && bun run --silent "$@"); }
web_deps() {
	need_pinned bun
	(cd web && bun install --frozen-lockfile --silent)
}
fmt_web() { web_deps && web_run format; }
fmt_check_web() { web_deps && web_run format:check; }
lint_web() {
	# typecheck reads src/generated, which `sync` writes from the listing.
	web_deps && web_run lint && web_run sync && web_run typecheck
}

# ── python ──
fmt_python() {
	need_pinned ruff
	ruff format .
}
fmt_check_python() {
	need_pinned ruff
	ruff format --check .
}
lint_python() {
	need_pinned ruff
	ruff check .
}

# ── shell ──
shell_files() { tracked '*.sh'; }
fmt_shell() {
	need_pinned shfmt
	shell_files | xargs -0 -r shfmt -w
}
fmt_check_shell() {
	need_pinned shfmt
	shell_files | xargs -0 -r shfmt -d
}
lint_shell() {
	need_pinned shellcheck
	shell_files | xargs -0 -r shellcheck
}

# ── kotlin ──
kotlin_files() { tracked '*.kt' '*.kts'; }
fmt_kotlin() {
	need_pinned ktlint
	kotlin_files | xargs -0 -r ktlint --format
}
fmt_check_kotlin() {
	# ktlint's checker is its formatter: every rule is both.
	need_pinned ktlint
	kotlin_files | xargs -0 -r ktlint
}
lint_kotlin() { fmt_check_kotlin; }

# ── swift ──
swift_files() { tracked '*.swift'; }
fmt_swift() {
	need_pinned swiftformat
	swift_files | xargs -0 -r swiftformat
}
fmt_check_swift() {
	need_pinned swiftformat
	swift_files | xargs -0 -r swiftformat --lint
}
lint_swift() {
	need_pinned swiftlint
	# SourceKit ships with Xcode / a Swift toolchain, which a Linux box and the
	# CI runner do not have. Without it swiftlint still runs every rule that
	# works on syntax alone (nearly all); it says which it skipped.
	swift_files | SWIFTLINT_DISABLE_SOURCEKIT=1 xargs -0 -r swiftlint lint --strict --quiet
}

# ── proto ──
fmt_proto() {
	need_pinned buf
	(cd proto && buf format -w)
}
fmt_check_proto() {
	need_pinned buf
	(cd proto && buf format -d --exit-code)
}
lint_proto() {
	need_pinned buf
	(cd proto && buf lint)
}

# ── workflows (GitHub Actions) ──
# What an attack on CI goes through: permissions, secrets, caches, unpinned
# actions, inputs run as code.
fmt_workflows() { :; }
fmt_check_workflows() { :; }
lint_workflows() {
	[ "$(grep -h '^  FLUTTER_VERSION:' .github/workflows/*.yml | sort -u | wc -l)" = 1 ] || {
		echo "the workflows don't all use the same FLUTTER_VERSION" >&2
		return 1
	}
	need_pinned zizmor
	zizmor --offline --quiet --config .github/zizmor.yml .github/workflows
}

mode="${1:-}"
shift || true
case "$mode" in
fmt | fmt-check | lint | check) ;;
*)
	sed -n '2,12p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
	exit 2
	;;
esac

langs=("$@")
[ ${#langs[@]} -eq 0 ] && langs=("${ALL_LANGS[@]}")

failed=()
run() { # label, function
	echo "── $1"
	# On its own, its status read afterwards: called from an `if` (or `||`),
	# bash ignores `set -e` all the way down, and only the function's last
	# command would count.
	local status
	set +e
	(
		set -e
		"$2"
	)
	status=$?
	set -e
	if [ "$status" -ne 0 ]; then failed+=("$1"); fi
}
for lang in "${langs[@]}"; do
	case " ${ALL_LANGS[*]} " in
	*" $lang "*) ;;
	*)
		echo "unknown language: $lang (have: ${ALL_LANGS[*]})" >&2
		exit 2
		;;
	esac
	case "$mode" in
	fmt) run "fmt $lang" "fmt_$lang" ;;
	fmt-check) run "fmt-check $lang" "fmt_check_$lang" ;;
	lint) run "lint $lang" "lint_$lang" ;;
	check)
		run "fmt-check $lang" "fmt_check_$lang"
		run "lint $lang" "lint_$lang"
		;;
	esac
done

if [ ${#failed[@]} -gt 0 ]; then
	echo
	echo "FAILED: ${failed[*]}" >&2
	[ "$mode" != fmt ] && echo "Formatting failures are fixed by: scripts/lint.sh fmt" >&2
	exit 1
fi
echo
echo "ok"
