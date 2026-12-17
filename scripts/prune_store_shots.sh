#!/usr/bin/env bash
# Keep only the raw store shots something is made from. `make store-shoot`
# takes a whole screen for every scene, though some are there only for the
# widget drawn out of them (a `piece` in store/listing.yaml).
set -euo pipefail
cd "$(dirname "$0")/.."
for shot in store/screenshots/raw/store_*.png; do
	name=$(basename "$shot" .png)
	scene=${name#store_}
	# store_plates__plates.png is the piece plates.plates; a whole shot is a
	# slide, the source of a region, or what render_brand.py draws from.
	if grep -qE "piece: ${scene/__/\\.}\$|(file|image): $name\.png|region: $scene\." store/listing.yaml ||
		grep -qF "$name.png" scripts/render_brand.py; then
		continue
	fi
	echo "not used: $name"
	rm -f "$shot" "${shot%.png}.json"
done
