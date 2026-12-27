"""Write a guide's frames as the app's animated WebP: small enough that
76 of them ship in the app.

The drawings are flat line art, so one palette of a few dozen colours,
shared by every frame of the loop, holds them exactly as drawn (soft
edges included), and lossless WebP of a few colours is a third the size
of lossy at quality 70. Sharing the palette keeps a still part of the
drawing the same pixels in every frame, which the animation stores once.

A rep drawn there and back shows most of its frames twice. Those are kept
once too: the file holds each frame that differs, then a PLAY chunk, a
byte for every frame shown saying which of them it is. The app puts them
back in that order as it reads the file (`guide_frames.dart`); anything
else that opens it plays each frame once.

`python3 encode.py <guide.webp>...` does that to guides already made.
"""

import io
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

from PIL import Image, ImageChops, ImageSequence

COLOURS = 32


def save_guide(frames: list[Image.Image], durations: list[int], out: str) -> None:
    """Save RGBA [frames] (one size) as a looping WebP at [out]."""
    w, h = frames[0].size
    strip = Image.new("RGBA", (w, h * len(frames)))
    for i, f in enumerate(frames):
        strip.paste(f.convert("RGBA"), (0, h * i))
    flat = strip.quantize(
        COLOURS, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE
    ).convert("RGBA")
    shown = [flat.crop((0, h * i, w, h * (i + 1))) for i in range(len(frames))]
    webp = io.BytesIO()
    shown[0].save(
        webp,
        "WEBP",
        save_all=True,
        append_images=shown[1:],
        duration=durations,
        loop=0,
        lossless=True,
        quality=100,
        method=6,
    )
    Path(out).write_bytes(frames_once(webp.getvalue()))


Chunk = tuple[bytes, bytes]


def frames_once(webp: bytes) -> bytes:
    """The animation [webp] with frames shown more than once kept once: as
    it was if it has none, or is no smaller for it."""
    chunks = _chunks(webp)
    if any(name == b"PLAY" for name, _ in chunks):
        return webp
    shown = _shown(webp)
    looks = [(f.tobytes(), ms) for f, ms in shown]
    kept = list(dict.fromkeys(looks))
    order = bytes(kept.index(look) for look in looks)
    if len(kept) == len(looks):
        return webp
    frames = []
    for k in range(len(kept)):
        frame, ms = shown[order.index(k)]
        # What it is shown after, going there or coming back. The first of
        # the loop is drawn on nothing.
        after = {order[i - 1] for i in range(1, len(order)) if order[i] == k}
        befores = [shown[order.index(b)][0] for b in after]
        frames.append(_frame(frame, ms, befores if order[0] != k else []))
    head = [c for c in chunks if c[0] != b"ANMF"]
    played = _webp(head + [(b"ANMF", frames[k]) for k in order])
    if [(f.tobytes(), ms) for f, ms in _shown(played)] != looks:
        raise SystemExit("the frames kept once don't play as they did")
    once = _webp(head + [(b"ANMF", f) for f in frames] + [(b"PLAY", order)])
    return once if len(once) < len(webp) else webp


def _frame(frame: Image.Image, ms: int, befores: list[Image.Image]) -> bytes:
    """[frame] as an animation's: only the part of it that isn't already
    there after every one of [befores], or all of it when there are none."""
    left, top, right, bottom = 0, 0, *frame.size
    if befores:
        changed = [box for b in befores if (box := _box(frame, b))]
        # A frame can only sit at an even place.
        left = min(b[0] for b in changed) // 2 * 2
        top = min(b[1] for b in changed) // 2 * 2
        right = max(b[2] for b in changed)
        bottom = max(b[3] for b in changed)
    still = io.BytesIO()
    frame.crop((left, top, right, bottom)).save(still, "WEBP", lossless=True, quality=100, method=6)
    picture = [c for c in _chunks(still.getvalue()) if c[0] == b"VP8L"]
    replaces_what_is_under_it = 0b10
    numbers = (left // 2, top // 2, right - left - 1, bottom - top - 1, ms)
    return (
        b"".join(n.to_bytes(3, "little") for n in numbers)
        + bytes([replaces_what_is_under_it])
        + _join(picture)
    )


def _box(a: Image.Image, b: Image.Image) -> tuple[int, int, int, int] | None:
    """Where [a] and [b] differ, in colour or in what is seen through."""
    return ImageChops.difference(a, b).getbbox(alpha_only=False)


def _shown(webp: bytes) -> list[tuple[Image.Image, int]]:
    """Every frame as it is shown, and for how long. What is seen through
    is the same nothing, whatever colour the file gives it."""
    image = Image.open(io.BytesIO(webp))
    frames = []
    for f in ImageSequence.Iterator(image):
        rgba = f.convert("RGBA")
        clear = Image.new("RGBA", rgba.size)
        seen = rgba.getchannel("A").point(lambda a: 255 if a else 0)
        frames.append((Image.composite(rgba, clear, seen), f.info["duration"]))
    return frames


def _chunks(webp: bytes) -> list[Chunk]:
    at, chunks = 12, []
    while at < len(webp):
        size = int.from_bytes(webp[at + 4 : at + 8], "little")
        chunks.append((webp[at : at + 4], webp[at + 8 : at + 8 + size]))
        at += 8 + size + size % 2
    return chunks


def _join(chunks: list[Chunk]) -> bytes:
    return b"".join(
        name + len(data).to_bytes(4, "little") + data + b"\0" * (len(data) % 2)
        for name, data in chunks
    )


def _webp(chunks: list[Chunk]) -> bytes:
    body = b"WEBP" + _join(chunks)
    return b"RIFF" + len(body).to_bytes(4, "little") + body


def _rewrite(path: str) -> str:
    before = Path(path).read_bytes()
    after = frames_once(before)
    Path(path).write_bytes(after)
    return f"{path}: {len(before)} -> {len(after)}"


if __name__ == "__main__":
    with ProcessPoolExecutor() as pool:
        for line in pool.map(_rewrite, sys.argv[1:]):
            print(line)
