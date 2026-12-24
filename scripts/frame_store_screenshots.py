#!/usr/bin/env python3
"""Turn raw app screenshots into store-ready marketing images.

Reads store/listing.yaml for the slide order and captions, takes the raw
captures from store/screenshots/raw/, and renders one framed image per slide
per store size with an HTML template in headless Chromium (Playwright):

    store/screenshots/out/play/phone/NN.png        1080 x 2160  (1:2, Play's tallest)
    store/screenshots/out/appstore/iphone/NN.png   1320 x 2868  (6.9")
    store/screenshots/out/play/wear/NN.png         raw Wear OS capture, as is
    store/screenshots/out/appstore/watch/NN.png    raw Apple Watch capture, as is

Also writes store/screenshots/out/preview.html to eyeball everything.

    pip install playwright pyyaml && python3 -m playwright install chromium
    python3 scripts/frame_store_screenshots.py
"""

from __future__ import annotations

import base64
import json
import re
import shutil
import sys
import time
from dataclasses import dataclass
from pathlib import Path

import yaml
from playwright.sync_api import sync_playwright
from render_brand import WOBBLE_DEG, WOBBLE_DY

ROOT = Path(__file__).resolve().parent.parent
LISTING = ROOT / "store" / "listing.yaml"
RAW = ROOT / "store" / "screenshots" / "raw"
OUT = ROOT / "store" / "screenshots" / "out"
FONTS = ROOT / "app" / "assets" / "google_fonts"
# The wordmark's font. The app draws its own letters, so it doesn't ship it.
WORDMARK = ROOT / "marketing" / "fonts" / "SpaceMono-Bold.ttf"


@dataclass(frozen=True)
class Target:
    store: str
    kind: str
    width: int
    height: int


TARGETS = [
    Target("play", "phone", 1080, 2160),
    Target("appstore", "iphone", 1320, 2868),
]

# Brand: the app's warm grey hardware and signal orange (schlift_spec.dart).
GROUND = "#DBDAD2"
PANEL = "#EDECE5"
HAIRLINE = "#B7B6AC"
OUTLINE = "#74746E"
SIGNAL = "#FF4F00"
TEXT = "#111111"
MUTED = "#4A4A44"


def font_face(name: str, file: Path, weight: int) -> str:
    data = base64.b64encode(file.read_bytes()).decode()
    return (
        f"@font-face {{ font-family: '{name}'; font-weight: {weight}; "
        f"src: url(data:font/ttf;base64,{data}) format('truetype'); }}"
    )


def png_size(path: Path) -> tuple[int, int]:
    head = path.read_bytes()[:24]
    return int.from_bytes(head[16:20], "big"), int.from_bytes(head[20:24], "big")


# The raw capture's status bar: the band at its top the app leaves for it
# (app/integration_test/support/scenario.dart), empty, where a phone's
# status bar is drawn over it, Android's on Play and the iPhone's on the App
# Store (store/art/status_*.svg; the website uses the Android one).
STATUS_BAR = 128
# A real status bar is shorter than the band: its top is cut off and the
# bar drawn in the rest (scripts/status_bars.py, CROP_TOP).
CROP_TOP = 38


def status_bar(target: Target) -> str:
    """The status bar drawing for [target]'s store, as inline SVG."""
    name = "status_ios" if target.store == "appstore" else "status_android"
    return (ROOT / "store" / "art" / f"{name}.svg").read_text(encoding="utf-8")


def _esc(text: str) -> str:
    return str(text).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def _title_lines(title: str, px: int, width: int) -> int:
    """How many lines [title] wraps to at [px] in DM Mono (0.6 em a
    character) across [width]."""
    per_line = max(1, int(width / (px * 0.6)))
    total = 0
    # A line break in the title is one: each line wraps on its own.
    for line in title.split("\n"):
        lines, current = 1, 0
        for word in line.split():
            need = len(word) if current == 0 else current + 1 + len(word)
            if need > per_line and current:
                lines, current = lines + 1, len(word)
            else:
                current = need
        total += lines
    return total


