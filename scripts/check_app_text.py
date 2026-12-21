#!/usr/bin/env python3
"""Text the app shows lives in app/copy.yaml, where the owner writes it.

    python3 scripts/check_app_text.py

The rule is whether the words could have a voice. A button, a title, a
label, a hint, a message: yes, even one word ("OK" might become "Nice").
A fact has none: a month, a body part, a unit, a brand.

A check can't judge that, so this fails on what nearly always has a voice
(a string given to a widget that shows it, and any string of two words or
more that isn't a log line) and the rest is for whoever writes it. It also
fails on an error shown in anything but the owner's words: every one goes
through `sayError` (app/lib/logic/say_error.dart).
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LIB = ROOT / "app" / "lib"

# Developer pages: what they say is for reading the code by.
DEVELOPER_PAGES = {"screens/debug_notifications_screen.dart"}

STRING = re.compile(r"'((?:[^'\\\n]|\\.)*)'|\"((?:[^\"\\\n]|\\.)*)\"")
COMMENT = re.compile(r"^\s*//.*$", re.MULTILINE)
INTERPOLATION = re.compile(r"\$\{[^}]*\}?|\$\w+")
WORDS = re.compile(r"[A-Za-z][a-z']+[,.!?:]? [A-Za-z][a-z']+")
# What a string is handed to when nobody using the app reads it: the log, a
# parser's complaint about the server's JSON, a font's name, a FlutterError
# (a widget used wrongly, told to the developer in a debug build).
UNSEEN = re.compile(
    r"(AppLogger\.instance\s*\.\w+|debugPrint|developer\.log|\b_warn|FormatException|CoreException"
    r"|FlutterError(\.fromParts)?)\s*\("
    r"|\w*[fF]ont:\s*$"
)

# A string handed straight to something that shows it.
SHOWN = re.compile(
    r"(\b(Text|PageTitle|_Section)\(\s*"
    r"|\b(label|title|tooltip|hintText|labelText|helperText|semanticLabel|msg):\s*)$"
)
LETTERS = re.compile(r"[A-Za-z]{2}")
# Shown, but names: no voice to give them.
FACTS = {"Schlift", "CSV", "All"}

RAW_ERROR = re.compile(
    r"'\{error\}',(?!\s*sayError\()"
    r"|showError\(\s*('\$|\w+\.toString|\w+\.message)"
    r"|\bText\(\s*('\$\{?(e|error|err)\b|(e|error|err)\.(message|toString))"
)


def findings(path: Path) -> list[str]:
    source = path.read_text(encoding="utf-8")
    code = COMMENT.sub(lambda m: " " * len(m.group()), source)
    found = []
    for match in STRING.finditer(code):
        text = INTERPOLATION.sub("\0", match.group(1) or match.group(2) or "")
        # A quote inside `${map['key']}` ends the match early: code, not text.
        if text.startswith("]") or ")}" in text:
            continue
        statement = code[: match.start()].rsplit(";", 1)[-1]
        shown = SHOWN.search(statement) and LETTERS.search(text) and text not in FACTS
        if not shown and not WORDS.search(text):
            continue
        if UNSEEN.search(statement):
            continue
        line = code.count("\n", 0, match.start()) + 1
        found.append(f"{path.relative_to(ROOT)}:{line}: {match.group()}")
    for match in RAW_ERROR.finditer(code):
        line = code.count("\n", 0, match.start()) + 1
        found.append(f"{path.relative_to(ROOT)}:{line}: an error shown without sayError")
    return found


def main() -> int:
    found = []
    for path in sorted(LIB.rglob("*.dart")):
        relative = path.relative_to(LIB).as_posix()
        if relative.startswith("gen/") or relative in DEVELOPER_PAGES:
            continue
        found += findings(path)
    if found:
        print("Text in the code. Put it in app/copy.yaml, run `make copy`, read it through `copy`:")
        print("\n".join(found))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
