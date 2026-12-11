"""Number the closed regions of a muscle chart's line art.

Every white area the lines close off, inside the figure, is a region:
it is drawn with its number on `numbered.png` so a person (or Claude)
can say which muscle each is, in a `muscles.json` of {"number": "key"}.
`trace.py` then turns the named regions into the app's outlines.

    regions.py chart.png out_dir
"""

import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

# Lighter than this is paper; darker is line.
LINE = 140
# Smallest region kept, as a share of the picture's pixels.
MIN_AREA = 0.00015


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("chart")
    ap.add_argument("out")
    args = ap.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)

    grey = np.asarray(Image.open(args.chart).convert("L"), dtype=np.uint8)
    h, w = grey.shape
    paper = grey > LINE
    labels, n = ndimage.label(paper)
    # The background: every paper region touching the edge.
    edge = set(np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]])))
    sizes = ndimage.sum(np.ones_like(labels), labels, range(n + 1))
    keep = [i for i in range(1, n + 1) if i not in edge and sizes[i] >= MIN_AREA * w * h]
    # Renumber left to right, top to bottom by centre.
    centres = ndimage.center_of_mass(paper, labels, keep)
    order = sorted(
        zip(keep, centres, strict=True), key=lambda kc: (round(kc[1][1] / (w / 12)), kc[1][0])
    )
    regions = np.zeros_like(labels)
    info = {}
    for new, (old, (cy, cx)) in enumerate(order, 1):
        regions[labels == old] = new
        info[new] = {"x": cx / w, "y": cy / h, "area": int(sizes[old])}
    np.save(out / "regions.npy", regions)
    with (out / "regions.json").open("w") as f:
        json.dump(info, f, indent=1)

    # A picture to name them by: each region tinted, its number on it.
    rng = np.random.default_rng(3)
    tint = rng.integers(90, 255, size=(len(order) + 1, 3)).astype(np.uint8)
    tint[0] = 255
    rgb = tint[regions]
    rgb[~paper] = 0
    img = Image.fromarray(rgb).resize((w * 2, h * 2), Image.NEAREST)
    d = ImageDraw.Draw(img)
    try:
        font = ImageFont.truetype("DejaVuSans-Bold.ttf", 22)
    except OSError:
        font = ImageFont.load_default()
    for k, v in info.items():
        x, y = v["x"] * w * 2, v["y"] * h * 2
        d.text(
            (x, y),
            str(k),
            fill=(0, 0, 0),
            font=font,
            anchor="mm",
            stroke_width=3,
            stroke_fill=(255, 255, 255),
        )
    img.save(out / "numbered.png")
    print(f"{len(order)} regions")


if __name__ == "__main__":
    main()