def _caption(w: int, h: int, title: str, subtitle: str = "") -> tuple[str, str, int]:
    """The slide's title, as big as fits (no word broken), and the subtitle
    under it in smaller type, over the orange band: its CSS, its HTML, and
    where the room under it starts."""
    u = w / 1080
    gutter = int(48 * u)
    width = w - 2 * gutter
    longest = max(len(x) for x in title.split())
    px = min(int(150 * u), int(width / (longest * 0.6)))
    top = int(110 * u)
    edge = max(1, int(2 * u))
    sub_px = int(40 * u)
    css = f"""
.band {{
  position: absolute; left: 0; right: 0; bottom: 0; height: {int(h * 0.2)}px; background: {SIGNAL};
  border-top: {edge}px solid {HAIRLINE};
}}
.caption {{
  position: absolute; left: {gutter}px; right: {gutter}px; top: {top}px; text-align: center;
}}
.title {{
  font-family: 'DM Mono', monospace; font-weight: 500; font-size: {px}px;
  line-height: 1.0; letter-spacing: -0.03em; margin: 0;
}}
.caption .sub {{
  font-size: {sub_px}px; line-height: 1.3; color: {TEXT}; margin-top: {int(16 * u)}px;
}}"""
    sub = f'<div class="sub">{_esc(subtitle)}</div>' if subtitle else ""
    # A line break in the title is one on the slide.
    heading = _esc(title).replace("\n", "<br>")
    html = (
        f'<div class="band"></div><div class="caption"><h1 class="title">{heading}</h1>{sub}</div>'
    )
    room = top + int(px * _title_lines(title, px, width)) + int(60 * u)
    if subtitle:
        room += int(sub_px * 1.3) + int(16 * u)
    return css, html, room


def watch_html(
    target: Target, raw_png: Path, title: str, apple: Path | None = None, subtitle: str = ""
) -> str:
    """A slide of the watch: the raw round Wear OS capture under the title,
    ringed by the same thin outline and shadow as the phone; on the App
    Store, the Apple Watch capture in its rounded square."""
    if target.store == "appstore" and apple is not None:
        raw_png = apple
    shot = base64.b64encode(raw_png.read_bytes()).decode()
    raw_w, raw_h = png_size(raw_png)
    square = raw_w != raw_h
    w, h = target.width, target.height
    u = w / 1080
    css, caption, room = _caption(w, h, title, subtitle)
    edge = max(1, int(2 * u))
    # As big as the room under the title lets it be: the band's height
    # with a margin top and bottom, no wider than most of the page.
    face_h = int((h - room) * 0.86)
    face = int(face_h * raw_w / raw_h)
    if face > int(w * 0.88):
        face = int(w * 0.88)
        face_h = int(face * raw_h / raw_w)
    radius = f"{int(face * 0.24)}px" if square else "50%"
    shadow = f"0 {int(24 * u)}px {int(64 * u)}px rgba(17,17,17,0.18), 0 0 0 {edge}px {OUTLINE}"
    face_top = room + (h - room - face_h) // 2
    return (
        _head(
            w,
            h,
            css
            + f"""
.watch {{
  position: absolute; left: 50%; transform: translateX(-50%); top: {face_top}px;
  width: {face}px; height: {face_h}px; border-radius: {radius}; overflow: hidden;
  background: {PANEL};
  box-shadow: {shadow};
}}
.watch img {{ display: block; width: {face}px; height: {face_h}px; }}""",
        )
        + f'<body>{caption}<div class="watch"><img src="data:image/png;base64,{shot}"></div>'
        + "</body></html>"
    )


