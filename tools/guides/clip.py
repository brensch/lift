"""Turn a clip from Google Flow into a lift's guide.

    python tools/guides/clip.py reverse_lunge          # his and hers
    python tools/guides/clip.py reverse_lunge --check  # a sheet to look at

Reads `clips/<lift>.mp4` (the men's body) and `clips/<lift>_f.mp4` (the
women's), and writes `app/assets/guides/<lift>/guide.webp` and
`guide_f.webp`. A clip that ends where it starts is a whole rep and loops as
it is; one that ends somewhere else is half of one, and is played there and
back. `shots.md` says how the clips are made.
"""

import argparse
import pathlib
import subprocess
import tempfile

import encode
import numpy as np
from PIL import Image

HERE = pathlib.Path(__file__).parent
GUIDES = HERE.parent.parent / "app/assets/guides"

HEIGHT = 720
COLOURS = 24
# A whole rep keeps every second frame of the clip's 24 a second. Half of one
# is played twice, so it keeps about this many, however short the movement:
# some 40 frames a rep, each shown for this long, which is about three seconds.
WHOLE_STEP = 2
HALF_FRAMES = 22
FRAME_MS = 62
# How long it holds still at each end of the rep.
HOLD_MS = 350
# Paper: the clips' white is a little grey, and grains. At or above this it
# is see-through.
PAPER = 232.0
# How far apart two frames can be and still count as the same place, as a
# part of how far apart the clip's frames ever get. A whole rep's two ends
# are the same place; a frame near an end is that end, held still. It is a
# part and not a number of pixels because a pushdown moves a forearm and a
# squat the whole body.
SAME = 0.3
STILL = 0.04
THERE = 0.15
# The frame a clip starts from, when it does something else first: both push
# presses sink deeper first, then pass the short dip again on the way up.
STARTS = {"push_press": 22, "push_press_f": 21}
# The frame a clip ends at, when it goes on after the movement: the arm or
# the dumbbells sink a little again at the top.
ENDS = {"incline_dumbbell_curl_f": 62, "cable_lateral_raise": 36, "dumbbell_shrug": 36}


def read(clip: pathlib.Path) -> list[np.ndarray]:
    with tempfile.TemporaryDirectory() as folder:
        frames = pathlib.Path(folder) / "%04d.png"
        subprocess.run(["ffmpeg", "-v", "error", "-i", clip, frames], check=True)
        return [
            np.array(Image.open(f).convert("RGB")).astype(np.float32)
            for f in sorted(pathlib.Path(folder).glob("*.png"))
        ]


def change(a: np.ndarray, b: np.ndarray) -> float:
    """How many pixels in a thousand are ink in only one of the two. Ink,
    not colour: the paper's grain changes in every frame."""
    return float(((a.min(2) < 160) != (b.min(2) < 160)).mean() * 1000)


def moving(frames: list[np.ndarray], reach: float) -> list[np.ndarray]:
    """The frames without the stillness at either end."""
    still = STILL * reach
    start = next(i for i, f in enumerate(frames) if change(frames[0], f) > still)
    end = next(i for i, f in enumerate(reversed(frames)) if change(frames[-1], f) > still)
    return frames[max(0, start - 1) : len(frames) - max(0, end - 1)]


def once(frames: list[np.ndarray], reach: float) -> list[np.ndarray]:
    """Half a rep, up to the first time it gets to the far end: a short
    movement is sometimes drawn down and up again before the clip is over."""
    away = [change(frames[-1], f) / reach for f in frames]
    there = next(i for i, a in enumerate(away) if a < THERE)
    if max(away[there:]) < SAME:
        return frames
    while away[there + 1] < away[there]:
        there += 1
    return frames[: there + 1]


def keyed(frames: list[np.ndarray]) -> list[Image.Image]:
    """The drawing cut off its paper, cropped to all it reaches."""
    ink = np.any([f.min(2) < 200 for f in frames], axis=0)
    ys, xs = np.nonzero(ink)
    rows = slice(max(0, ys.min() - 6), ys.max() + 7)
    columns = slice(max(0, xs.min() - 6), xs.max() + 7)
    out = []
    for frame in frames:
        f = frame[rows, columns]
        alpha = np.clip((PAPER - f.min(2)) / (PAPER - 20), 0, 1)
        shown = np.maximum(alpha, 1e-3)[..., None]
        colour = np.clip((f - PAPER * (1 - shown)) / shown, 0, 255)
        colour[alpha == 0] = 0
        cut = np.dstack([colour, alpha * 255]).round().astype(np.uint8)
        image = Image.fromarray(cut, "RGBA")
        scale = min(1.0, HEIGHT / image.height)
        size = (round(image.width * scale), round(image.height * scale))
        out.append(image.resize(size, Image.Resampling.LANCZOS))
    return out


def rep(clip: pathlib.Path) -> tuple[list[Image.Image], list[int]]:
    """One rep's frames, and how long each is shown."""
    frames = read(clip)[STARTS.get(clip.stem, 0) : ENDS.get(clip.stem)]
    reach = max(change(frames[0], f) for f in frames)
    whole = change(frames[0], frames[-1]) < SAME * reach
    frames = moving(frames if whole else once(frames, reach), reach)
    last = frames[-1]
    half_step = max(1, round(len(frames) / HALF_FRAMES))
    frames = frames[:: WHOLE_STEP if whole else half_step]
    if not whole and frames[-1] is not last:
        frames.append(last)
    cut = keyed(frames)
    times = [FRAME_MS] * len(cut)
    times[0] = HOLD_MS
    if whole:
        return cut, times
    times[-1] = HOLD_MS
    return cut + cut[-2:0:-1], times + [FRAME_MS] * (len(cut) - 2)


def sheet(frames: list[Image.Image], out: pathlib.Path) -> None:
    """Eighteen of the frames on one page, to look the rep over."""
    shown = [frames[round(i * (len(frames) - 1) / 17)] for i in range(18)]
    w, h = shown[0].width // 2, shown[0].height // 2
    page = Image.new("RGB", (w * 9, h * 2), "white")
    for i, f in enumerate(shown):
        small = f.resize((w, h))
        page.paste(small, (w * (i % 9), h * (i // 9)), small)
    page.save(out)


def main() -> None:
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("lifts", nargs="+")
    args.add_argument("--check", action="store_true", help="write a sheet, no guide")
    given = args.parse_args()
    encode.COLOURS = COLOURS
    for lift in given.lifts:
        for suffix in ("", "_f"):
            clip = HERE / f"clips/{lift}{suffix}.mp4"
            if not clip.exists():
                continue
            frames, times = rep(clip)
            if given.check:
                out = pathlib.Path(tempfile.gettempdir()) / f"{lift}{suffix}.png"
                sheet(frames, out)
                print(out)
                continue
            out = GUIDES / lift / f"guide{suffix}.webp"
            out.parent.mkdir(exist_ok=True)
            encode.save_guide(frames, times, str(out))
            kb = out.stat().st_size // 1000
            print(f"{lift}{suffix}: {len(frames)} frames, {sum(times)} ms, {kb} KB")


if __name__ == "__main__":
    main()
