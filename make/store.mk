# Store assets: capture raw screenshots locally (emulator + seeded backend),
# frame them, and push listing text + images via .github/workflows/store-assets.yml.
# See docs/releasing.md → "Store listing and screenshots".

STORE_BACKEND_DATA_DIR ?= .tmp/store-backend/data
STORE_BACKEND_LOG ?= .tmp/store-backend/backend.log
STORE_BACKEND_PID ?= .tmp/store-backend/backend.pid
STORE_RAW_DIR ?= store/screenshots/raw
STORE_VENV ?= .tmp/store-venv

.PHONY: store-capture store-shoot store-backend-start store-backend-stop store-frame store-check web-preview web-assets status-bars cut-release

STORE_SCENES ?= store/scenes.yaml

# store-backend-start: a throwaway backend with dev login and every account
# in $(STORE_SCENES), on the usual :50051. Fresh data every run.
store-backend-start:
	@bash -ec '\
		$(MAKE) store-backend-stop >/dev/null; \
		if (exec 3<>/dev/tcp/127.0.0.1/50051) 2>/dev/null; then echo "port 50051 is in use (make dev?): stop it first"; exit 1; fi; \
		rm -rf "$(STORE_BACKEND_DATA_DIR)"; mkdir -p "$(STORE_BACKEND_DATA_DIR)"; \
		cargo build --bin schlift --features test-auth; \
		DATA_DIR="$(STORE_BACKEND_DATA_DIR)" SEED_SCENES="$(STORE_SCENES)" PORT=50051 \
		WEBAUTHN_RP_ID=schlift.com WEBAUTHN_RP_ORIGIN=https://schlift.com \
		nohup target/debug/schlift > "$(STORE_BACKEND_LOG)" 2>&1 & \
		echo $$! > "$(STORE_BACKEND_PID)"; \
		for i in $$(seq 1 600); do grep -q "Server listening" "$(STORE_BACKEND_LOG)" 2>/dev/null && break; sleep 0.1; done; \
		grep -q "Server listening" "$(STORE_BACKEND_LOG)" || { echo "backend did not start; see $(STORE_BACKEND_LOG)"; exit 1; }; \
		echo "store backend up (pid $$(cat $(STORE_BACKEND_PID)), $(STORE_SCENES) seeded)"; \
	'

store-backend-stop:
	@bash -ec '\
		if [ -f "$(STORE_BACKEND_PID)" ]; then \
			pid=$$(cat "$(STORE_BACKEND_PID)"); kill "$$pid" >/dev/null 2>&1 || true; rm -f "$(STORE_BACKEND_PID)"; \
			echo "store backend stopped"; \
		fi; \
	'

# store-capture: build the app, then shoot every scene in $(STORE_SCENES)
# (app/integration_test/store_shots_test.dart) → store/screenshots/raw/store_<shot>.png.
# store-shoot: the same with the app already built, so a changed scene file
# is retaken in seconds. STORE_SHOTS=home,solo retakes only those.
store-capture:
	FLUTTER="$(FLUTTER)" bash scripts/run_e2e.sh --build-only store_shots
	$(MAKE) store-shoot

store-shoot:
	@rm -f app/test_screenshots/store_*.png app/test_screenshots/store_*.json  # a run's leftovers would be copied as slides
	$(MAKE) store-backend-start
	STORE_SCENES="$(STORE_SCENES)" STORE_SHOTS="$(STORE_SHOTS)" FLUTTER="$(FLUTTER)" XVFB="$(XVFB)" \
		bash scripts/store_shoot.sh; rc=$$?; $(MAKE) store-backend-stop; exit $$rc
	@mkdir -p "$(STORE_RAW_DIR)"
	@cp app/test_screenshots/store_*.png app/test_screenshots/store_*.json "$(STORE_RAW_DIR)"/
	@scripts/prune_store_shots.sh
	@echo "raw screenshots updated in $(STORE_RAW_DIR) — review, then commit"

# store-frame: render the framed store images locally (same script CI runs).
store-frame:
	@[ -x "$(STORE_VENV)/bin/python" ] || { python3 -m venv "$(STORE_VENV)" && "$(STORE_VENV)/bin/pip" install --quiet playwright pyyaml && "$(STORE_VENV)/bin/python" -m playwright install chromium; }
	"$(STORE_VENV)/bin/python" scripts/frame_store_screenshots.py

# Google Sans Flex (OFL), the Pixel's face, for the status bars' clock.
GOOGLE_SANS_FLEX = https://github.com/google/fonts/raw/main/ofl/googlesansflex/GoogleSansFlex%5BROND,opsz,slnt,wdth,wght%5D.ttf

# status-bars: redraw store/art/status_*.svg (scripts/status_bars.py), the
# status bars over the store captures' top band.
status-bars:
	@[ -x "$(STORE_VENV)/bin/python" ] || python3 -m venv "$(STORE_VENV)"
	@"$(STORE_VENV)/bin/python" -c "import fontTools" 2>/dev/null || "$(STORE_VENV)/bin/pip" install --quiet fonttools
	@[ -f .tmp/fonts/GoogleSansFlex.ttf ] || { mkdir -p .tmp/fonts && curl -fsSL -o .tmp/fonts/GoogleSansFlex.ttf "$(GOOGLE_SANS_FLEX)"; }
	"$(STORE_VENV)/bin/python" scripts/status_bars.py

# web-preview: retake the picture of the dashboard the home page shows
# (web/public/dashboard-preview.png) from a running `make run-frontend`.
web-preview:
	@[ -x "$(STORE_VENV)/bin/python" ] || { python3 -m venv "$(STORE_VENV)" && "$(STORE_VENV)/bin/pip" install --quiet playwright pyyaml && "$(STORE_VENV)/bin/python" -m playwright install chromium; }
	"$(STORE_VENV)/bin/python" scripts/capture_web_preview.py

# web-assets: the website's small pictures and fonts (scripts/web_assets.py),
# to commit. After retaking a store capture or the dashboard's picture.
web-assets:
	@[ -x "$(STORE_VENV)/bin/python" ] || python3 -m venv "$(STORE_VENV)"
	@"$(STORE_VENV)/bin/python" -c "import brotli, fontTools, PIL, yaml" 2>/dev/null || "$(STORE_VENV)/bin/pip" install --quiet brotli fonttools pillow pyyaml
	"$(STORE_VENV)/bin/python" scripts/web_assets.py

# store-check: the listing-text, release-notes and change log checks CI runs.
store-check:
	python3 scripts/check_store_text.py
	python3 scripts/check_release_notes.py
	python3 scripts/changes.py check

# cut-release VERSION=x.y.z: file what has landed (changes/next.md) under the
# release about to be tagged, and draft its store notes. See docs/releasing.md.
cut-release:
	@[ -n "$(VERSION)" ] || { echo "usage: make cut-release VERSION=x.y.z"; exit 1; }
	python3 scripts/changes.py cut "$(VERSION)"