def page_html(
    target: Target, raw_png: Path, title: str, whole: bool = False, subtitle: str = ""
) -> str:
    """A capture in a phone under the title (and its subtitle), the phone as
    big as the room under it lets it be, sitting on the orange band."""
    shot = base64.b64encode(raw_png.read_bytes()).decode()
    raw_w, raw_h = png_size(raw_png)
    w, h = target.width, target.height
    css, caption, room = _caption(w, h, title, subtitle)
    # The phone is always as wide, however many lines the title takes: it
    # runs off the bottom when the room is short.
    # `whole` shrinks it to fit instead, for a screen whose bottom is the
    # point (the workout's status bar).
    aspect = (raw_h - CROP_TOP) / raw_w
    phone_w, phone_h, radius, shadow = _phone_box(w, h, room, aspect)
    if not whole:
        phone_w = int(w * 0.8)
        phone_h = int(phone_w * aspect)
        radius = int(88 * (w / 1080) * (phone_w / (1080 * 0.80)))
    scale = phone_w / raw_w
    return (
        _head(
            w,
            h,
            css
            + f"""
.phone {{
  position: absolute; left: 50%; transform: translateX(-50%); top: {room}px;
  width: {phone_w}px; height: {phone_h}px; border-radius: {radius}px; overflow: hidden;
  background: {PANEL}; box-shadow: {shadow};
}}
.phone img {{
  display: block; width: {phone_w}px; height: auto; margin-top: -{int(CROP_TOP * scale)}px;
}}
.status {{
  position: absolute; left: 0; top: 0; width: {phone_w}px;
  height: {(STATUS_BAR - CROP_TOP) * scale}px;
}}
.status svg {{ display: block; width: 100%; height: 100%; }}""",
        )
        + f'<body>{caption}<div class="phone"><img src="data:image/png;base64,{shot}">'
        + f'<div class="status">{status_bar(target)}</div></div>'
        + "</body></html>"
    )


def _head(w: int, h: int, extra: str) -> str:
    """The page every slide shares: the faces, the ground and its size."""
    return f"""<!doctype html>
<html><head><meta charset="utf-8">
<style>
{font_face("Space Mono", WORDMARK, 700)}
{font_face("DM Mono", FONTS / "DMMono-Medium.ttf", 500)}
{font_face("DM Sans", FONTS / "DMSans-Medium.ttf", 500)}
{font_face("DM Sans", FONTS / "DMSans-Bold.ttf", 700)}
html, body {{ margin: 0; width: {w}px; height: {h}px; overflow: hidden; background: {GROUND}; }}
body {{
  position: relative; font-family: 'DM Sans', sans-serif; font-weight: 500; color: {TEXT};
}}
{extra}
</style></head>"""


