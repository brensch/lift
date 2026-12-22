"""Measure the front head's face on each body chart, for BodyChart.face in
app/lib/widgets/body/body_figure.dart: the largest square (as drawn) inside
the head's outline and clear of its ink, centred across the head.

    python3 tools/body_map/face.py
"""

import re
from pathlib import Path

BODY = Path(__file__).resolve().parents[2] / "app/lib/widgets/body"
# Clear of the outline's ink, on each side, as a share of the chart's width.
INSET = 0.006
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
    """The largest square inside the head, on its middle: left, top, right,
    bottom as shares of the chart's width and height."""
    rows = {y: across(outlines, y / 1000) for y in range(300)}
    rows = {y: r for y, r in rows.items() if r}
    top = min(rows)
    head = {y: r for y, r in rows.items() if y < top + HEAD * 1000}
    middle = sum(r[0] + r[1] for r in head.values()) / (2 * len(head))

    def fits(start: int, side: int) -> bool:
        half = side / 1000 / aspect / 2 + INSET
        return all(
            (r := head.get(y)) and r[0] <= middle - half and r[1] >= middle + half
            for y in range(start, start + side + 1)
        )

    best = (top, 0)
    for start in head:
        side = best[1]
        while fits(start, side + 1):
            side += 1
        if side > best[1]:
            best = (start, side)
    start, side = best
    half = side / 1000 / aspect / 2
    return middle - half, start / 1000, middle + half, (start + side) / 1000


for file, name in (("body_regions.dart", "body"), ("body_regions_female.dart", "female")):
    left, top, right, bottom = face(*load(BODY / file, name))
    print(f"{name}: Rect.fromLTRB({left:.3f}, {top:.3f}, {right:.3f}, {bottom:.3f})")
