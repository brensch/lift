"""Turn the muscle chart (Gemini's line art of the guides' character,
front and back) into the app's body: the lines, and each muscle's region.

The chart's inner lines don't all close, so the regions grow from seeds
(SEEDS: points on each muscle, by muscle key; "" for what is no muscle,
like the head, hands, feet and shorts) across the figure until they meet,
the drawn lines walling them where there are lines (a watershed on the
ink). Writes:

  app/lib/widgets/body/body_regions.dart the ink's outlines, each
                                         muscle's, and the silhouette's
                                         under '' (bodyAspect,
                                         bodyRegions, bodyLines)

or, with --name female, body_regions_female.dart (femaleAspect,
femaleRegions, femaleLines): the women's chart, its seeds picked on its
own numbered picture, with the same muscle keys.

Each figure is then made symmetric, its left half mirrored onto its
right.

    segment.py tools/body_map/chart.jpg . [preview.png] \
        --seeds tools/body_map/seeds_bare.json
    segment.py tools/body_map/chart_female.jpg . [preview.png] \
        --seeds tools/body_map/seeds_female.json --name female
"""

import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage
from skimage import measure, segmentation

# Seeds, several to a muscle, picked on the numbered picture `regions.py`
# draws (twice the chart's size, shown at 2576 wide): its points times
# SEED_SCALE are the chart's pixels.
SEED_SCALE = 1.19
# The chart's pixels left between the front and the back.
GAP = 60
SEEDS = {
    "": [
        # Front: head, neck, hands, waistband, shorts, shins, feet.
        (1008, 126),
        (1008, 205),
        (858, 580),
        (1155, 580),
        (1008, 500),
        (1008, 560),
        (933, 866),
        (1082, 866),
        (905, 1020),
        (1110, 1020),
        # Back: head, hands, waistband, ankles, feet.
        (1570, 117),
        (1420, 590),
        (1720, 590),
        (1570, 487),
        (1488, 965),
        (1653, 965),
        (1488, 1010),
        (1650, 1010),
    ],
    "chest": [(958, 295), (1057, 295)],
    "shoulders": [(893, 275), (1122, 275)],
    "biceps": [(889, 360), (1126, 360)],
    "triceps": [
        (862, 358),
        (1152, 358),
        (1443, 348),
        (1697, 348),
        (1420, 385),
        (1720, 385),
    ],
    "forearms": [
        (855, 468),
        (1160, 468),
        (878, 458),
        (1136, 458),
        (1418, 475),
        (1722, 475),
        (1427, 500),
        (1713, 500),
    ],
    "core": [(1008, 373), (1008, 440), (925, 358), (1090, 358)],
    "traps": [(950, 228), (1065, 228), (1570, 258), (1570, 200)],
    "quads": [(937, 676), (1078, 676)],
    "adductors": [(982, 640), (1028, 640)],
    "rear_delts": [(1457, 270), (1684, 270)],
    "back": [
        (1570, 395),
        (1505, 455),
        (1637, 455),
        (1495, 300),
        (1645, 300),
    ],
    "glutes": [(1570, 563), (1570, 506), (1520, 560), (1620, 560)],
    "hamstrings": [
        (1506, 686),
        (1543, 686),
        (1599, 686),
        (1635, 686),
        (1474, 648),
        (1667, 648),
    ],
    "calves": [(1497, 815), (1645, 815)],
}

# Lines the chart doesn't draw but a muscle ends at, as walls the regions
# meet at and the lines picture doesn't show: (x, y, x, y) in the seeds'
# points. The abs end across the tips of the obliques.
CUTS = [(979, 523, 1033, 524)]

# How far, in pixels, the edges between muscles are smoothed.
SMOOTH = 6.0

# Darker than this is ink.
INK = 150
# How far a traced outline may stray from the pixels, in pixels.
TOLERANCE = 1.5
# The lines are drawn as shapes, so they keep closer to the ink.
LINE_TOLERANCE = 0.35


def outlines(mask: np.ndarray, min_px: int) -> list[np.ndarray]:
    img = Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.5))
    padded = np.pad(np.asarray(img, dtype=np.float32) / 255, 1)
    out = []
    for c in measure.find_contours(padded, 0.5):
        c = measure.approximate_polygon(c, TOLERANCE) - 1
        if len(c) < 4:
            continue
        y, x = c[:, 0], c[:, 1]
        area = 0.5 * abs(np.dot(x, np.roll(y, 1)) - np.dot(y, np.roll(x, 1)))
        if area >= min_px:
            out.append(c)
    return out


