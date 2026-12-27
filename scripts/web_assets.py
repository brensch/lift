#!/usr/bin/env python3
"""Make the website's fonts and small pictures from the repo's big ones.

The site serves only what a page needs: each picture at the widths it is shown
at, as AVIF and as WebP for a browser without it, and each font cut to the
Latin letters, with the rest of the Latin alphabets in a second file a browser
fetches only for a name that uses them. Both are committed, so building the
site needs no image or font tools:

    web/src/assets/pictures/  from store/screenshots and web/public
    web/src/assets/fonts/     from app/assets/google_fonts, the app's own

Run it after a capture is retaken (`make web-assets`). Until then
web/scripts/sync-content.mjs sees that the capture has changed
(pictures.json holds what each was made from) and serves the capture itself.
"""

from __future__ import annotations

import hashlib
import json
import sys
from pathlib import Path

import yaml
from fontTools import subset
from fontTools.ttLib import TTFont
from PIL import Image

REPO = Path(__file__).resolve().parent.parent
PICTURES = REPO / "web" / "src" / "assets" / "pictures"
FONTS = REPO / "web" / "src" / "assets" / "fonts"

# Widths in pixels: the width on the page (src/pages/home.tsx) for a screen
# of one or two, and of three, device pixels to a CSS one.
PHONE = [500, 750]
FEATURE = [480, 960]
DASHBOARD = [560, 1100]
WEBP_QUALITY = 85
# As close to the capture as the WebP by eye and by measure (SSIM), a third
# smaller. With all of the colour (4:4:4), which small coloured text needs.
AVIF_QUALITY = 70

# What Google Fonts calls "latin"; index.css has the same ranges.
LATIN = (
    "U+0000-00FF,U+0131,U+0152-0153,U+02BB-02BC,U+02C6,U+02DA,U+02DC,U+0304,"
    "U+0308,U+0329,U+2000-206F,U+20AC,U+2122,U+2191,U+2193,U+2212,U+2215,"
    "U+FEFF,U+FFFD"
)
TEXT_FONTS = [
    "DMSans-Regular",
    "DMSans-Medium",
    "DMSans-SemiBold",
    "DMSans-Bold",
    "DMSans-ExtraBold",
    "DMMono-Regular",
    "DMMono-Medium",
]
# Only ever draws the wordmark, and the app draws its own, so it isn't there.
WORDMARK_FONT = REPO / "marketing" / "fonts" / "SpaceMono-Bold.ttf"


def sources() -> dict[Path, list[int]]:
    """Every picture the site shows, and the widths it needs (none: its own)."""
    shots = REPO / "store" / "screenshots"
    found: dict[Path, list[int]] = {}
    listing = yaml.safe_load((REPO / "store" / "listing.yaml").read_text())
    for slide in listing["screenshots"]:
        if "file" in slide:
            widths = [] if slide.get("device") == "watch" else PHONE
            found[shots / "raw" / slide["file"]] = widths
        if "apple_file" in slide:
            found[shots / "raw" / slide["apple_file"]] = []
    for path in sorted((shots / "features").glob("*.png")):
        found[path] = FEATURE
    found[REPO / "web" / "public" / "dashboard-preview.png"] = DASHBOARD
    return found


def make_pictures() -> None:
    PICTURES.mkdir(parents=True, exist_ok=True)
    for old in [*PICTURES.glob("*.webp"), *PICTURES.glob("*.avif")]:
        old.unlink()
    manifest = {}
    for path, widths in sources().items():
        with Image.open(path) as opened:
            picture = opened.convert("RGBA")
        if picture.getchannel("A").getextrema()[0] == 255:
            picture = picture.convert("RGB")
        made = []
        for width in widths or [picture.width]:
            height = round(picture.height * width / picture.width)
            webp, avif = (f"{path.stem}-{width}.{kind}" for kind in ("webp", "avif"))
            small = picture.resize((width, height), Image.Resampling.LANCZOS)
            small.save(PICTURES / webp, quality=WEBP_QUALITY, method=6)
            small.save(PICTURES / avif, quality=AVIF_QUALITY, speed=2, subsampling="4:4:4")
            made.append({"file": webp, "avif": avif, "width": width})
        manifest[path.relative_to(REPO).as_posix()] = {
            "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
            "files": made,
        }
    (PICTURES / "pictures.json").write_text(json.dumps(manifest, indent=2) + "\n")


def cut(source: Path, out: str, unicodes: set[int]) -> None:
    font = TTFont(source)
    cutter = subset.Subsetter()
    cutter.populate(unicodes=unicodes)
    cutter.subset(font)
    font.flavor = "woff2"
    font.save(FONTS / f"{out}.woff2")


def make_fonts() -> None:
    FONTS.mkdir(parents=True, exist_ok=True)
    for old in FONTS.glob("*.woff2"):
        old.unlink()
    latin = set(subset.parse_unicodes(LATIN))
    for name in TEXT_FONTS:
        source = REPO / "app" / "assets" / "google_fonts" / f"{name}.ttf"
        cut(source, name, latin)
        cut(source, f"{name}-ext", set(TTFont(source).getBestCmap()) - latin)
    cut(WORDMARK_FONT, f"{WORDMARK_FONT.stem}-wordmark", {ord(c) for c in "SCHLIFT"})


def main() -> int:
    make_pictures()
    make_fonts()
    for folder in (PICTURES, FONTS):
        size = sum(f.stat().st_size for f in folder.iterdir())
        print(f"{folder.relative_to(REPO)}: {size // 1024} KB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
