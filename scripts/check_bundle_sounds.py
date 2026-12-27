#!/usr/bin/env python3
"""Check that every notification sound is where a phone looks for it in a
built app: an Android bundle, or an iPhone's.

    python3 scripts/check_bundle_sounds.py app-release.aab
    python3 scripts/check_bundle_sounds.py Runner.app

Only Dart names the sounds, so the resource shrinker sees no use for them
and drops them unless `res/raw/keep.xml` says to keep them. Android then
refuses every notification that has a sound, with nothing shown and nothing
in a debug build to notice (26.52.1 to 26.52.10 shipped so). An iPhone looks
at the top of the app, and rings its own sound for one it can't find.
"""

from __future__ import annotations

import sys
import zipfile
from pathlib import Path

SOUNDS = Path(__file__).resolve().parent.parent / "app" / "assets" / "sounds"


def sounds_in(app: Path) -> set[str]:
    if app.is_dir():
        return {f.name for f in app.glob("sound_*.wav") if f.stat().st_size > 0}
    with zipfile.ZipFile(app) as bundle:
        return {
            name.removeprefix("base/res/raw/")
            for name in bundle.namelist()
            if name.startswith("base/res/raw/") and bundle.getinfo(name).file_size > 0
        }


def main() -> int:
    want = {f.name for f in SOUNDS.glob("sound_*.wav")}
    if not want:
        raise SystemExit(f"no sounds under {SOUNDS}")
    missing = sorted(want - sounds_in(Path(sys.argv[1])))
    if missing:
        print(f"missing from the app: {', '.join(missing)}")
        return 1
    print(f"all {len(want)} notification sounds are in the app")
    return 0


if __name__ == "__main__":
    sys.exit(main())