def words_html(target: Target, slide: dict) -> str:
    """No phone: the slide's words, one to a line, as big as the width
    lets them be, the last on the orange band."""
    w, h = target.width, target.height
    u = w / 1080
    words = [str(x) for x in slide.get("words") or [slide["title"]]]
    longest = max(len(x.strip("~")) for x in words)
    # DM Mono's advance is 0.6 em: the longest word spans the gutters.
    gutter = int(72 * u)
    px = min(int((w - 2 * gutter) / (longest * 0.6)), int(h * 0.62 / (len(words) * 1.0)))
    band_h = int(h * 0.2)
    sub_px = int(40 * u)
    edge = max(1, int(2 * u))

    # A word between tildes (~Yapping.~) is struck through.
    def word(i: int, x: str) -> str:
        struck = len(x) > 2 and x.startswith("~") and x.endswith("~")
        cls = "word" + (" last" if i == len(words) - 1 else "") + (" struck" if struck else "")
        return f'<div class="{cls}">{_esc(x[1:-1] if struck else x)}</div>'

    lines = "".join(word(i, x) for i, x in enumerate(words))
    subtitle = slide.get("subtitle", "")
    mark_px = int(band_h * 0.42)
    # Jumbled as the wordmark is everywhere else.
    mark = "".join(
        f'<span style="transform:translateY({dy}em) rotate({turn}deg)">{letter}</span>'
        for letter, turn, dy in zip("SCHLIFT", WOBBLE_DEG, WOBBLE_DY, strict=True)
    )
    css = f"""
.band {{
  position: absolute; left: 0; right: 0; bottom: 0; height: {band_h}px; background: {SIGNAL};
  border-top: {edge}px solid {HAIRLINE};
}}
.words {{
  position: absolute; left: {gutter}px; right: {gutter}px; top: 0; bottom: {band_h}px;
  display: flex; flex-direction: column; justify-content: center;
}}
.word {{
  font-family: 'DM Mono', monospace; font-weight: 500; font-size: {px}px;
  line-height: 1.0; letter-spacing: -0.03em; white-space: nowrap;
}}
.word.last {{ color: {SIGNAL}; }}
.word.struck {{ position: relative; align-self: flex-start; }}
.word.struck::after {{
  content: ""; position: absolute; left: -0.04em; right: -0.04em; top: 0.5em;
  height: {max(2, px // 12)}px; background: currentColor;
}}
.mark {{
  position: absolute; left: 0; right: 0; bottom: 0; height: {band_h}px;
  display: flex; align-items: center; justify-content: center;
  font-family: 'Space Mono', monospace; font-weight: 700; font-size: {mark_px}px;
  letter-spacing: 0.04em; color: {GROUND};
}}
.mark span {{ display: inline-block; }}
.sub {{
  position: absolute; left: {gutter}px; right: {gutter}px; bottom: 0; height: {band_h}px;
  display: flex; align-items: center; font-size: {sub_px}px; line-height: 1.3; color: {TEXT};
}}"""
    return (
        _head(w, h, css)
        + f'<body><div class="band"></div><div class="words">{lines}</div>'
        + (
            f'<div class="sub">{_esc(subtitle)}</div>'
            if subtitle
            else f'<div class="mark">{mark}</div>'
        )
        + "</body></html>"
    )


def _phone_box(w: int, h: int, top: int, aspect: float) -> tuple[int, int, int, str]:
    """A phone's width, height, corner radius and shadow, filling the room
    from [top] down, as page_html sizes it."""
    u = w / 1080
    phone_w = min(int(w * 0.84), int((h - int(56 * u) - top) / aspect))
    phone_h = int(phone_w * aspect)
    radius = int(88 * u * (phone_w / (1080 * 0.80)))
    edge = max(1, int(2 * u))
    shadow = f"0 {int(24 * u)}px {int(64 * u)}px rgba(17,17,17,0.18), 0 0 0 {edge}px {OUTLINE}"
    return phone_w, phone_h, radius, shadow


def _chat_md(text: str) -> str:
    """A reply's text: paragraphs at blank lines, a line each at single
    newlines, what a line opens with ("Day 1, Thick back:") in bold."""

    out = []
    for para in text.strip().split("\n\n"):
        lines = [re.sub(r"^(Day \d[^:]*:)", r"<b>\1</b>", _esc(x)) for x in para.split("\n")]
        out.append("<p>" + "<br>".join(lines) + "</p>")
    return "".join(out)


# Whether the chat's last line runs under the box you'd type in.
CHAT_SPILLS = """() => document.querySelector(".msgs").getBoundingClientRect().bottom
  > document.querySelector(".input").getBoundingClientRect().top"""