def ink_outlines(g: np.ndarray, min_px: float) -> list[np.ndarray]:
    """The ink as shapes: the outlines where the grey crosses INK, traced
    between pixels, the gaps inside a line's loop holes when filled
    even-odd."""
    padded = np.pad(g, 1, constant_values=255.0)
    out = []
    for c in measure.find_contours(padded, INK):
        c = measure.approximate_polygon(c, LINE_TOLERANCE) - 1
        if len(c) < 4:
            continue
        y, x = c[:, 0], c[:, 1]
        area = 0.5 * abs(np.dot(x, np.roll(y, 1)) - np.dot(y, np.roll(x, 1)))
        if area >= min_px:
            out.append(c)
    return out


def axis(solid: np.ndarray, lo: int, hi: int) -> int:
    """Twice the column the figure in columns lo to hi is most nearly
    symmetric about."""
    cols = np.nonzero(solid[:, lo:hi].any(axis=0))[0] + lo
    left, right = cols[0], cols[-1]
    best, best_miss = left + right, None
    for twice in range(left + right - 20, left + right + 21):
        xs = np.arange(lo, hi)
        mx = twice - xs
        ok = (mx >= lo) & (mx < hi)
        miss = np.count_nonzero(solid[:, xs[ok]] != solid[:, mx[ok]])
        if best_miss is None or miss < best_miss:
            best, best_miss = twice, miss
    return best


def mirrored(a: np.ndarray, lo: int, hi: int, twice: int) -> np.ndarray:
    """a with columns lo to hi right of the axis (twice its column) the
    mirror of those left of it."""
    a = a.copy()
    xs = np.arange(lo, hi)
    xs = xs[2 * xs > twice]
    mx = twice - xs
    ok = mx >= lo
    a[:, xs[ok]] = a[:, mx[ok]]
    return a


