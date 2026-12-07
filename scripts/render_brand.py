#!/usr/bin/env python3
"""Render the brand masters: the app icon and the Play feature graphic.

Both are SVG built here in the app's own palette and faces (Space Mono Bold,
Space Grotesk Medium; see app/lib/theme/schlift_spec.dart) and rendered
pixel-exact by headless Chromium, so a change to a shape or a colour is a
diff, not a design-tool export.

    python3 scripts/render_brand.py

Outputs:
    marketing/icon.png              1024 x 1024, full bleed
    marketing/feature_graphic.png   1024 x 500

The icon goes onto every platform with `make icons`.
The feature graphic is pushed to Play by store-assets.yml.
"""

from __future__ import annotations

import base64
from html import escape
from pathlib import Path

import yaml
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parent.parent
FONTS = ROOT / "app" / "assets" / "google_fonts"
ICON = ROOT / "marketing" / "icon.png"
FEATURE = ROOT / "marketing" / "feature_graphic.png"
LISTING = ROOT / "store" / "listing.yaml"
# The workout screen the feature graphic shows: the store's "Track workouts" shot.
PHONE_SHOT = ROOT / "store" / "screenshots" / "raw" / "store_solo.png"

# The app's palette.
GROUND = "#DBDAD2"
PANEL = "#EDECE5"
HAIRLINE = "#B7B6AC"
OUTLINE = "#74746E"
INK = "#111111"
MUTED = "#4A4A44"
SIGNAL = "#FF4F00"
EFFORT = "#D99A00"
# The icon's divider, and the band's drained part: the orange at 40% over the ground.
LINE = "#9C9B93"
DRAINED = "#E9A27E"

MONO = "font-family:'Space Mono';font-weight:700"
GROTESK = "font-family:'Space Grotesk';font-weight:500"


def font_css() -> str:
    def face(name: str, file: str, weight: int) -> str:
        data = base64.b64encode((FONTS / file).read_bytes()).decode()
        src = f"url(data:font/ttf;base64,{data}) format('truetype')"
        return f"@font-face{{font-family:'{name}';font-weight:{weight};src:{src};}}"

    return face("Space Mono", "SpaceMono-Bold.ttf", 700) + face(
        "Space Grotesk", "SpaceGrotesk-Medium.ttf", 500
    )


def page(width: int, height: int, svg_body: str) -> str:
    return f"""<!doctype html><html><head><meta charset="utf-8"><style>{font_css()}
html,body{{margin:0;width:{width}px;height:{height}px;overflow:hidden}}
svg{{display:block}}</style></head><body>
<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}"
 viewBox="0 0 {width} {height}">
{svg_body}
</svg></body></html>"""


# The icon, on a 100 grid: the end of a loaded bar, its plates climbing
# toward the middle of the bar, which runs off the right edge. From the end
# inwards: (x, width, height, colour). The collar, a change plate, a plate
# in the signal orange, two 45s. Each reaches a hair under the heavier one
# after it, which is drawn over it: two shapes that only meet leave a faint
# line of the ground between them when the icon is scaled.
ICON_PLATES = (
    (22, 5, 18, INK),
    (26.7, 7.3, 30, INK),
    (33.7, 9.3, 54, SIGNAL),
    (42.7, 10.3, 70, INK),
    (52.7, 10.3, 70, INK),
)


def icon() -> str:
    """The end of a loaded barbell, side on, in ink on the ground: the plates
    step up toward the middle like a chart going up, one of them orange, and
    the bar runs on off the edge. Drawn on a 100 grid."""
    plates = "".join(
        f'<rect x="{x:g}" y="{50 - height / 2:g}" width="{width:g}" height="{height:g}" '
        f'rx="1.5" fill="{fill}"/>'
        for x, width, height, fill in ICON_PLATES
    )
    return f"""<g transform="scale(10.24)">
<rect width="100" height="100" fill="{GROUND}"/>
<rect x="14" y="47" width="52" height="6" rx="1" fill="{INK}"/>
<rect x="60" y="48" width="40" height="4" fill="{INK}"/>
{plates}</g>"""


# The wordmark's wobble, frozen: one fixed tilt and nudge per letter.
WOBBLE_DEG = (-3, 2, -1.5, 2.5, -2, 1.5, -1)
WOBBLE_DY = (0, -0.035, 0.02, -0.02, 0.03, -0.012, 0.022)


def wordmark(x: float, y: float, size: float, fill: str) -> str:
    advance = size * 0.62
    letters = []
    for i, ch in enumerate("SCHLIFT"):
        cx = x + i * advance + advance / 2
        cy = y + WOBBLE_DY[i] * size
        pivot = f"{cx:.1f} {cy - size * 0.35:.1f}"
        letters.append(
            f'<text x="{cx:.1f}" y="{cy:.1f}" style="{MONO};font-size:{size}px" fill="{fill}" '
            f'text-anchor="middle" transform="rotate({WOBBLE_DEG[i]} {pivot})">'
            f"{ch}</text>"
        )
    return "".join(letters)