def chat_html(target: Target, slide: dict, chat: dict) -> str:
    """An assistant's chat in a phone, drawn in the plain style of the big
    chat apps: white, the name at the top, the person's messages in grey
    bubbles on the right, the assistant's replies as text across the page,
    the tools it used as a muted line, and the ask box with a black send."""
    w, h = target.width, target.height
    css, caption, room = _caption(w, h, slide["title"])
    phone_w, phone_h, radius, shadow = _phone_box(w, h, room, 2265 / 1080)
    # Drawn at a phone's 1080 wide, the type a size up from an app's, so it
    # reads at the store's thumbnail size.
    k = phone_w / 1080 * 1.22
    name = _esc(chat["title"])
    msgs = []
    for m in chat["messages"]:
        if "you" in m:
            msgs.append(f'<div class="you">{_esc(m["you"])}</div>')
        elif "tool" in m:
            msgs.append(f'<div class="tool">Schlift &#183; {_esc(m["text"])} &#8250;</div>')
        else:
            msgs.append(f'<div class="bot">{_chat_md(m["bot"])}</div>')
    sans = "-apple-system, 'Helvetica Neue', 'Liberation Sans', Arial, sans-serif"
    css += f"""
.phone {{
  position: absolute; left: 50%; transform: translateX(-50%); top: {room}px;
  width: {phone_w}px; height: {phone_h}px; border-radius: {radius}px; overflow: hidden;
  background: #FFFFFF; box-shadow: {shadow}; font-family: {sans}; color: #0D0D0D;
}}
.status {{ height: {(STATUS_BAR - CROP_TOP) * phone_w / 1080}px; }}
.status svg {{ display: block; width: 100%; height: 100%; }}
.bar {{
  height: {int(120 * k)}px; display: flex; align-items: center; justify-content: space-between;
  padding: 0 {int(40 * k)}px; box-sizing: border-box;
}}
.bar .menu {{ font-size: {int(52 * k)}px; color: #0D0D0D; }}
.bar .n {{ font-weight: 600; font-size: {int(44 * k)}px; }}
.bar .n span {{ color: #8F8F8F; font-weight: 400; }}
.bar .new {{ font-size: {int(48 * k)}px; color: #0D0D0D; }}
.msgs {{
  padding: {int(20 * k)}px {int(40 * k)}px; display: flex; flex-direction: column;
  gap: {int(26 * k)}px;
}}
.you {{
  align-self: flex-end; max-width: 78%; background: #F4F4F4; color: #0D0D0D;
  border-radius: {int(48 * k)}px; padding: {int(24 * k)}px {int(36 * k)}px;
  font-size: {int(40 * k)}px; line-height: 1.4;
}}
.tool {{ font-size: {int(32 * k)}px; color: #8F8F8F; }}
.bot {{ font-size: {int(38 * k)}px; line-height: 1.45; }}
.bot p {{ margin: 0 0 {int(20 * k)}px; }}
.bot b {{ font-weight: 700; }}
.input {{
  position: absolute; left: {int(30 * k)}px; right: {int(30 * k)}px; bottom: {int(44 * k)}px;
  height: {int(120 * k)}px; border-radius: {int(60 * k)}px; background: #F4F4F4;
  display: flex; align-items: center; justify-content: space-between;
  padding: 0 {int(14 * k)}px 0 {int(40 * k)}px; box-sizing: border-box;
  color: #8F8F8F; font-size: {int(38 * k)}px;
}}
.send {{
  width: {int(92 * k)}px; height: {int(92 * k)}px; border-radius: 50%;
  background: #0D0D0D; color: #fff; display: flex; align-items: center; justify-content: center;
  font-size: {int(48 * k)}px; font-weight: 700;
}}"""
    return (
        _head(w, h, css)
        + f'<body>{caption}<div class="phone">'
        + f'<div class="status">{status_bar(target)}</div>'
        + '<div class="bar"><span class="menu">&#9776;</span>'
        + f'<span class="n">{name} <span>&#8964;</span></span>'
        + '<span class="new">&#9998;</span></div>'
        + f'<div class="msgs">{"".join(msgs)}</div>'
        + '<div class="input"><span>Ask anything</span><div class="send">&#8593;</div></div>'
        + "</div></body></html>"
    )


# Each feature's picture, rendered once (render_features) and used as is by
# the "Much more" slide and the website: this size, about a tile's shape on
# the slide, twice over so it stays sharp on either.
FEATURES = ROOT / "store" / "screenshots" / "features"
ART = ROOT / "store" / "art"
PICTURE_W, PICTURE_H = 960, 760


def feature_slug(item: dict) -> str:
    """The file a feature's picture is written to: its label, lower case."""
    return "".join(c if c.isalnum() else "_" for c in item["label"].lower()).strip("_")


