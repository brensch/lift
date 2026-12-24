#!/usr/bin/env bash
# Installs Bun, and the formatters, linters and generators that are not part
# of a language toolchain, at pinned versions, into .tools/bin (gitignored). CI and local
# runs both use this, so "passes here" means "passes there".
#
#   scripts/install_tools.sh          install whatever is missing
#   scripts/install_tools.sh bun      only the tools named
#   scripts/install_tools.sh --force  reinstall everything
#
# Toolchain-provided tools are not handled here: dart format / flutter
# analyze (Flutter SDK), cargo fmt / clippy (rustup), oxlint / prettier
# (web/package.json).
#
# To bump a tool: change its version, run with --print-checksums, paste the
# new hashes below.
set -euo pipefail

RUFF_VERSION=0.16.8
SHELLCHECK_VERSION=0.11.0
SHFMT_VERSION=3.14.1
KTLINT_VERSION=1.8.0
SWIFTFORMAT_VERSION=0.63.0
SWIFTLINT_VERSION=0.65.1
BUF_VERSION=1.64.0
ZIZMOR_VERSION=1.33.1
# The background security scans (.github/workflows/security.yml).
CARGO_DENY_VERSION=0.22.3
CARGO_FUZZ_VERSION=0.13.2
OSV_SCANNER_VERSION=2.8.1
GITLEAKS_VERSION=8.30.1
# The generator of the Rust ↔ Dart bridge (scripts/check_generated.sh): the
# version the crate is pinned to.
FRB_CODEGEN_VERSION=2.13.0
# What web/ is installed, built, tested and served with: here, in CI and in
# the production build.
BUN_VERSION=1.4.5

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TOOLS="$ROOT/.tools"
BIN="$TOOLS/bin"
FORCE=0
PRINT=0
ONLY=()
for arg in "$@"; do
	case "$arg" in
	--force) FORCE=1 ;;
	--print-checksums)
		PRINT=1
		FORCE=1
		;;
	-*)
		echo "unknown argument: $arg" >&2
		exit 2
		;;
	*) ONLY+=("$arg") ;;
	esac
done

os="$(uname -s)"
arch="$(uname -m)"
if [ "$os" != "Linux" ]; then
	cat >&2 <<-EOF
		This installer fetches Linux binaries. On macOS install the same versions with:
		  brew install oven-sh/bun/bun ruff shellcheck shfmt ktlint swiftformat swiftlint buf zizmor
		and put them on PATH; scripts/lint.sh falls back to PATH.
	EOF
	missing=0
	for tool in bun ruff shellcheck shfmt ktlint swiftformat swiftlint buf zizmor; do
		if ! command -v "$tool" >/dev/null 2>&1; then
			echo "missing: $tool" >&2
			missing=1
		fi
	done
	exit "$missing"
fi
case "$arch" in
x86_64)
	ruff_asset="ruff-x86_64-unknown-linux-gnu.tar.gz"
	zizmor_asset="zizmor-x86_64-unknown-linux-gnu.tar.gz"
	musl=x86_64-unknown-linux-musl
	osv_asset="osv-scanner_linux_amd64"
	gitleaks_arch=x64
	shellcheck_asset="shellcheck-v${SHELLCHECK_VERSION}.linux.x86_64.tar.xz"
	shfmt_asset="shfmt_v${SHFMT_VERSION}_linux_amd64"
	swiftformat_asset="swiftformat_linux.zip"
	swiftlint_asset="swiftlint_linux_amd64.zip"
	buf_asset="buf-Linux-x86_64"
	frb_target="x86_64-unknown-linux-gnu"
	bun_dir="bun-linux-x64"
	;;
