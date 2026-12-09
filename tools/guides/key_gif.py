"""Turn a guide animation on white (a GIF from Gemini) into one animated
WebP for `app/assets/guides/<lift>/guide.webp`.

    key_gif.py IN.gif OUT.webp [--size 360] [--erase X0,Y0,X1,Y1 ...]

White is keyed out by colour-to-alpha: pure white goes clear, and every
other colour keeps the strength it had over white, so the drawing sits on
any light background as it did on the page (the white body included,
which a cut-out would have to tell apart from the background). Every
frame is cropped to one box around everything that moves, so nothing
shifts, and keeps the source's timing and its loop. --erase blanks a box
(source pixels) in every frame first: an inset or a logo Gemini added.
"""

import argparse

import numpy as np
from PIL import Image, ImageSequence

ap = argparse.ArgumentParser()
ap.add_argument("src")
ap.add_argument("out")
ap.add_argument("--size", type=int, default=360)
ap.add_argument("--quality", type=int, default=70)
ap.add_argument("--erase", action="append", default=[])
args = ap.parse_args()
erase = [tuple(int(v) for v in e.split(",")) for e in args.erase]

src = Image.open(args.src)
frames, durations = [], []
for f in ImageSequence.Iterator(src):
    durations.append(f.info.get("duration", 100))
    c = np.array(f.convert("RGB")).astype(np.float32)
    for x0, y0, x1, y1 in erase:
        c[y0:y1, x0:x1] = 255
    # Alpha: how far the darkest channel is from white. Colour: what, laid
    # over white at that alpha, gives back the pixel.
    a = (255 - c.min(axis=2)) / 255
    a = np.where(a < 0.04, 0, a)  # paper noise
    safe = np.maximum(a, 1e-6)[..., None]
    rgb = np.clip((c - 255 * (1 - safe)) / safe, 0, 255)
    frames.append(np.dstack([rgb, a * 255]).astype(np.uint8))

seen = np.zeros(frames[0].shape[:2], bool)
for f in frames:
    seen |= f[..., 3] > 24
ys, xs = np.nonzero(seen)
pad = 8
y0, y1 = max(0, ys.min() - pad), ys.max() + pad
x0, x1 = max(0, xs.min() - pad), xs.max() + pad

out = []
for f in frames:
    img = Image.fromarray(f[y0:y1, x0:x1], "RGBA")
    img.thumbnail((args.size, args.size), Image.LANCZOS)
    out.append(img)
out[0].save(
    args.out,
    "WEBP",
    save_all=True,
    append_images=out[1:],
    duration=durations,
    loop=0,
    quality=args.quality,
    alpha_quality=args.quality,
    method=6,
)
print(args.out, out[0].size, len(out), "frames")
