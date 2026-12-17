# Setting up this machine, and every test.

.PHONY: setup check-android-java test test-rust test-app test-web

# A fresh Ubuntu machine or a fresh worktree; run it again any time. Rust,
# Node and the Android SDK are not installed, only looked for.
APT_PACKAGES = cmake ninja-build clang lld libgtk-3-dev pkg-config protobuf-compiler curl git unzip xvfb openjdk-21-jdk
setup:
	@command -v cargo >/dev/null || { echo "Install Rust first: https://rustup.rs"; exit 1; }
	@command -v npm >/dev/null || { echo "Install Node.js 24 first: https://nodejs.org"; exit 1; }
	@dpkg -s $(APT_PACKAGES) >/dev/null 2>&1 || { sudo apt-get update && sudo apt-get install -y $(APT_PACKAGES); }
	@[ -d "$(HOME)/flutter-sdk" ] || git clone --depth 1 --branch $(FLUTTER_VERSION) https://github.com/flutter/flutter.git "$(HOME)/flutter-sdk"
	@$(FLUTTER) --version | grep -q "^Flutter $(FLUTTER_VERSION) " || { echo "$(HOME)/flutter-sdk is not Flutter $(FLUTTER_VERSION), the version CI uses"; exit 1; }
	@command -v cargo-watch >/dev/null || cargo install --locked cargo-watch
	cd app && $(FLUTTER) pub get
	cd web && npm ci --no-audit --no-fund
	$(MAKE) lint-tools check-android-java
	@[ "$$(node -p 'process.versions.node.split(".")[0]')" -ge 24 ] || echo "Node.js $$(node --version) is older than CI's 24: make test-web may not run"
	@[ -x "$(ADB)" ] || echo "No Android SDK at $(ANDROID_SDK): needed to build the Android apps"
	@echo "Ready: make dev, make test"

check-android-java:
	@bash -ec '\
		$(EXPORT_JAVA_HOME_FROM_JAVAC) \
		VERSION=$$("$$JAVA_HOME/bin/javac" -version 2>&1 | sed -E "s/^javac ([0-9]+).*/\1/"); \
		if [ "$$VERSION" -lt 21 ]; then \
			echo "The Android build needs JDK 21 or newer (its Java and Kotlin target 21); this is $$VERSION. Install openjdk-21-jdk."; \
			exit 1; \
		fi; \
	'

test: test-rust test-app test-web

test-rust:
	cargo test --workspace --all-targets

# Against the real core: the host build of app/native first. The `dst` ones
# need a zone with daylight saving, so run on their own in one.
test-app:
	cargo build -p schlift_native
	cd app && $(FLUTTER) test --exclude-tags dst
	cd app && TZ=America/Los_Angeles $(FLUTTER) test --tags dst

test-web:
	[ -d web/node_modules ] || (cd web && npm ci --no-audit --no-fund)
	cd web && npm run sync && npm test