aarch64 | arm64)
	ruff_asset="ruff-aarch64-unknown-linux-gnu.tar.gz"
	zizmor_asset="zizmor-aarch64-unknown-linux-gnu.tar.gz"
	musl=aarch64-unknown-linux-musl
	osv_asset="osv-scanner_linux_arm64"
	gitleaks_arch=arm64
	shellcheck_asset="shellcheck-v${SHELLCHECK_VERSION}.linux.aarch64.tar.xz"
	shfmt_asset="shfmt_v${SHFMT_VERSION}_linux_arm64"
	swiftformat_asset="swiftformat_linux_aarch64.zip"
	swiftlint_asset="swiftlint_linux_arm64.zip"
	buf_asset="buf-Linux-aarch64"
	frb_target="aarch64-unknown-linux-musl"
	bun_dir="bun-linux-aarch64"
	;;
*)
	echo "unsupported architecture: $arch" >&2
	exit 1
	;;
esac

# sha256 of each downloaded asset, keyed by file name. Only x86_64 is
# recorded (CI and the dev box), and arm64 for Bun, which the production build
# runs there. For the others on arm64, run --print-checksums once and add the
# hashes.
declare -A SHA256=(
	["bun-linux-x64.zip"]="94559b3b528995a49452f9f2404cec74f2efd7d06e0a000a8cd214b02c3666eb"
	["bun-linux-aarch64.zip"]="18656a3bf0ea5641f5796ae4213b75255579a70a0fded2f337933785568cdf84"
	["ruff-x86_64-unknown-linux-gnu.tar.gz"]="c4a8c7c152532bcb7e7ede4bd6ccd440dcacddffcdcdd79b90090ac6021f41c2"
	["shellcheck-v0.11.0.linux.x86_64.tar.xz"]="8c3be12b05d5c177a04c29e3c78ce89ac86f1595681cab149b65b97c4e227198"
	["shfmt_v3.14.1_linux_amd64"]="76e77641faa025814b77f153b29796b8e6fa2fca03e0c76a691608b86c7ea7bf"
	["ktlint"]="a3fd620207d5c40da6ca789b95e7f823c54e854b7fade7f613e91096a3706d75"
	["swiftformat_linux.zip"]="b4a3cbb8c852a0baaf9adf853e221ff1dabf921a3d8957a602e0bda3af8470f1"
	["swiftlint_linux_amd64.zip"]="caeed6f4a679c35539ffaf124f6c4ab4a8416917f7d8796279dc52b74026059d"
	["zizmor-x86_64-unknown-linux-gnu.tar.gz"]="3e6a301c7a820a2501915f5a9de8c0486da82bdec7965f068477538a98743d43"
	["cargo-deny-0.22.3-x86_64-unknown-linux-musl.tar.gz"]="f035cdae94653ba549241b4ef9e442b35649e9f7f5c1ee462381571763a9ff8c"
	["cargo-fuzz-0.13.2-x86_64-unknown-linux-musl.tar.gz"]="b5b704018b63e0f151c17a057ac53b5111e1db545d1b9f72fee79f08a545931c"
	["osv-scanner_linux_amd64"]="57f5f728d1d2e5fe74c38e9e900d3ce707316b206360cfc3a798eb997d183b1f"
	["gitleaks_8.30.1_linux_x64.tar.gz"]="551f6fc83ea457d62a0d98237cbad105af8d557003051f41f3e7ca7b3f2470eb"
	["buf-Linux-x86_64"]="ce39d3b9b8cad23f75b8f6645605055fbe9760f81571c1d10a7928602bce601c"
	["flutter_rust_bridge_codegen-x86_64-unknown-linux-gnu-v2.13.0.tgz"]="1bb088e6ea42782848ea6507ab745371dbde58c83abef137d3e1e68ce510d45b"
)

mkdir -p "$BIN" "$TOOLS/dl"