def feature_picture_html(item: dict) -> str:
    """The page a feature's picture is rendered from, PICTURE_W by
    PICTURE_H: a part of a store shot (`region`), the apps it imports from
    (`apps`) or a drawing (`art`), whole and as big as it fits, on the
    ground colour."""
    w, h = PICTURE_W, PICTURE_H
    k = w / 480  # the slide's sizes were set for a tile about this wide
    if "apps" in item:
        names = "".join(f'<div class="app">{_esc(n)}</div>' for n in item["apps"])
        # And the import arrow under them: into the tray.
        body = (
            f'<div class="apps">{names}'
            f'<svg class="import" viewBox="0 0 24 24" fill="none" stroke="{TEXT}"'
            ' stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">'
            '<path d="M12 3v12"/><path d="M7 10l5 5 5-5"/>'
            '<path d="M4 15v4a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-4"/></svg></div>'
        )
    elif "piece" in item:
        # One of the app's widgets drawn alone (store/scenes.yaml's
        # `pieces`): whole, as big as it fits.
        shot_name, piece = item["piece"].split(".", 1)
        raw = RAW / f"store_{shot_name}__{piece}.png"
        if not raw.is_file():
            raise SystemExit(f"{item['label']}: no {raw.name}; run make store-shoot")
        pw, ph = png_size(raw)
        scale = min(w / pw, h / ph)
        body = (
            f'<img style="width:{int(pw * scale)}px; height:{int(ph * scale)}px; display:block"'
            f' src="data:image/png;base64,{base64.b64encode(raw.read_bytes()).decode()}">'
        )
    elif "art" in item:
        drawn = ART / f"{item['art']}.png"
        if drawn.is_file():
            art = (
                f'<img src="data:image/png;base64,{base64.b64encode(drawn.read_bytes()).decode()}">'
            )
        else:
            art = (ART / f"{item['art']}.svg").read_text(encoding="utf-8")
        body = f'<div class="art">{art}</div>'
    else:
        # `region` (`<shot>.<name>`, measured from the app as it was shot:
        # raw/store_<shot>.json), shown whole with nothing of the capture
        # around it.
        shot_name, region = item["region"].split(".", 1)
        raw = RAW / f"store_{shot_name}.png"
        regions = json.loads((RAW / f"store_{shot_name}.json").read_text())
        if region not in regions:
            raise SystemExit(f"{item['label']}: store_{shot_name} has no region {region}")
        x0, y0, x1, y1 = regions[region]
        rw, rh = png_size(raw)
        part_w, part_h = (x1 - x0) * rw, (y1 - y0) * rh
        scale = min(w / part_w, h / part_h)
        shot = base64.b64encode(raw.read_bytes()).decode()
        body = (
            f'<div class="part" style="width:{int(part_w * scale)}px;'
            f' height:{int(part_h * scale)}px">'
            f'<img style="width:{int(rw * scale)}px; left:{int(-x0 * rw * scale)}px;'
            f' top:{int(-y0 * rh * scale)}px" src="data:image/png;base64,{shot}"></div>'
        )
    css = f"""
body {{ display: flex; align-items: center; justify-content: center; background: {GROUND}; }}
.part {{ position: relative; overflow: hidden; flex: none; }}
.part img {{ position: absolute; display: block; }}
.apps {{
  width: 100%; height: 100%; display: flex; flex-direction: column; align-items: flex-start;
  justify-content: center; gap: {int(6 * k)}px; padding: 0 {int(44 * k)}px; box-sizing: border-box;
}}
.app {{
  font-family: 'DM Sans', sans-serif; font-weight: 700; font-size: {int(64 * k)}px;
  color: {TEXT}; line-height: 1.15;
}}
.import {{ width: {int(84 * k)}px; height: {int(84 * k)}px; margin-top: {int(18 * k)}px; }}
.art, .art svg {{ width: 100%; height: 100%; display: block; }}
.art img {{
  width: 100%; height: 100%; display: block; object-fit: contain;
  padding: {int(18 * k)}px; box-sizing: border-box;
}}"""
    return _head(w, h, css) + f"<body>{body}</body></html>"


