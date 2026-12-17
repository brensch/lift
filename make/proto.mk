# Generated code: protobuf for every client but Android, whose Gradle build
# does its own (app/android/shared-proto), and the Rust ↔ Dart bridge. CI
# regenerates what is committed and fails if it differs
# (scripts/check_generated.sh).

.PHONY: proto-dart proto-web proto-swift proto-all bridge

# The pinned generators (scripts/install_lint_tools.sh), protoc_plugin at
# PROTOC_PLUGIN_VERSION, and the Flutter SDK.
GENERATE = PATH="$(CURDIR)/.tools/bin:$(dir $(FLUTTER)):$(HOME)/.pub-cache/bin:$$PATH"
PROTOC_PLUGIN_VERSION = 25.0.0

proto-dart:
	scripts/install_lint_tools.sh buf
	$(DART) pub global activate protoc_plugin $(PROTOC_PLUGIN_VERSION) >/dev/null
	cd proto && $(GENERATE) buf generate --template buf.gen.dart.yaml
	@# Descriptors nothing in the app reads.
	rm -f app/lib/gen/workout/v1/*.pbjson.dart app/lib/gen/workout/v1/settings.pbgrpc.dart

proto-web:
	scripts/install_lint_tools.sh buf
	[ -d web/node_modules ] || (cd web && npm ci --no-audit --no-fund)
	cd proto && $(GENERATE) buf generate --template buf.gen.yaml

# The watch uses only the wearable messages: wearable.proto and its imports.
# Needs protoc-gen-swift; not committed, CI generates it before an iOS build.
proto-swift:
	@mkdir -p app/ios/SchliftWatch/Generated
	cd proto && $(GENERATE) buf generate --template buf.gen.swift.yaml \
		--path workout/v1/wearable.proto --path workout/v1/workout.proto --path workout/v1/settings.proto

proto-all: proto-dart proto-web proto-swift

# After changing app/native/src/api: app/lib/gen/native and
# app/native/src/frb_generated.rs.
bridge:
	scripts/install_lint_tools.sh flutter_rust_bridge_codegen
	cd app && $(GENERATE) flutter_rust_bridge_codegen generate
