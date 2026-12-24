#!/usr/bin/env python3
"""Coverage-guided fuzzing of what the core reads from outside (fuzz/).

  scripts/fuzz.py                       every target, a minute each
  scripts/fuzz.py --seconds 600 event   one target, for longer
  scripts/fuzz.py --sarif out.sarif     what is found goes in the file, for
                                        GitHub's private alerts, not the log

The targets run at once. Exits 1 if any of them crashed, unless --sarif. The
inputs that crash are in fuzz/artifacts/<target>/.
"""

import argparse
import base64
import hashlib
import json
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FUZZ = ROOT / "fuzz"
TARGETS = ["event", "import", "program", "formula"]
TRIPLE = "x86_64-unknown-linux-gnu"
STORED_EVENTS = ROOT / "core/tests/testdata/stored_events.pb"
# An input longer than this isn't put in an alert.
MOST_INPUT = 6000


def varint(data: bytes, at: int) -> tuple[int, int]:
    value = shift = 0
    while True:
        byte = data[at]
        at += 1
        value |= (byte & 0x7F) << shift
        shift += 7
        if byte < 0x80:
            return value, at


def seed_events(into: Path) -> None:
    """One of every event ever stored, each a file: a batch is field 1, repeated."""
    data, at = STORED_EVENTS.read_bytes(), 0
    while at < len(data):
        _, at = varint(data, at)
        length, at = varint(data, at)
        event = data[at : at + length]
        at += length
        (into / hashlib.sha256(event).hexdigest()[:20]).write_bytes(event)


def build() -> Path:
    # The sanitizer is an unstable flag; this lets the stable compiler take it.
    env = os.environ | {"RUSTC_BOOTSTRAP": "1"}
    env["PATH"] = f"{ROOT / '.tools/bin'}:{env['PATH']}"
    subprocess.run(["cargo", "fuzz", "build", "--target", TRIPLE], cwd=ROOT, env=env, check=True)
    return FUZZ / "target" / TRIPLE / "release"


def start(binary: Path, target: str, seconds: int) -> subprocess.Popen:
    corpus, artifacts = FUZZ / "corpus" / target, FUZZ / "artifacts" / target
    corpus.mkdir(parents=True, exist_ok=True)
    artifacts.mkdir(parents=True, exist_ok=True)
    command = [
        str(binary),
        f"-max_total_time={seconds}",
        "-timeout=20",
        "-rss_limit_mb=2048",
        f"-artifact_prefix={artifacts}/",
    ]
    dictionary = FUZZ / "dictionaries" / f"{target}.dict"
    if dictionary.exists():
        command.append(f"-dict={dictionary}")
    command.append(str(corpus))
    if target == "event":
        seed_events(corpus)
    else:
        command.append(str(FUZZ / "seeds" / target))
    with (artifacts / "log").open("wb") as log:
        return subprocess.Popen(command, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT)


def finding(target: str) -> dict:
    """What a crashed target found, as a SARIF result."""
    artifacts = FUZZ / "artifacts" / target
    log = (artifacts / "log").read_text(errors="replace")
    panic = re.search(r"panicked at ([^\s:]+):(\d+):\d+:\n(.*)", log)
    summary = re.search(r"SUMMARY: (.*)", log)
    file, line, what = f"fuzz/fuzz_targets/{target}.rs", 1, "it stopped"
    if panic:
        what = panic[3]
        path = (FUZZ / panic[1]).resolve()
        if path.is_file() and path.is_relative_to(ROOT):
            file, line = str(path.relative_to(ROOT)), int(panic[2])
    elif summary:
        what = summary[1]
    text = f"Fuzzing `{target}`: {what[:600]}"
    written = re.search(r"Test unit written to (\S+)", log)
    if written and Path(written[1]).exists():
        data = Path(written[1]).read_bytes()
        if len(data) <= MOST_INPUT:
            text += f"\n\nThe input, in base64: {base64.b64encode(data).decode()}"
        else:
            text += (
                f"\n\nThe input is {len(data)} bytes: find one here with scripts/fuzz.py {target}."
            )
    return {
        "ruleId": f"fuzz-{target}",
        "level": "error",
        "message": {"text": text},
        "locations": [
            {
                "physicalLocation": {
                    "artifactLocation": {"uri": file},
                    "region": {"startLine": line},
                }
            }
        ],
    }


def sarif(results: list[dict]) -> dict:
    rules = [
        {"id": f"fuzz-{t}", "shortDescription": {"text": f"An input crashes the {t} fuzz target"}}
        for t in TARGETS
    ]
    driver = {"name": "schlift-fuzz", "rules": rules}
    return {"version": "2.1.0", "runs": [{"tool": {"driver": driver}, "results": results}]}


def main() -> int:
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawTextHelpFormatter
    )
    parser.add_argument("targets", nargs="*", help=f"of {', '.join(TARGETS)}")
    parser.add_argument("--seconds", type=int, default=60)
    parser.add_argument("--sarif", type=Path)
    args = parser.parse_args()
    targets = args.targets or TARGETS
    if unknown := set(targets) - set(TARGETS):
        parser.error(f"no target called {', '.join(sorted(unknown))}")

    binaries = build()
    running = {t: start(binaries / t, t, args.seconds) for t in targets}
    crashed = [t for t, process in running.items() if process.wait() != 0]
    for target in targets:
        print(f"{target}: {'stopped early' if target in crashed else 'nothing found'}")
    if args.sarif:
        if crashed:
            args.sarif.write_text(json.dumps(sarif([finding(t) for t in crashed])))
        return 0
    for target in crashed:
        print(f"\n{finding(target)['message']['text']}")
    return 1 if crashed else 0


if __name__ == "__main__":
    sys.exit(main())
