#!/usr/bin/env python3
"""Validate store/listing.yaml against both stores' limits.

Runs in CI on every pull request so a too-long field fails the PR, not the
upload. The push scripts import LIMITS from here so the two never disagree.
"""

from __future__ import annotations

import sys
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parent.parent
LISTING = ROOT / "store" / "listing.yaml"
RAW_DIR = ROOT / "store" / "screenshots" / "raw"

# field -> (limit, which stores read it)
LIMITS = {
    "name": (30, "both, before the subtitle"),
    # Not a store field: the feature graphic's byline has room for ~55
    # characters at its 30 px, and Play's one-liner (tagline + promo, 80)
    # is checked on its own below. 40 keeps the byline one short line.
    "tagline": (40, "feature graphic byline, website, Play one-liner"),
    "app_store_subtitle": (30, "both, after the name"),
    "promotional_text": (170, "App Store promo, Play one-liner"),
    "keywords": (100, "App Store"),
    "about": (3000, "both, opens the description"),
    "testimonials_heading": (140, "both"),
}
DESCRIPTION_LIMIT = 4000
# The title both stores show: name - subtitle.
TITLE_LIMIT = 30
PLAY_SHORT_LIMIT = 80
# Apple rejects a price in the name or subtitle, "free" included (2.3.7).
APP_STORE_PRICE_FREE = ("name", "app_store_subtitle")
PRICE_WORDS = ("free", "price", "discount", "sale", "$", "cheap")


def feature_text(item) -> str:
    """An other_features item is either a string or {picture, text}; the store gets the text."""
    return str(item.get("text", "") if isinstance(item, dict) else item).strip()


def compose_description(listing: dict, promo: bool = False) -> str:
    """The store description, built from the typed pieces in a fixed order:
    about, the testimonials under their heading, then other_features. With
    [promo], the promotional text first: for Play, whose listing has no box
    of its own for it above the description (the App Store's does)."""
    parts = [str(listing.get("promotional_text", "")).strip()] if promo else []
    parts.append(str(listing.get("about", "")).strip())
    testimonials = listing.get("testimonials") or []
    if testimonials:
        parts.append(str(listing.get("testimonials_heading", "Testimonials:")).strip())
        for t in testimonials:
            parts.append(f'"{str(t.get("quote", "")).strip()}"\n- {str(t.get("name", "")).strip()}')
    other = listing.get("other_features") or {}
    if other.get("items"):
        lines = [str(other.get("heading", "")).strip()] + [
            f"- {feature_text(i)}" for i in other["items"]
        ]
        parts.append("\n".join(line for line in lines if line))
    return "\n\n".join(p for p in parts if p)


CAPTION_TITLE_LIMIT = 28
CAPTION_SUBTITLE_LIMIT = 80
# A watch slide leaves the subtitle three lines (frame_store_screenshots.py's
# watch_html), a phone slide two.
CAPTION_SUBTITLE_LIMIT_WATCH = 120


def store_title(listing: dict) -> str:
    """The app's title on both stores: the name, then the subtitle after a dash."""
    name = str(listing.get("name", "")).strip()
    subtitle = str(listing.get("app_store_subtitle", "")).strip()
    return f"{name} - {subtitle}" if subtitle else name


def play_short_description(listing: dict) -> str:
    """Play's one-liner: the tagline and the promotional text, one sentence after the other."""
    tagline = str(listing.get("tagline", "")).strip()
    promo = str(listing.get("promotional_text", "")).strip()
    return f"{tagline} {promo}".strip()


def load_listing(path: Path = LISTING) -> dict:
    with path.open(encoding="utf-8") as handle:
        return yaml.safe_load(handle) or {}


