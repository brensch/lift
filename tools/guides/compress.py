"""Re-encode guides already in the app with `encode.save_guide`, in place.

    compress.py app/assets/guides/*/guide.webp

A guide already written this way comes out the same, so running it
again changes nothing.
"""

import sys

from encode import save_guide
from PIL import Image, ImageSequence

for path in sys.argv[1:]:
    src = Image.open(path)
    frames, durations = [], []
    for f in ImageSequence.Iterator(src):
        durations.append(f.info.get("duration", 100))
        frames.append(f.convert("RGBA"))
    save_guide(frames, durations, path)
    print(path, len(frames), "frames")