def render_features(browser, listing: dict) -> list[Path]:
    """Write each other_features item's picture to FEATURES/<slug>.png, and
    nothing else there."""
    items = (listing.get("other_features") or {}).get("items") or []
    shutil.rmtree(FEATURES, ignore_errors=True)
    FEATURES.mkdir(parents=True)
    page = browser.new_page(
        viewport={"width": PICTURE_W, "height": PICTURE_H}, device_scale_factor=1
    )
    written = []
    for item in items:
        page.set_content(feature_picture_html(item))
        page.wait_for_load_state("networkidle")
        out = FEATURES / f"{feature_slug(item)}.png"
        page.screenshot(path=str(out))
        written.append(out)
        print(f"wrote {out.relative_to(ROOT)} — {item['label']}")
    page.close()
    return written


def features_html(target: Target, slide: dict, items: list[dict]) -> str:
    """A grid of tiles, each a feature's rendered picture (render_features)
    over its label."""
    w, h = target.width, target.height
    u = w / 1080
    css, caption, room = _caption(w, h, slide["title"])
    cols = 2
    rows = (len(items) + cols - 1) // cols
    gap = int(24 * u)
    gutter = int(56 * u)
    label_px = int(38 * u)
    label_h = int(label_px * 1.55)
    tile_w = (w - 2 * gutter - (cols - 1) * gap) // cols
    tile_h = (h - room - int(56 * u) - (rows - 1) * gap) // rows
    shot_h = tile_h - label_h
    edge = max(1, int(2 * u))
    tiles = []
    for item in items:
        picture = base64.b64encode((FEATURES / f"{feature_slug(item)}.png").read_bytes()).decode()
        tiles.append(
            f'<div class="tile"><div class="shot">'
            f'<img src="data:image/png;base64,{picture}"></div>'
            f'<div class="label">{_esc(item["label"])}</div></div>'
        )
    css += f"""
.grid {{
  position: absolute; left: {gutter}px; right: {gutter}px; top: {room}px;
  display: grid; grid-template-columns: repeat({cols}, {tile_w}px); gap: {gap}px;
}}
.tile {{
  height: {tile_h}px; border-radius: {int(24 * u)}px; overflow: hidden; background: {PANEL};
  box-shadow: 0 {int(10 * u)}px {int(28 * u)}px rgba(17,17,17,0.14), 0 0 0 {edge}px {OUTLINE};
}}
.shot {{ height: {shot_h}px; overflow: hidden; background: {GROUND}; }}
.shot img {{ width: 100%; height: 100%; object-fit: contain; display: block; }}
.label {{
  height: {label_h}px; display: flex; align-items: center; justify-content: center;
  font-family: 'DM Mono', monospace; font-weight: 500; font-size: {label_px}px;
  letter-spacing: -0.02em; border-top: {edge}px solid {HAIRLINE}; background: {PANEL};
}}"""
    return (
        _head(w, h, css) + f'<body>{caption}<div class="grid">{"".join(tiles)}</div></body></html>'
    )


def slide_html(target: Target, slide: dict, features: list[dict], chat: dict) -> str:
    """The page for one slide, by its layout: a framed capture (the
    default), the watch, words, a chat, or a grid of features."""
    layout = slide.get("layout") or ("watch" if slide.get("device") == "watch" else "phone")
    if layout == "words":
        return words_html(target, slide)
    if layout == "chat":
        return chat_html(target, slide, chat)
    if layout == "features":
        return features_html(target, slide, features)
    raw = RAW / slide["file"]
    if not raw.is_file():
        raise SystemExit(f"missing raw screenshot {raw}")
    if layout == "watch":
        apple = RAW / slide["apple_file"] if slide.get("apple_file") else None
        return watch_html(target, raw, slide["title"], apple, slide.get("subtitle", ""))
    return page_html(
        target,
        raw,
        slide["title"],
        whole=slide.get("fit") == "whole",
        subtitle=slide.get("subtitle", ""),
    )


