"""Cut a Gemini sheet of a rep's frames into one image per frame for
`app/assets/guides/<lift>/`.

    split_sheet.py SHEET OUT_DIR [--cols 2 --rows 2] [--size 480]

Frames read left to right, top to bottom. A sheet with no transparency
has its paper colour (sampled from the corners) taken out. In each frame
only the figure and its bar are kept: specks, the frame numbers and the
grid lines are dropped. Every frame is shifted so its bottom (feet, legs,
a bench: what holds still) lies on the first frame's, and all are cropped to one shared box, so
the figure doesn't jump from frame to frame.
"""

import argparse
import pathlib

import numpy as np
from PIL import Image
from scipy import ndimage

ap = argparse.ArgumentParser()
ap.add_argument("sheet")
ap.add_argument("out")
ap.add_argument("--cols", type=int, default=2)
ap.add_argument("--rows", type=int, default=2)
ap.add_argument("--size", type=int, default=480)
args = ap.parse_args()

src = Image.open(args.sheet)
had_alpha = src.mode in ("RGBA", "LA")
im = np.array(src.convert("RGBA")).astype(np.float32)
if not had_alpha:
    # Paper colour: the median of the four corners. Alpha grows with the
    # distance from it, so anti-aliased edges keep their softness.
    k = 24
    corners = np.concatenate(
        [
            im[:k, :k, :3].reshape(-1, 3),
            im[:k, -k:, :3].reshape(-1, 3),
            im[-k:, :k, :3].reshape(-1, 3),
            im[-k:, -k:, :3].reshape(-1, 3),
        ]
    )
    paper = np.median(corners, axis=0)
    dist = np.abs(im[..., :3] - paper).max(axis=2)
    im[..., 3] = np.clip((dist - 40) / 60, 0, 1) * 255
im = im.astype(np.uint8)

H, W = im.shape[:2]
ch, cw = H // args.rows, W // args.cols
frames = []
for r in range(args.rows):
    for c in range(args.cols):
        q = im[r * ch : (r + 1) * ch, c * cw : (c + 1) * cw].copy()
        m = 6  # the grid lines sit on the cell edges
        q[:m, :, 3] = 0
        q[-m:, :, 3] = 0
        q[:, :m, 3] = 0
        q[:, -m:, 3] = 0
        # The frame number, top left: grey, where the figure is only
        # black, white and red.
        corner = q[: ch // 9, : cw // 6]
        rgb = corner[..., :3].astype(int)
        grey = (
            (rgb.max(axis=2) > 90)
            & (rgb.max(axis=2) - rgb.min(axis=2) < 40)
            & (rgb.max(axis=2) < 230)
        )
        corner[..., 3] = np.where(grey, 0, corner[..., 3])
        solid = q[..., 3] > 128
        lab, n = ndimage.label(ndimage.binary_closing(solid, iterations=3))
        sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
        keep = np.isin(lab, [i for i, s in enumerate(sizes, 1) if s > sizes.max() * 0.05])
        q[..., 3] = np.where(ndimage.binary_dilation(keep, iterations=2), q[..., 3], 0)
        frames.append(q)


def bottom_shift(q, ref):
    """How far to move frame q so the part of it that holds still (the
    bottom of the figure: feet, legs, a bench) lies on the first frame's:
    the peak of the two bottoms' cross-correlation."""

    def low(f):
        a = (f[..., 3] > 128).astype(np.float32)
        ys = np.nonzero(a.any(axis=1))[0]
        cut = int(ys.max() - (ys.max() - ys.min()) * 0.35)
        a[:cut] = 0
        return a

    fa, fb = np.fft.rfft2(low(ref)), np.fft.rfft2(low(q))
    corr = np.fft.irfft2(fa * np.conj(fb), s=q.shape[:2])
    dy, dx = np.unravel_index(np.argmax(corr), corr.shape)
    h, w = corr.shape
    return (dy - h if dy > h // 2 else dy), (dx - w if dx > w // 2 else dx)


# Centre the first frame's figure in its cell, then lay every frame on it.
ys, xs = np.nonzero(frames[0][..., 3] > 128)
base = (ch // 2 - (ys.min() + ys.max()) // 2, cw // 2 - (xs.min() + xs.max()) // 2)
pad = cw  # room to shift into
shifted = []
for q in frames:
    dy, dx = bottom_shift(q, frames[0])
    dy, dx = dy + base[0], dx + base[1]
    canvas = np.zeros((ch + 2 * pad, cw + 2 * pad, 4), np.uint8)
    canvas[pad + dy : pad + dy + ch, pad + dx : pad + dx + cw] = q
    shifted.append(canvas)

boxes = [np.nonzero(s[..., 3] > 16) for s in shifted]
top = min(b[0].min() for b in boxes)
bottom = max(b[0].max() for b in boxes)
left = min(b[1].min() for b in boxes)
right = max(b[1].max() for b in boxes)
# Square up around the middle so the figure stays centred.
cx = (left + right) / 2
half = max(right - left, bottom - top) / 2 + 12
x0, x1 = int(cx - half), int(cx + half)
y1 = bottom + 12
y0 = int(y1 - 2 * half)

out = pathlib.Path(args.out)
out.mkdir(parents=True, exist_ok=True)
for old in out.glob("*.webp"):
    old.unlink()
for i, s in enumerate(shifted, 1):
    img = Image.fromarray(s[max(0, y0) : y1, x0:x1])
    img.thumbnail((args.size, args.size), Image.LANCZOS)
    img.save(out / f"{i}.webp", "WEBP", quality=80, method=6)
    print(out / f"{i}.webp", img.size)
