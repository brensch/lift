#!/usr/bin/env python3
"""Write store/art/status_android.svg and status_ios.svg, the status bars
drawn over the store captures' empty top band (`make status-bars`).

The time is Google Sans Flex, the Pixel's own face (open, OFL; fetched by
`make status-bars` to .tmp/fonts), as outlines, so it looks the same
wherever the drawing goes (the framer, the website, the feature graphic);
the icons are drawn to a Pixel 9 Pro's and an iPhone's proportions on the
capture's 1080 px wide band. Needs fonttools.
"""

from pathlib import Path

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parent.parent
# The capture leaves 128 px at its top for a status bar; a real one is
# shorter, so the top of that band is cut off wherever a capture is shown
# (scripts/frame_store_screenshots.py, scripts/render_brand.py, the
# website's home page) and the bars are drawn in what is left: the
# drawings' viewBox.
BAND = 128
CROP_TOP = 38
INK = "#111111"
# Google Sans Flex, variable: the status bar's clock is drawn from it.
FONT = ROOT / ".tmp" / "fonts" / "GoogleSansFlex.ttf"
# The middle of the bar's icons and time, on the band.
MID = 88


def el(tag: str, **attrs: object) -> str:
    """An SVG element; a trailing underscore in a name is a dash."""

    def fmt(v: object) -> str:
        return f"{v:.1f}" if isinstance(v, float) else str(v)

    body = " ".join(f'{k.rstrip("_").replace("_", "-")}="{fmt(v)}"' for k, v in attrs.items())
    return f"<{tag} {body}/>"


def text_path(
    text: str, size: float, x: float, baseline: float, weight: int, middle: bool = False
) -> str:
    """[text] in Google Sans Flex at [weight], as one path's outline."""
    font = TTFont(FONT)
    glyphs = font.getGlyphSet(location={"wght": weight, "opsz": 18})
    cmap = font.getBestCmap()
    scale = size / font["head"].unitsPerEm
    names = [cmap[ord(c)] for c in text]
    if middle:
        x -= sum(glyphs[n].width for n in names) * scale / 2
    pen = SVGPathPen(glyphs)
    cursor = 0
    for n in names:
        glyphs[n].draw(TransformPen(pen, (scale, 0, 0, -scale, x + cursor * scale, baseline)))
        cursor += glyphs[n].width
    return el("path", d=pen.getCommands(), fill=INK)


def signal(right: float, h: float, bars: int, lit: int, bw: float, gap: float, rx: float):
    """Bars rising to [h], ending at [right]; the first [lit] full, the rest
    dimmed. The parts and their width."""
    width = bars * bw + (bars - 1) * gap
    bottom = MID + h / 2
    out = []
    for i in range(bars):
        bh = h * (0.34 + 0.66 * i / (bars - 1))
        x = right - width + i * (bw + gap)
        extra = {} if i < lit else {"opacity": "0.3"}
        out.append(el("rect", x=x, y=bottom - bh, width=bw, height=bh, rx=rx, fill=INK, **extra))
    return out, width


def wifi(right: float, h: float, stroke: float):
    """A fan of two arcs over a dot, [h] tall, ending at [right]. The parts
    and their width."""
    r1 = h - stroke / 2
    half = r1 * 0.74
    cx = right - half - stroke / 2
    cy = MID + h / 2 - 2
    out = []
    for r in (r1, r1 * 0.56):
        dx, dy = r * 0.74, r * 0.67
        d = f"M{cx - dx:.1f} {cy - dy:.1f} A{r:.1f} {r:.1f} 0 0 1 {cx + dx:.1f} {cy - dy:.1f}"
        out.append(
            el("path", d=d, fill="none", stroke=INK, stroke_width=stroke, stroke_linecap="round")
        )
    out.append(el("circle", cx=cx, cy=cy - 1, r=stroke * 0.75, fill=INK))
    return out, 2 * half + stroke


