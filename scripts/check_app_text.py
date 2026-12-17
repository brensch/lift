#!/usr/bin/env python3
"""Text the app shows lives in app/copy.yaml, where the owner writes it.
Fails on a string of two words or more in app/lib that isn't a log line.

    python3 scripts/check_app_text.py

Single words ("Chest", "Oct") may stay in the code.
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
# parser's complaint about the server's JSON, a font's name.
UNSEEN = re.compile(
    r"(AppLogger\.instance\s*\.\w+|debugPrint|developer\.log|\b_warn|FormatException)\s*\("
    r"|\w*[fF]ont:\s*$"
)


def findings(path: Path) -> list[str]:
    source = path.read_text(encoding="utf-8")
    code = COMMENT.sub(lambda m: " " * len(m.group()), source)
    found = []
    for match in STRING.finditer(code):
        text = INTERPOLATION.sub("\0", match.group(1) or match.group(2) or "")
        # A quote inside `${map['key']}` ends the match early: code, not text.
        if text.startswith("]") or ")}" in text or not WORDS.search(text):
            continue
        statement = code[: match.start()].rsplit(";", 1)[-1]
        if UNSEEN.search(statement):
            continue
        line = code.count("\n", 0, match.start()) + 1
        found.append(f"{path.relative_to(ROOT)}:{line}: {match.group()}")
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
