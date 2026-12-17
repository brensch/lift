# Protobuf generation for every client but Android, whose Gradle build does
# its own (app/android/shared-proto).
# Split from the top-level Makefile; variables live there.

.PHONY: proto-dart proto-web proto-swift proto-all

proto-dart:
	@echo "=== Generating Dart protobuf files with buf ==="
	cd proto && PATH="$(HOME)/flutter-sdk/bin:$(HOME)/.pub-cache/bin:$$PATH" buf generate --template buf.gen.dart.yaml
	@# Descriptors nothing in the app reads.
	rm -f app/lib/gen/workout/v1/*.pbjson.dart app/lib/gen/workout/v1/settings.pbgrpc.dart
	@echo "Done. Generated files in app/lib/gen/"

# The watch uses only the wearable messages: wearable.proto and its imports.
WEARABLE_PROTOS := --path workout/v1/wearable.proto --path workout/v1/workout.proto --path workout/v1/settings.proto

proto-web:
	@echo "=== Generating web TypeScript protobuf files with buf ==="
	cd proto && buf generate --template buf.gen.yaml
	@echo "Done. Generated files in web/src/gen/"

proto-swift:
	@echo "=== Generating Swift protobuf files with buf ==="
	@mkdir -p app/ios/SchliftWatch/Generated
	cd proto && buf generate --template buf.gen.swift.yaml $(WEARABLE_PROTOS)
	@echo "Done. Generated files in app/ios/SchliftWatch/Generated/"

proto-all: proto-dart proto-web proto-swift
