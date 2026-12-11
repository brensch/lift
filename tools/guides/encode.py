"""Write a guide's frames as the app's animated WebP: small enough that
76 of them ship in the app.

The drawings are flat line art, so one palette of a few dozen colours,
shared by every frame of the loop, holds them exactly as drawn (soft
edges included), and lossless WebP of a few colours is a third the size
of lossy at quality 70. Sharing the palette keeps a still part of the
drawing the same pixels in every frame, which the animation stores once.
"""

from PIL import Image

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
    shown[0].save(
        out,
        "WEBP",
        save_all=True,
        append_images=shown[1:],
        duration=durations,
        loop=0,
        lossless=True,
        quality=100,
        method=6,
    )
