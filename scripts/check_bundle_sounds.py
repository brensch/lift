#!/usr/bin/env python3
"""Check that every notification sound is in a built Android app bundle.

    python3 scripts/check_bundle_sounds.py app-release.aab

Only Dart names the sounds, so the resource shrinker sees no use for them
and drops them unless `res/raw/keep.xml` says to keep them. Android then
refuses every notification that has a sound, with nothing shown and nothing
in a debug build to notice (26.52.1 to 26.52.10 shipped so).
"""

from __future__ import annotations

import sys
import zipfile
from pathlib import Path

SOUNDS = Path(__file__).resolve().parent.parent / "app" / "assets" / "sounds"


def main() -> int:
    want = {f.name for f in SOUNDS.glob("sound_*.wav")}
    if not want:
        raise SystemExit(f"no sounds under {SOUNDS}")
    with zipfile.ZipFile(sys.argv[1]) as bundle:
        have = {
            name.removeprefix("base/res/raw/")
            for name in bundle.namelist()
            if name.startswith("base/res/raw/") and bundle.getinfo(name).file_size > 0
        }
    missing = sorted(want - have)
    if missing:
        print(f"missing from the bundle: {', '.join(missing)}")
        return 1
    print(f"all {len(want)} notification sounds are in the bundle")
    return 0


if __name__ == "__main__":
    sys.exit(main())