def render_all() -> list[Path]:
    listing = yaml.safe_load(LISTING.read_text(encoding="utf-8"))
    slides = listing.get("screenshots") or []
    if not slides:
        raise SystemExit("store/listing.yaml has no screenshots")
    for target in TARGETS:
        shutil.rmtree(OUT / target.store / target.kind, ignore_errors=True)
        (OUT / target.store / target.kind).mkdir(parents=True, exist_ok=True)
    written: list[Path] = []

    features = (listing.get("other_features") or {}).get("items") or []
    with sync_playwright() as pw:
        browser = pw.chromium.launch()
        render_features(browser, listing)
        for target in TARGETS:
            page = browser.new_page(
                viewport={"width": target.width, "height": target.height}, device_scale_factor=1
            )
            for i, slide in enumerate(slides):
                page.set_content(slide_html(target, slide, features, listing["bot_demo"]))
                page.wait_for_load_state("networkidle")
                if slide.get("layout") == "chat" and page.evaluate(CHAT_SPILLS):
                    raise SystemExit("bot_demo is too long for the phone on the chat slide")
                out = OUT / target.store / target.kind / f"{i:02d}.png"
                page.screenshot(path=str(out), full_page=False)
                written.append(out)
                size = f"{target.width}x{target.height}"
                print(f"wrote {out.relative_to(ROOT)} ({size}) — {slide['title']}")
            page.close()
        browser.close()

    # Watch captures go up unframed at their native, store-accepted sizes.
    for key, store, kind in (
        ("wear_screenshots", "play", "wear"),
        ("apple_watch_screenshots", "appstore", "watch"),
    ):
        dest = OUT / store / kind
        shutil.rmtree(dest, ignore_errors=True)
        dest.mkdir(parents=True, exist_ok=True)
        for i, shot in enumerate(listing.get(key) or []):
            src = RAW / shot["file"]
            if not src.is_file():
                raise SystemExit(f"missing raw screenshot {src}")
            out = dest / f"{i:02d}.png"
            shutil.copyfile(src, out)
            written.append(out)
            print(f"copied {out.relative_to(ROOT)}")

    write_preview(written)
    return written


# The preview's rows: each store's set, as the folders under OUT name them.
PREVIEW_ROWS = (
    ("play/phone", "Play: phone"),
    ("play/wear", "Play: Wear OS"),
    ("appstore/iphone", "App Store: iPhone"),
    ("appstore/watch", "App Store: Apple Watch"),
)


def write_preview(written: list[Path]) -> None:
    """store/screenshots/out/preview.html: every image written, a row for
    each store's set, in upload order; each src carries the run's time so a
    reload shows the new pictures."""
    stamp = int(time.time())
    rows = []
    for folder, title in PREVIEW_ROWS:
        files = sorted(p for p in written if p.parent == OUT / folder)
        if not files:
            continue
        cells = "".join(
            f'<figure><img loading=lazy src="{p.relative_to(OUT)}?{stamp}">'
            f"<figcaption>{i + 1}</figcaption></figure>"
            for i, p in enumerate(files)
        )
        rows.append(f"<h2>{title}</h2><div class=row>{cells}</div>")
    preview = OUT / "preview.html"
    preview.write_text(
        "<!doctype html><meta charset=utf-8><title>Store slides</title><style>"
        "body{background:#1b1b1b;color:#ddd;font:15px sans-serif;margin:20px}"
        ".row{display:flex;gap:14px;overflow-x:auto;padding-bottom:12px}"
        "figure{margin:0;text-align:center}"
        "img{height:640px;display:block;border-radius:6px}"
        "h2{font-weight:600;margin:24px 0 10px}"
        "</style>" + "".join(rows),
        encoding="utf-8",
    )
    print(f"preview: {preview.relative_to(ROOT)}")


if __name__ == "__main__":
    try:
        render_all()
    except KeyboardInterrupt:
        sys.exit(130)
