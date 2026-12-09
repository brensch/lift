"""Collect Gemini's exercise guides into a gallery folder.

  farm.py still KEY FILE       a still (the rep's first frame) for KEY
  farm.py gif KEY FILE         the animated GIF: keyed to guide.webp
  farm.py status KEY STATUS [NOTE]   ok | redo | rejected | app
  farm.py page                 rewrite data.json for the gallery page
  farm.py prompt KEY still|gif the prompt to send Gemini

FILE is a download; it is only ever opened as an image. The gallery
lives in $FARM (default .farm in the repo, ignored): KEY/still.jpg, KEY/guide.webp,
KEY/sheet.jpg (eight frames, for checking form), KEY/meta.json.
"""

import json
import os
import subprocess
import sys
import time
from pathlib import Path

from PIL import Image, ImageSequence

HERE = Path(__file__).resolve().parent
FARM = Path(os.environ.get("FARM", HERE.parent.parent / ".farm"))
# Lifts in the exercise catalogue, the goal.
CATALOGUE = 77
LIFTS = {lift["key"]: lift for lift in json.loads((HERE / "lifts.json").read_text())}


def meta(key: str) -> dict:
    p = FARM / key / "meta.json"
    m = json.loads(p.read_text()) if p.exists() else {}
    m.setdefault("key", key)
    m.setdefault("name", LIFTS.get(key, {}).get("name", key))
    m.setdefault("tries", 0)
    return m


def save_meta(m: dict) -> None:
    d = FARM / m["key"]
    d.mkdir(parents=True, exist_ok=True)
    m["updated"] = int(time.time())
    (d / "meta.json").write_text(json.dumps(m, indent=1))


def still(key: str, src: str) -> None:
    im = Image.open(src).convert("RGB")
    im.thumbnail((1280, 1280))
    d = FARM / key
    d.mkdir(parents=True, exist_ok=True)
    im.save(d / "still.jpg", quality=85)
    m = meta(key)
    m["status"] = "still"
    save_meta(m)
    print(d / "still.jpg", im.size)


def gif(key: str, src: str) -> None:
    d = FARM / key
    d.mkdir(parents=True, exist_ok=True)
    frames = [f.convert("RGB").copy() for f in ImageSequence.Iterator(Image.open(src))]
    n = len(frames)
    w, h = frames[0].size
    s = 2
    sheet = Image.new("RGB", (w * 4 // s, h * 2 // s), "white")
    for i in range(8):
        k = i * (n - 1) // 7
        sheet.paste(frames[k].resize((w // s, h // s)), ((i % 4) * w // s, (i // 4) * h // s))
    sheet.save(d / "sheet.jpg", quality=85)
    subprocess.run(
        [sys.executable, "-I", str(HERE / "key_gif.py"), src, str(d / "guide.webp")],
        check=True,
    )
    m = meta(key)
    m["tries"] += 1
    m["status"] = "check"
    m["frames"] = n
    save_meta(m)
    print(d / "sheet.jpg", n, "frames")


def status(key: str, st: str, note: str = "") -> None:
    m = meta(key)
    m["status"] = st
    if note:
        m["note"] = note
    save_meta(m)


STILL = (
    "Make a still image (not a GIF) of EXACTLY the character in the attached "
    "reference sheet: same bald faceless head, bare torso, plain black shorts, "
    "white trainers, same proportions, same flat line-art with thick uniform black "
    "outlines and NO shading (no grey, no gradients, no shadows). Wide 16:9. "
    "Pose: {start}. Equipment: {equipment}, drawn in the same flat style. "
    "Camera: {view}. The {muscles} are filled flat red-orange; all other skin "
    "stays flat white. The figure sits centred with generous white space on every "
    "side{room}. Background pure white #FFFFFF, no floor line, no shadow, no "
    "texture, no text, labels or logos."
)
GIF = (
    "Animate this exact image as a looping GIF. Keep the character, art style, "
    "colours and camera exactly as they are: no camera movement or zoom, no "
    "shading added, background stays pure flat white. Motion, one rep with correct "
    "form: {motion}. The last frame is identical to the first so it loops "
    "seamlessly. Smooth, steady tempo. No text."
)


def prompt(key: str, which: str) -> None:
    lift = dict(LIFTS[key])
    lift["room"] = f" ({lift['room']})" if lift.get("room") else ""
    print((STILL if which == "still" else GIF).format(**lift))


def page() -> None:
    out = []
    order = list(LIFTS)
    for d in sorted(p for p in FARM.iterdir() if p.is_dir() and (p / "meta.json").exists()):
        m = meta(d.name)
        m["still"] = (d / "still.jpg").exists()
        m["guide"] = (d / "guide.webp").exists()
        m["sheet"] = (d / "sheet.jpg").exists()
        m["order"] = order.index(d.name) if d.name in order else 999
        out.append(m)
    out.sort(key=lambda m: -m.get("updated", 0))
    (FARM / "data.json").write_text(json.dumps({"lifts": out, "total": CATALOGUE}, indent=1))
    print(len(out), "lifts")


if __name__ == "__main__":
    cmd, *args = sys.argv[1:]
    {"still": still, "gif": gif, "status": status, "page": page, "prompt": prompt}[cmd](*args)