fetch() { # url
	local url="$1" name
	name="$(basename "$url")"
	local out="$TOOLS/dl/$name"
	curl -fsSL --retry 3 -o "$out" "$url"
	local got
	got="$(sha256sum "$out" | cut -d' ' -f1)"
	if [ "$PRINT" = 1 ]; then
		echo "	[\"$name\"]=\"$got\"" >&2
	elif [ "${SHA256[$name]:-}" != "$got" ]; then
		echo "checksum mismatch for $name: got $got, want ${SHA256[$name]:-<none recorded>}" >&2
		rm -f "$out"
		exit 1
	fi
	echo "$out"
}

have() { # name version-marker: installed already, or not asked for
	[ ${#ONLY[@]} -eq 0 ] || [[ " ${ONLY[*]} " == *" $1 "* ]] || return 0
	[ "$FORCE" = 0 ] && [ -x "$BIN/$1" ] && [ -f "$TOOLS/$1.version" ] && [ "$(cat "$TOOLS/$1.version")" = "$2" ]
}
done_with() { echo "$2" >"$TOOLS/$1.version" && echo "installed $1 $2"; }

if ! have bun "$BUN_VERSION"; then
	f="$(fetch "https://github.com/oven-sh/bun/releases/download/bun-v${BUN_VERSION}/${bun_dir}.zip")"
	unzip -q -o "$f" -d "$TOOLS/dl"
	install -m 0755 "$TOOLS/dl/$bun_dir/bun" "$BIN/bun"
	done_with bun "$BUN_VERSION"
fi

if ! have ruff "$RUFF_VERSION"; then
	f="$(fetch "https://github.com/astral-sh/ruff/releases/download/${RUFF_VERSION}/${ruff_asset}")"
	tar -xzf "$f" -C "$TOOLS/dl"
	install -m 0755 "$TOOLS/dl/${ruff_asset%.tar.gz}/ruff" "$BIN/ruff"
	done_with ruff "$RUFF_VERSION"
fi

if ! have shellcheck "$SHELLCHECK_VERSION"; then
	f="$(fetch "https://github.com/koalaman/shellcheck/releases/download/v${SHELLCHECK_VERSION}/${shellcheck_asset}")"
	tar -xJf "$f" -C "$TOOLS/dl"
	install -m 0755 "$TOOLS/dl/shellcheck-v${SHELLCHECK_VERSION}/shellcheck" "$BIN/shellcheck"
	done_with shellcheck "$SHELLCHECK_VERSION"
fi

if ! have shfmt "$SHFMT_VERSION"; then
	f="$(fetch "https://github.com/mvdan/sh/releases/download/v${SHFMT_VERSION}/${shfmt_asset}")"
	install -m 0755 "$f" "$BIN/shfmt"
	done_with shfmt "$SHFMT_VERSION"
fi

# ktlint is a self-executing jar: needs a JRE on PATH (the Android build
# already requires a JDK).
if ! have ktlint "$KTLINT_VERSION"; then
	f="$(fetch "https://github.com/pinterest/ktlint/releases/download/${KTLINT_VERSION}/ktlint")"
	install -m 0755 "$f" "$BIN/ktlint"
	done_with ktlint "$KTLINT_VERSION"
fi

if ! have swiftformat "$SWIFTFORMAT_VERSION"; then
	f="$(fetch "https://github.com/nicklockwood/SwiftFormat/releases/download/${SWIFTFORMAT_VERSION}/${swiftformat_asset}")"
	rm -rf "$TOOLS/dl/swiftformat" && mkdir -p "$TOOLS/dl/swiftformat"
	unzip -q -o "$f" -d "$TOOLS/dl/swiftformat"
	install -m 0755 "$(find "$TOOLS/dl/swiftformat" -type f -name 'swiftformat*' | head -1)" "$BIN/swiftformat"
	done_with swiftformat "$SWIFTFORMAT_VERSION"
fi

if ! have swiftlint "$SWIFTLINT_VERSION"; then
	f="$(fetch "https://github.com/realm/SwiftLint/releases/download/${SWIFTLINT_VERSION}/${swiftlint_asset}")"
	rm -rf "$TOOLS/dl/swiftlint" && mkdir -p "$TOOLS/dl/swiftlint"
	unzip -q -o "$f" -d "$TOOLS/dl/swiftlint"
	install -m 0755 "$(find "$TOOLS/dl/swiftlint" -type f -name 'swiftlint*' | head -1)" "$BIN/swiftlint"
	done_with swiftlint "$SWIFTLINT_VERSION"
fi

if ! have zizmor "$ZIZMOR_VERSION"; then
	f="$(fetch "https://github.com/zizmorcore/zizmor/releases/download/v${ZIZMOR_VERSION}/${zizmor_asset}")"
	tar -xzf "$f" -C "$TOOLS/dl"
	install -m 0755 "$TOOLS/dl/zizmor" "$BIN/zizmor"
	done_with zizmor "$ZIZMOR_VERSION"
fi

if ! have buf "$BUF_VERSION"; then
	f="$(fetch "https://github.com/bufbuild/buf/releases/download/v${BUF_VERSION}/${buf_asset}")"
	install -m 0755 "$f" "$BIN/buf"
	done_with buf "$BUF_VERSION"
fi

if ! have flutter_rust_bridge_codegen "$FRB_CODEGEN_VERSION"; then
	f="$(fetch "https://github.com/fzyzcjy/flutter_rust_bridge/releases/download/v${FRB_CODEGEN_VERSION}/flutter_rust_bridge_codegen-${frb_target}-v${FRB_CODEGEN_VERSION}.tgz")"
	tar -xzf "$f" -C "$TOOLS/dl"
	install -m 0755 "$TOOLS/dl/flutter_rust_bridge_codegen" "$BIN/flutter_rust_bridge_codegen"
	done_with flutter_rust_bridge_codegen "$FRB_CODEGEN_VERSION"
fi

if ! have cargo-deny "$CARGO_DENY_VERSION"; then
	f="$(fetch "https://github.com/EmbarkStudios/cargo-deny/releases/download/${CARGO_DENY_VERSION}/cargo-deny-${CARGO_DENY_VERSION}-${musl}.tar.gz")"
	tar -xzf "$f" -C "$TOOLS/dl"
	install -m 0755 "$TOOLS/dl/cargo-deny-${CARGO_DENY_VERSION}-${musl}/cargo-deny" "$BIN/cargo-deny"
	done_with cargo-deny "$CARGO_DENY_VERSION"
fi

if ! have cargo-fuzz "$CARGO_FUZZ_VERSION"; then
	f="$(fetch "https://github.com/rust-fuzz/cargo-fuzz/releases/download/${CARGO_FUZZ_VERSION}/cargo-fuzz-${CARGO_FUZZ_VERSION}-${musl}.tar.gz")"
	tar -xzf "$f" -C "$TOOLS/dl"
	install -m 0755 "$(find "$TOOLS/dl" -type f -name cargo-fuzz | head -1)" "$BIN/cargo-fuzz"
	done_with cargo-fuzz "$CARGO_FUZZ_VERSION"
fi

if ! have osv-scanner "$OSV_SCANNER_VERSION"; then
	f="$(fetch "https://github.com/google/osv-scanner/releases/download/v${OSV_SCANNER_VERSION}/${osv_asset}")"
	install -m 0755 "$f" "$BIN/osv-scanner"
	done_with osv-scanner "$OSV_SCANNER_VERSION"
fi

if ! have gitleaks "$GITLEAKS_VERSION"; then
	f="$(fetch "https://github.com/gitleaks/gitleaks/releases/download/v${GITLEAKS_VERSION}/gitleaks_${GITLEAKS_VERSION}_linux_${gitleaks_arch}.tar.gz")"
	tar -xzf "$f" -C "$TOOLS/dl" gitleaks
	install -m 0755 "$TOOLS/dl/gitleaks" "$BIN/gitleaks"
	done_with gitleaks "$GITLEAKS_VERSION"
fi

rm -rf "$TOOLS/dl"
