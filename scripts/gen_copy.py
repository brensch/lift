#!/usr/bin/env python3
"""Generate the apps' words from app/copy.yaml: app/lib/gen/copy.dart for the
phone, and the `watch` section as WearCopy.kt and WatchCopy.swift.

    python3 scripts/gen_copy.py          # write the files
    python3 scripts/gen_copy.py --check  # exit 1 if one is out of date (CI)

Mapping: a YAML map becomes a Dart class with a const constructor and final
fields; a string a `String`; a list of maps a `List<...Item>` of a generated
class holding every key seen across the items; a list of strings a
`List<String>`. The whole tree is one `const copy = Copy(...)` so it costs
nothing at runtime and the compiler catches a key the code uses but the YAML
lost. The watches' is flat: a constant per key.
"""

from __future__ import annotations

import sys
from pathlib import Path

import yaml


class _UniqueKeys(yaml.SafeLoader):
    """YAML that refuses a key given twice in one mapping: plain YAML keeps
    the last, so a new string named like an old one would quietly replace
    it."""

    def construct_mapping(self, node, deep=False):
        seen = set()
        for key_node, _ in node.value:
            key = self.construct_object(key_node, deep=deep)
            if key in seen:
                raise SystemExit(f"{SOURCE}:{key_node.start_mark.line + 1}: {key!r} is given twice")
            seen.add(key)
        return super().construct_mapping(node, deep=deep)


ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "app" / "copy.yaml"
TARGET = ROOT / "app" / "lib" / "gen" / "copy.dart"
WEAR_TARGET = ROOT / "app/android/wear/src/main/kotlin/com/brensch/schlift/wear/WearCopy.kt"
WATCH_TARGET = ROOT / "app/ios/SchliftWatch/WatchCopy.swift"


def pascal(parts: list[str]) -> str:
    return "".join(p[:1].upper() + p[1:] for part in parts for p in part.split("_"))


def camel(name: str) -> str:
    head, *rest = name.split("_")
    return head + "".join(p[:1].upper() + p[1:] for p in rest)


def dart_str(value) -> str:
    s = str(value)
    s = s.replace("\\", "\\\\").replace("'", "\\'").replace("$", "\\$").replace("\n", "\\n")
    return f"'{s}'"


def native_str(value, interpolation: str = "") -> str:
    """A Kotlin or Swift string literal. [interpolation] is the character that
    starts one of the language's own, beyond the backslash."""
    s = str(value).replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
    if interpolation:
        s = s.replace(interpolation, "\\" + interpolation)
    return f'"{s}"'


class Gen:
    def __init__(self) -> None:
        self.classes: list[str] = []

    def emit_class(self, name: str, fields: list[tuple[str, str]]) -> None:
        lines = [f"class {name} {{"]
        for fname, ftype in fields:
            lines.append(f"  final {ftype} {fname};")
        lines.append(f"  const {name}({{")
        for fname, _ in fields:
            lines.append(f"    required this.{fname},")
        lines.append("  });")
        lines.append("}")
        self.classes.append("\n".join(lines))

    def value(self, node, path: list[str]) -> tuple[str, str]:
        """Returns (dart type, dart const expression)."""
        if isinstance(node, dict):
            name = pascal(["copy", *path]) if path else "Copy"
            fields, args = [], []
            for key, child in node.items():
                ctype, cexpr = self.value(child, [*path, key])
                fields.append((camel(key), ctype))
                args.append(f"{camel(key)}: {cexpr}")
            self.emit_class(name, fields)
            return name, f"{name}({', '.join(args)})"
        if isinstance(node, list):
            if all(isinstance(i, dict) for i in node) and node:
                name = pascal(["copy", *path, "item"])
                keys: list[str] = []
                for item in node:
                    for k in item:
                        if k not in keys:
                            keys.append(k)
                self.emit_class(name, [(camel(k), "String") for k in keys])
                items = ", ".join(
                    f"{name}({', '.join(f'{camel(k)}: {dart_str(item.get(k, ""))}' for k in keys)})"
                    for item in node
                )
                return f"List<{name}>", f"[{items}]"
            return "List<String>", "[" + ", ".join(dart_str(i) for i in node) + "]"
        return "String", dart_str(node)


HEADER = (
    "// GENERATED FROM app/copy.yaml BY scripts/gen_copy.py — DO NOT EDIT.\n"
    "// Edit the YAML, then run `make copy`.\n"
)


def render_dart(data: dict) -> str:
    gen = Gen()
    _, expr = gen.value(data, [])
    body = "\n\n".join(reversed(gen.classes))  # leaves first, root last
    return f"{HEADER}// ignore_for_file: type=lint\n\n{body}\n\nconst copy = {expr};\n"


def render_wear(words: dict) -> str:
    lines = [
        f"    const val {key.upper()} = {native_str(text, '$')}\n" for key, text in words.items()
    ]
    return (
        f"{HEADER}package com.brensch.schlift.wear\n\n"
        f"internal object WearCopy {{\n{''.join(lines)}}}\n"
    )


def render_watch(words: dict) -> str:
    lines = [f"    static let {camel(key)} = {native_str(text)}\n" for key, text in words.items()]
    return f"{HEADER}enum WatchCopy {{\n{''.join(lines)}}}\n"


def render() -> dict[Path, str]:
    """Every generated file and what it should hold."""
    data = yaml.load(SOURCE.read_text(encoding="utf-8"), Loader=_UniqueKeys) or {}
    watch = data.pop("watch")
    return {
        TARGET: render_dart(data),
        WEAR_TARGET: render_wear(watch),
        WATCH_TARGET: render_watch(watch),
    }


def main() -> int:
    files = render()
    if "--check" in sys.argv:
        stale = [
            path.relative_to(ROOT)
            for path, out in files.items()
            if not path.exists() or path.read_text(encoding="utf-8") != out
        ]
        for path in stale:
            print(f"{path} is out of date with app/copy.yaml; run `make copy`")
        if stale:
            return 1
        print("app copy is up to date")
        return 0
    for path, out in files.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(out, encoding="utf-8")
        print(f"wrote {path.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
