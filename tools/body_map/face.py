"""Measure the front head's face on each body chart, for BodyChart.face in
app/lib/widgets/body/body_figure.dart: a square well taller than the front
head, on its middle (lower where it would leave the chart).

    python3 tools/body_map/face.py
"""

import re
from pathlib import Path

BODY = Path(__file__).resolve().parents[2] / "app/lib/widgets/body"
# The emoji's side over the head's height: it spills well past the head, so
# it reads at the size the figure is drawn on Home.
SIZE = 2.2
# The neck is at most this much of the head's widest.
NECK = 0.7
# How far above the chart's top the face may reach, as a share of its height.
RAISE = 0.045
# The head is this much of the chart's height from its top, at most.
HEAD = 0.15


def load(path: Path, name: str) -> tuple[list[list[tuple[float, float]]], float]:
    """The chart's silhouette, and its width over its height."""
    src = path.read_text()
    aspect = float(re.search(rf"const {name}Aspect = ([0-9.]+);", src).group(1))
    block = src.split(f"const {name}Regions")[1].split("  '': [", 1)[1].split("\n  ],", 1)[0]
    outlines = []
    for found in re.findall(r"\[([^\[\]]+)\]", block):
        v = [float(n) for n in found.split(",") if n.strip()]
        outlines.append(list(zip(v[0::2], v[1::2], strict=True)))
    return outlines, aspect


def across(outlines, y: float) -> tuple[float, float] | None:
    """Where the front figure (the chart's left half) is at height y."""
    xs = []
    for pts in outlines:
        for (x1, y1), (x2, y2) in zip(pts, pts[1:] + pts[:1], strict=True):
            if (y1 <= y < y2) or (y2 <= y < y1):
                x = x1 + (y - y1) * (x2 - x1) / (y2 - y1)
                if x < 0.5:
                    xs.append(x)
    return (min(xs), max(xs)) if xs else None


def face(outlines, aspect: float) -> tuple[float, float, float, float]:
    """A square SIZE times the head's height, on the head's middle: left,
    top, right, bottom as shares of the chart's width and height."""
    rows = {y: across(outlines, y / 1000) for y in range(300)}
    rows = {y: r for y, r in rows.items() if r}
    top = min(rows)
    head = {y: r for y, r in rows.items() if y < top + HEAD * 1000}
    # The chin: below the head's widest row, the first as narrow as the neck.
    width = {y: r[1] - r[0] for y, r in head.items()}
    widest = max(width, key=width.get)
    chin = next(y for y in sorted(width) if y > widest and width[y] <= NECK * width[widest])
    middle = sum(r[0] + r[1] for r in head.values()) / (2 * len(head))
    side = SIZE * (chin - top) / 1000
    # On the head's middle, moved down as far as it must to reach no more than
    # RAISE above the chart.
    centre = max((top + chin) / 2000, side / 2 - RAISE)
    half = side / aspect / 2
    return middle - half, centre - side / 2, middle + half, centre + side / 2


for file, name in (("body_regions.dart", "body"), ("body_regions_female.dart", "female")):
    left, top, right, bottom = face(*load(BODY / file, name))
    print(f"{name}: Rect.fromLTRB({left:.3f}, {top:.3f}, {right:.3f}, {bottom:.3f})")