# Play's cutoff zones on the feature graphic: the outer 15% of each side,
# as the red bands in the Play Console help's example show them ("Add
# preview assets to showcase your app", Feature graphic: 61 of 406 px each
# side, 30 of 198 top and bottom). Only background goes in them; the name,
# the tagline, the circles and the band's words stay in the box inside.
SAFE_X = round(1024 * 0.15)  # 154
SAFE_Y = round(500 * 0.15)  # 75


# The phone's screen on the feature graphic, in pixels: the capture is
# scaled to exactly this before it goes in (see resized()), so nothing in it
# is scaled again when the graphic is drawn.
SCREEN_W = 300
SCREEN_H = round(SCREEN_W * 2337 / 1080)


def resized(browser, path: Path, width: int, height: int) -> str:
    """[path] scaled to width x height with the browser's high-quality
    resampling, as a data: URL. Left to an <image> at 1:1 the capture would
    be scaled down with the plain filter, which leaves its text soft."""
    pg = browser.new_page()
    url = pg.evaluate(
        """async ([src, w, h]) => {
            const blob = await (await fetch(src)).blob();
            const bitmap = await createImageBitmap(blob,
                {resizeWidth: w, resizeHeight: h, resizeQuality: "high"});
            const canvas = document.createElement("canvas");
            canvas.width = w;
            canvas.height = h;
            canvas.getContext("2d").drawImage(bitmap, 0, 0);
            return canvas.toDataURL("image/png");
        }""",
        [f"data:image/png;base64,{base64.b64encode(path.read_bytes()).decode()}", width, height],
    )
    pg.close()
    return url


def feature_graphic(screen: str) -> str:
    """The name and the tagline on the left over an orange band with the
    promotional text; on the right a phone with the app's workout screen
    ([screen], SCREEN_W x SCREEN_H), running off the bottom edge.

    The words and the phone's top sit inside Play's safe box (SAFE_X, SAFE_Y
    in from the edges); the ground, the band and the rest of the phone run
    on into the cutoff zones."""
    listing = yaml.safe_load(LISTING.read_text(encoding="utf-8"))
    tagline, promo = listing["tagline"], listing["promotional_text"]
    band_y = 330
    bezel = 10
    phone_w = SCREEN_W + 2 * bezel
    phone_x = 1024 - SAFE_X - phone_w
    phone_y = SAFE_Y
    screen_x, screen_y = phone_x + bezel, phone_y + bezel
    word_size = 84
    word_y = 178
    # The promotional text in two lines, split at the space nearest its
    # middle, so it stays left of the phone; centred in the band's part
    # inside the safe box.
    words = promo.split()
    cut = min(range(1, len(words)), key=lambda i: abs(len(" ".join(words[:i])) - len(promo) / 2))
    promo_lines = (" ".join(words[:cut]), " ".join(words[cut:]))
    promo_mid = (band_y + 500 - SAFE_Y) / 2
    return f"""<defs>
<clipPath id="screen"><rect x="{screen_x}" y="{screen_y}" width="{SCREEN_W}"
 height="{SCREEN_H}" rx="30"/></clipPath>
<filter id="shadow" x="-30%" y="-30%" width="160%" height="160%">
<feDropShadow dx="0" dy="12" stdDeviation="16" flood-color="{INK}" flood-opacity="0.28"/>
</filter>
</defs>
<rect width="1024" height="500" fill="{GROUND}"/>
<rect y="{band_y}" width="1024" height="{500 - band_y}" fill="{SIGNAL}"/>
{wordmark(SAFE_X + 2, word_y, word_size, INK)}
<text x="{SAFE_X}" y="{word_y + 66}" style="{GROTESK};font-size:34px;font-weight:700"
 fill="{INK}">{escape(tagline)}</text>
<text x="{SAFE_X}" y="{promo_mid - 19:.1f}" style="{GROTESK};font-size:30px;font-weight:700"
 fill="{INK}" dominant-baseline="central">{escape(promo_lines[0])}</text>
<text x="{SAFE_X}" y="{promo_mid + 19:.1f}" style="{GROTESK};font-size:30px;font-weight:700"
 fill="{INK}" dominant-baseline="central">{escape(promo_lines[1])}</text>
<rect x="{phone_x}" y="{phone_y}" width="{phone_w}" height="{SCREEN_H + 2 * bezel}"
 rx="38" fill="{PANEL}" stroke="{HAIRLINE}" stroke-width="1.5" filter="url(#shadow)"/>
<image href="{screen}" x="{screen_x}" y="{screen_y}" width="{SCREEN_W}" height="{SCREEN_H}"
 clip-path="url(#screen)"/>"""


def render() -> list[Path]:
    with sync_playwright() as pw:
        browser = pw.chromium.launch()
        screen = resized(browser, PHONE_SHOT, SCREEN_W, SCREEN_H)
        jobs = [(ICON, 1024, 1024, icon()), (FEATURE, 1024, 500, feature_graphic(screen))]
        for out, width, height, body in jobs:
            pg = browser.new_page(
                viewport={"width": width, "height": height}, device_scale_factor=1
            )
            pg.set_content(page(width, height, body))
            pg.wait_for_load_state("networkidle")
            pg.evaluate("document.fonts.ready")
            pg.screenshot(path=str(out))
            pg.close()
            print(f"wrote {out.relative_to(ROOT)}")
        browser.close()
    return [ICON, FEATURE]


if __name__ == "__main__":
    render()