def check(listing: dict, raw_dir: Path = RAW_DIR) -> list[str]:
    problems: list[str] = []
    for field, (limit, store) in LIMITS.items():
        value = listing.get(field)
        if not isinstance(value, str) or not value.strip():
            problems.append(f"{field}: missing ({store})")
            continue
        text = value.strip()
        if len(text) > limit:
            problems.append(f"{field}: {len(text)} characters, {store} allows {limit}")
        if field == "keywords" and " ," in text:
            problems.append("keywords: remove the space before a comma; it counts against the 100")

    for field in APP_STORE_PRICE_FREE:
        text = str(listing.get(field, "")).lower()
        words = text.replace(".", " ").replace(",", " ").split()
        found = [w for w in PRICE_WORDS if w in words or (w == "$" and w in text)]
        if found:
            problems.append(
                f"{field}: mentions a price ({', '.join(found)}); App Store rejects that"
            )

    for i, t in enumerate(listing.get("testimonials") or []):
        if (
            not isinstance(t, dict)
            or not str(t.get("quote", "")).strip()
            or not str(t.get("name", "")).strip()
        ):
            problems.append(f"testimonials[{i}]: needs a quote and a name")
    other = listing.get("other_features") or {}
    if (
        not isinstance(other, dict)
        or not str(other.get("heading", "")).strip()
        or not other.get("items")
    ):
        problems.append("other_features: needs a heading and at least one item")
    for i, item in enumerate((other.get("items") if isinstance(other, dict) else None) or []):
        if not feature_text(item):
            problems.append(f"other_features.items[{i}]: needs text")
    # Play's, the longer: the promotional text opens it.
    description = compose_description(listing, promo=True)
    if len(description) > DESCRIPTION_LIMIT:
        problems.append(
            f"composed description: {len(description)} characters, "
            f"the stores allow {DESCRIPTION_LIMIT}"
        )
    title = store_title(listing)
    if len(title) > TITLE_LIMIT:
        problems.append(
            f"name - app_store_subtitle: {title!r} is {len(title)} characters; "
            f"both stores' titles allow {TITLE_LIMIT}"
        )
    short = play_short_description(listing)
    if len(short) > PLAY_SHORT_LIMIT:
        problems.append(
            f"tagline + promotional_text: {len(short)} characters; "
            f"Play's one-liner allows {PLAY_SHORT_LIMIT}"
        )

    slides = listing.get("screenshots") or []
    if not 2 <= len(slides) <= 8:
        problems.append(
            f"screenshots: {len(slides)} slides; Play wants 2\u20138 (App Store 1\u201310)"
        )
    for i, slide in enumerate(slides):
        where = f"screenshots[{i}]"
        if not isinstance(slide, dict):
            problems.append(f"{where}: needs a file or a layout")
            continue
        layout = slide.get("layout")
        if layout in DRAWN_LAYOUTS:
            # Drawn by scripts/frame_store_screenshots.py, not a capture.
            if not str(slide.get("title") or "").strip():
                problems.append(f"{where}: needs a title")
            problems += [f"{where}: {p}" for p in drawn_problems(slide, raw_dir)]
            continue
        if layout is not None:
            problems.append(f"{where}: no layout {layout!r} (one of {', '.join(DRAWN_LAYOUTS)})")
            continue
        if not slide.get("file"):
            problems.append(f"{where}: needs a file")
            continue
        title = str(slide.get("title") or "").strip()
        subtitle = str(slide.get("subtitle") or "").strip()
        if not title:
            problems.append(f"{where}: needs a title")
        elif len(title) > CAPTION_TITLE_LIMIT:
            problems.append(
                f"{where}: title is {len(title)} characters; "
                f"keep it under {CAPTION_TITLE_LIMIT} so it fits on one line"
            )
        limit = (
            CAPTION_SUBTITLE_LIMIT_WATCH
            if slide.get("device") == "watch"
            else CAPTION_SUBTITLE_LIMIT
        )
        if len(subtitle) > limit:
            problems.append(
                f"{where}: subtitle is {len(subtitle)} characters; keep it under {limit}"
            )
        if raw_dir.is_dir() and not (raw_dir / slide["file"]).is_file():
            problems.append(f"{where}: {slide['file']} is not in {raw_dir.relative_to(ROOT)}")

    for key, limit in (("wear_screenshots", 8), ("apple_watch_screenshots", 10)):
        shots = listing.get(key) or []
        if len(shots) > limit:
            problems.append(f"{key}: {len(shots)} shots, limit {limit}")
        for i, shot in enumerate(shots):
            if raw_dir.is_dir() and (
                not isinstance(shot, dict) or not (raw_dir / str(shot.get("file"))).is_file()
            ):
                problems.append(f"{key}[{i}]: file missing from {raw_dir.relative_to(ROOT)}")
    return problems


# Slides drawn rather than captured (scripts/frame_store_screenshots.py).
DRAWN_LAYOUTS = ("words", "chat", "features")


def drawn_problems(slide: dict, raw_dir: Path) -> list[str]:
    """What a drawn slide is missing: its words, its chat, or for a grid of
    features each tile's capture (`file`, or the shot a `region` names and
    the regions measured beside it)."""
    layout = slide["layout"]
    if layout == "words":
        return [] if slide.get("words") else ["needs words"]
    if layout == "chat":
        return [] if slide.get("chat") else ["needs a chat"]
    problems = []
    for j, item in enumerate(slide.get("features") or []):
        where = f"features[{j}]"
        if not item.get("label"):
            problems.append(f"{where}: needs a label")
        if "apps" in item:
            continue
        if "region" in item:
            shot = str(item["region"]).partition(".")[0]
            needs = [f"store_{shot}.png", f"store_{shot}.json"]
        elif item.get("file"):
            needs = [item["file"]]
        else:
            problems.append(f"{where}: needs a region, a file or apps")
            continue
        if raw_dir.is_dir():
            problems += [
                f"{where}: {n} is not in {raw_dir.relative_to(ROOT)}"
                for n in needs
                if not (raw_dir / n).is_file()
            ]
    return problems


def main() -> int:
    if not LISTING.is_file():
        print(f"{LISTING} does not exist")
        return 1
    problems = check(load_listing())
    for problem in problems:
        print(f"FAIL {problem}")
    if not problems:
        listing = load_listing()
        for field, (limit, store) in LIMITS.items():
            print(f"ok  {field}: {len(listing[field].strip())}/{limit} ({store})")
        print(f"ok  Play one-liner: {len(play_short_description(listing))}/{PLAY_SHORT_LIMIT}")
        testimonials = listing.get("testimonials") or []
        other_items = (listing.get("other_features") or {}).get("items") or []
        composed = compose_description(listing, promo=True)
        print(
            f"ok  composed description: {len(composed)}/{DESCRIPTION_LIMIT} "
            f"({len(testimonials)} testimonials, {len(other_items)} other features)"
        )
        print(f"ok  {len(listing.get('screenshots') or [])} screenshot slides")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
