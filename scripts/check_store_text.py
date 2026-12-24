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
    "name": (30, "both"),
    # Not a store field: the website's byline. 40 keeps it one short line.
    "tagline": (40, "website"),
    "tagline_apple": (30, "App Store subtitle"),
    "feature_byline": (30, "feature graphic byline"),
    "promotional_text": (170, "App Store promo, Play one-liner (80)"),
    "keywords": (100, "App Store"),
    "about": (3000, "both, opens the description"),
    "testimonials_heading": (140, "both"),
}
DESCRIPTION_LIMIT = 4000
PLAY_SHORT_LIMIT = 80
# Apple rejects a price in the name or subtitle, "free" included (2.3.7).
APP_STORE_PRICE_FREE = ("name", "tagline_apple", "feature_byline")
PRICE_WORDS = ("free", "price", "discount", "sale", "$", "cheap")


# The "Much more" slide's grid holds this many tiles, one per feature.
FEATURE_LIMIT = 8
# What an other_features item's picture is drawn from: one of these.
FEATURE_PICTURES = ("piece", "region", "apps", "art")


def feature_text(item: dict) -> str:
    """An other_features item's line in the store description: its label, a
    dash, its text."""
    return f"{str(item.get('label', '')).strip()} - {str(item.get('text', '')).strip()}"


def compose_description(listing: dict, store: str) -> str:
    """The description for `store` ("play" or "app_store"), built from the
    typed pieces in a fixed order: about, the testimonials under their
    heading, then other_features (the pictured ones, then `more`)."""
    parts = [str(listing.get("about", "")).strip()]
    testimonials = listing.get("testimonials") or []
    if testimonials:
        parts.append(str(listing.get("testimonials_heading", "Testimonials:")).strip())
        for t in testimonials:
            parts.append(f'"{str(t.get("quote", "")).strip()}"\n- {str(t.get("name", "")).strip()}')
    other = listing.get("other_features") or {}
    if other.get("items"):
        lines = (
            [str(other.get("heading", "")).strip()]
            + [f"- {feature_text(i)}" for i in other["items"]]
            + [f"- {str(m).strip()}" for m in other.get("more") or []]
        )
        parts.append("\n".join(line for line in lines if line))
    names = listing.get("watch_names") or {}
    return "\n\n".join(p for p in parts if p).replace("{watches}", str(names.get(store, "watch")))


CAPTION_TITLE_LIMIT = 28
CAPTION_SUBTITLE_LIMIT = 80
# A watch slide leaves the subtitle three lines (frame_store_screenshots.py's
# watch_html), a phone slide two.
CAPTION_SUBTITLE_LIMIT_WATCH = 120


def play_short_description(listing: dict) -> str:
    """Play's one-liner: the promotional text alone. (The title already
    says what the app is.)"""
    return str(listing.get("promotional_text", "")).strip()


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
    items = (other.get("items") if isinstance(other, dict) else None) or []
    if len(items) > FEATURE_LIMIT:
        problems.append(f"other_features: {len(items)} items, the slide holds {FEATURE_LIMIT}")
    for i, item in enumerate(items):
        if (
            not isinstance(item, dict)
            or not str(item.get("label", "")).strip()
            or not str(item.get("text", "")).strip()
        ):
            problems.append(f"other_features.items[{i}]: needs a label and text")
        elif sum(k in item for k in FEATURE_PICTURES) != 1:
            problems.append(
                f"other_features.items[{i}]: needs one picture, of {', '.join(FEATURE_PICTURES)}"
            )
        elif "art" in item and not any(
            (ROOT / "store" / "art" / f"{item['art']}.{kind}").is_file() for kind in ("svg", "png")
        ):
            problems.append(f"other_features.items[{i}]: no store/art/{item['art']}.svg or .png")
    for store in ("play", "app_store"):
        description = compose_description(listing, store)
        if len(description) > DESCRIPTION_LIMIT:
            problems.append(
                f"composed description: {len(description)} characters, "
                f"{store} allows {DESCRIPTION_LIMIT}"
            )
    if "Wear OS" not in compose_description(listing, "play"):
        problems.append("composed description: Play wants Wear OS named for the watch app")
    if "Wear OS" in compose_description(listing, "app_store"):
        problems.append("composed description: Apple turns down a listing that names Wear OS")
    short = play_short_description(listing)
    if len(short) > PLAY_SHORT_LIMIT:
        problems.append(
            f"promotional_text: {len(short)} characters; Play's one-liner allows {PLAY_SHORT_LIMIT}"
        )

    demo = listing.get("bot_demo") or {}
    if not demo.get("title") or not demo.get("messages"):
        problems.append("bot_demo: needs a title and messages (the website and the chat slide)")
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
    """What a drawn slide is missing: its words, or for a grid of
    features each tile's capture (`file`, or the shot a `region` names and
    the regions measured beside it)."""
    layout = slide["layout"]
    if layout == "words":
        return [] if slide.get("words") else ["needs words"]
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
        composed = compose_description(listing, "play")
        print(
            f"ok  composed description: {len(composed)}/{DESCRIPTION_LIMIT} "
            f"({len(testimonials)} testimonials, {len(other_items)} other features)"
        )
        print(f"ok  {len(listing.get('screenshots') or [])} screenshot slides")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
