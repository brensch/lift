#!/usr/bin/env python3
"""Draw SCHLIFT for the phones' own launch screens.

  python3 scripts/launch_name.py

The word in the wordmark's face, at the size the app bar draws it (the spec's
titleLg times its wordmarkScale), in its ink, centred in a clear square. Android
12+ shows the square as its launch icon (288dp, centred on the screen, the
word well inside the 192dp circle it shows), older Android and iOS centre it on
the launch background, and the app's first frame (LaunchCurtain) centres the
word on the screen as Text, so the hand-over can't be seen.
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONT = ROOT / "app/assets/google_fonts/SpaceMono-Regular.ttf"
# app/lib/theme/schlift_spec.dart: titleLg 25 x wordmarkScale 1.5; text #111111.
SIZE = 25 * 1.5
INK = (0x11, 0x11, 0x11, 255)
# The square's side, in dp (Android's launch icon without a background).
SIDE = 288

OUT = {
    "app/android/app/src/main/res/drawable-xxxhdpi/launch_name.png": 4,
    "app/ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage.png": 1,
    "app/ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@2x.png": 2,
    "app/ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@3x.png": 3,
}


def draw(scale: int) -> Image.Image:
    side = SIDE * scale
    image = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    pen = ImageDraw.Draw(image)
    font = ImageFont.truetype(str(FONT), round(SIZE * scale))
    # The line's box as a text layout makes it: the advance across, ascent
    # and descent down, centred as Flutter centres a Text.
    ascent, descent = font.getmetrics()
    width = pen.textlength("SCHLIFT", font=font)
    top = (side - ascent - descent) / 2
    pen.text(((side - width) / 2, top), "SCHLIFT", font=font, fill=INK)
    return image


def main() -> None:
    for path, scale in OUT.items():
        target = ROOT / path
        target.parent.mkdir(parents=True, exist_ok=True)
        draw(scale).save(target, optimize=True)
        print(target.relative_to(ROOT))


if __name__ == "__main__":
    main()