def android() -> list[str]:
    """The Pixel's (a Pixel 9 Pro, measured): time at the left; signal,
    wifi, battery at the right, the icons as tall as the time's capitals,
    the same gap between each."""
    cap = 29
    parts = [text_path("9:41", 42, 96, MID + 15, weight=500)]
    gap = 22
    right = 990.0
    # Battery, on its side: a rounded block three quarters full, its nub at
    # the right.
    bw, bh, rx, nub = 48, 27, 7, 4
    bx = right - nub - 2 - bw
    by = MID - bh / 2
    parts.append(el("rect", x=bx, y=by, width=bw, height=bh, rx=rx, fill=INK, opacity="0.28"))
    parts.append(
        '<clipPath id="bat">' + el("rect", x=bx, y=by, width=bw, height=bh, rx=rx) + "</clipPath>"
    )
    parts.append(
        el("rect", x=bx, y=by, width=bw * 0.74, height=bh, fill=INK, clip_path="url(#bat)")
    )
    parts.append(
        el(
            "rect",
            x=right - nub,
            y=MID - 5.5,
            width=nub,
            height=11,
            rx=1.5,
            fill=INK,
            opacity="0.28",
        )
    )
    right = bx - gap
    more, width = wifi(right, cap, 6)
    parts += more
    more, _ = signal(right - width - gap, cap, 5, 4, 7, 4.5, 2.5)
    return parts + more


def ios() -> list[str]:
    """The iPhone's: time centred in the left ear, the Dynamic Island in the
    middle, signal, wifi and battery in the right ear, as tall as each
    other, the same gap between each."""
    cap = 27
    # (The iPhone's own face isn't open: its clock is the Pixel's, bolder.)
    parts = [text_path("9:41", 43, 200, MID + 15.5, weight=620, middle=True)]
    parts.append(el("rect", x=438, y=MID - 28, width=204, height=56, rx=28, fill="#000000"))
    gap = 14
    right = 976.0
    # Battery, on its side: outline, fill, nub.
    bw, bh = 52, 26
    bx = right - 5 - bw
    by = MID - bh / 2
    parts.append(
        el(
            "rect",
            x=bx,
            y=by,
            width=bw,
            height=bh,
            rx=8,
            fill="none",
            stroke=INK,
            stroke_width=2.5,
            opacity="0.4",
        )
    )
    parts.append(
        el("rect", x=bx + 4.5, y=by + 4.5, width=(bw - 9) * 0.8, height=bh - 9, rx=4, fill=INK)
    )
    parts.append(el("path", d=f"M{right - 3} {MID - 5} a5 5 0 0 1 0 10 Z", fill=INK, opacity="0.4"))
    right = bx - gap
    more, width = wifi(right, cap, 5.5)
    parts += more
    more, _ = signal(right - width - gap, cap, 4, 4, 8, 4, 2)
    return parts + more


HEAD = {
    "android": "A Pixel's status bar over the top of a store capture: the time, then\n"
    "       signal, wifi and battery. Used by the Play slides, the feature graphic\n"
    "       and the website. Made by scripts/status_bars.py; edit that, not this.",
    "ios": "An iPhone's status bar over the top of a store capture: the time, the\n"
    "       Dynamic Island, then signal, wifi and battery. Used by the App Store\n"
    "       slides. Made by scripts/status_bars.py; edit that, not this.",
}


def main() -> None:
    for name, parts in (("android", android()), ("ios", ios())):
        body = "\n  ".join(parts)
        out = ROOT / "store" / "art" / f"status_{name}.svg"
        out.write_text(
            '<svg xmlns="http://www.w3.org/2000/svg"'
            f' viewBox="0 {CROP_TOP} 1080 {BAND - CROP_TOP}">\n'
            f"  <!-- {HEAD[name]} -->\n  {body}\n</svg>\n",
            encoding="utf-8",
        )
        print(f"wrote {out.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