def smoothed(labels: np.ndarray, solid: np.ndarray, sigma: float) -> np.ndarray:
    """Each pixel of the figures to the label most of its blurred
    neighbourhood has."""
    ids = [i for i in np.unique(labels) if i]
    best = np.zeros(labels.shape, dtype=np.float32)
    out = np.zeros_like(labels)
    for i in ids:
        weight = ndimage.gaussian_filter((labels == i).astype(np.float32), sigma)
        take = weight > best
        best[take] = weight[take]
        out[take] = i
    out[~solid] = 0
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("chart")
    ap.add_argument("repo")
    ap.add_argument("preview", nargs="?")
    ap.add_argument("--seeds", help="a JSON of seeds in place of SEEDS")
    ap.add_argument(
        "--name",
        default="body",
        help="the chart's name: its file (body_regions_NAME.dart, but for "
        "'body') and its constants' prefix",
    )
    args = ap.parse_args()

    grey = np.asarray(Image.open(args.chart).convert("L"), dtype=np.float32)
    ink = grey < INK
    # The figures: everything the outline closes off, the outline too.
    solid = ndimage.binary_fill_holes(ndimage.binary_closing(ink, iterations=3))
    solid = ndimage.binary_opening(solid, iterations=2)

    seeds, cuts, seed_scale = SEEDS, CUTS, SEED_SCALE
    if args.seeds:
        with Path(args.seeds).open() as f:
            given = json.load(f)
        # A chart of its own: its own cuts, and seeds picked on its numbered
        # picture (at 2576 wide) scaled to its pixels.
        if "_cuts" in given:
            cuts = given.pop("_cuts")
            seed_scale = grey.shape[1] / 2576
        seeds = {k: [tuple(p) for p in v] for k, v in given.items()}
    keys = list(seeds)
    markers = np.zeros(grey.shape, dtype=np.int32)
    for i, key in enumerate(keys, 1):
        for x, y in seeds[key]:
            x, y = round(x * seed_scale), round(y * seed_scale)
            markers[y - 4 : y + 5, x - 4 : x + 5] = i
    markers[~solid] = 0
    # Flood from the seeds up the ink: lines wall the regions.
    walls = Image.new("L", (grey.shape[1], grey.shape[0]))
    draw = ImageDraw.Draw(walls)
    for cut in cuts:
        draw.line([round(v * seed_scale) for v in cut], fill=255, width=5)
    elevation = np.maximum(ndimage.gaussian_filter(255 - grey, 1.0), np.asarray(walls))
    labels = segmentation.watershed(elevation, markers, mask=solid)

    # Crop to the figures, with a margin.
    ys, xs = np.nonzero(solid)
    pad = 12
    y0, y1 = max(ys.min() - pad, 0), min(ys.max() + pad, grey.shape[0])
    x0, x1 = max(xs.min() - pad, 0), min(xs.max() + pad, grey.shape[1])
    labels, solid, g = labels[y0:y1, x0:x1], solid[y0:y1, x0:x1], grey[y0:y1, x0:x1]
    # Front and back close together: the empty columns between them cut to
    # GAP, so the figure takes less of Home's width.
    filled = solid.any(axis=0)
    width = len(filled)
    empty = [i for i in range(width // 4, 3 * width // 4) if not filled[i]]
    if len(empty) > GAP:
        keep = np.r_[0 : empty[0] + GAP // 2, empty[-1] - GAP // 2 + 1 : width]
        labels, solid, g = labels[:, keep], solid[:, keep], g[:, keep]
    # Each figure is its left half and that half mirrored: the drawing
    # isn't quite symmetric, and the regions grown on it are less so.
    filled = solid.any(axis=0)
    gap = [i for i in range(len(filled) // 4, 3 * len(filled) // 4) if not filled[i]]
    split = (gap[0] + gap[-1]) // 2
    for lo, hi in ((0, split), (split, len(filled))):
        labels, solid, g = (mirrored(a, lo, hi, axis(solid, lo, hi)) for a in (labels, solid, g))
    h, w = solid.shape
    min_px = int(0.00005 * w * h)

    # The ink as shapes, drawn over the fills at any size and at once (a
    # picture is decoded a frame or more late, and blurs when scaled).
    lines = ink_outlines(g, 2.0)

    # Where two muscles meet with no ink between them, the flood leaves a
    # ragged edge: give each pixel to the muscle most of its neighbourhood
    # is, so those edges are smooth curves (where there is ink, it covers
    # the edge anyway).
    labels = smoothed(labels, solid, SMOOTH)

    regions = {"": outlines(solid, min_px * 4)}
    for i, key in enumerate(keys, 1):
        if key:
            regions[key] = outlines(labels == i, min_px)

    def pts(c):
        return ", ".join(f"{x / w:.4f}, {y / h:.4f}" for y, x in c)

    out = [
        "// Made by tools/body_map/segment.py from the muscle chart; run it",
        "// again rather than edit this.",
        "",
        "/// The figures' width over their height.",
        f"const {args.name}Aspect = {w / h:.4f};",
        "",
        "/// Each muscle's outlines, by muscle key, and the silhouette's under",
        "/// `''`: x, y, x, y… as fractions of the width and height, an",
        "/// outline each, filled even-odd.",
        f"const {args.name}Regions = <String, List<List<double>>>{{",
    ]
    for key, cs in regions.items():
        out.append(f"  '{key}': [")
        out += [f"    [{pts(c)}]," for c in cs]
        out.append("  ],")
    out.append("};")
    out += [
        "",
        "/// The chart's lines as outlines, the same way: filled even-odd in",
        "/// the text's colour over the muscles.",
        f"const {args.name}Lines = <List<double>>[",
    ]
    out += [f"  [{pts(c)}]," for c in lines]
    out.append("];")
    file = "body_regions.dart" if args.name == "body" else f"body_regions_{args.name}.dart"
    with (Path(args.repo) / "app/lib/widgets/body/" / file).open("w") as f:
        f.write("\n".join(out) + "\n")

    if args.preview:
        rng = np.random.default_rng(5)
        tint = rng.integers(80, 255, size=(len(keys) + 1, 3)).astype(np.uint8)
        tint[0] = 255
        tint[1] = 225
        rgb = tint[labels]
        rgb[g < INK] = 0
        Image.fromarray(rgb).save(args.preview)
    for key, cs in regions.items():
        print(f"{key or 'body'}: {len(cs)} pieces")
    print(f"lines: {len(lines)} pieces, {sum(len(c) for c in lines)} points")


if __name__ == "__main__":
    main()
