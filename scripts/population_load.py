#!/usr/bin/env python3
"""What the server costs per open app: many idle Sync streams held at once.

Seeds a throwaway data directory with `seed-population` (snapshots only, kept
under .tmp/population/ for the next run), starts a release server on it, opens
`--users` apps with `schlift-population` (heartbeats, reopens, restores and
website reads at its defaults), and prints the server's memory per held
stream, its CPU per open and the latencies. See docs/testing/load.md.

    scripts/population_load.py [--users 50000] [--server-bin PATH]
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import threading
import time
from pathlib import Path

import loadserver
from loadserver import RELEASE, ROOT

OUT = ROOT / ".tmp" / "population"
TICK = os.sysconf("SC_CLK_TCK")


def start_server(binary: Path, data: Path, log: Path) -> tuple[subprocess.Popen, int]:
    port = loadserver.free_port()
    server = subprocess.Popen(
        [str(binary)],
        env=loadserver.env(data, port),
        stdout=log.open("w"),
        stderr=subprocess.STDOUT,
    )
    loadserver.wait_ready(server, port, log)
    return server, port


def seed(binary: Path, users: int) -> tuple[Path, list[str]]:
    """The seeded data directory, and the population's flags for it."""
    # Kept per rules too: snapshots folded by other rules are no longer
    # the server's, and opens would no longer be the cheap ones measured.
    fold = subprocess.run(
        [str(RELEASE / "seed-population"), "--print-fold"],
        check=True,
        capture_output=True,
        text=True,
    ).stdout.strip()
    data = OUT / f"seed-{users}-{fold}"
    flags = data / "flags.json"
    if flags.exists():
        return data, json.loads(flags.read_text())
    shutil.rmtree(data, ignore_errors=True)
    data.mkdir(parents=True)
    # The server makes the schema; seed-population fills it.
    server, _ = start_server(binary, data, data / "migrate.log")
    loadserver.stop(server)
    printed = subprocess.run(
        [
            str(RELEASE / "seed-population"),
            "--data",
            str(data),
            "--users",
            str(users),
            "--snapshots-only",
        ],
        check=True,
        capture_output=True,
        text=True,
    ).stdout
    heads = re.findall(r"head (\d+) last_id", printed)
    every = re.search(r"long every (\d+)", printed)
    if not heads or not every:
        sys.exit(f"seed-population printed no heads:\n{printed}")
    # An empty last id is current at any head: every open is the cheap one
    # a reconnecting app makes, not the account sent whole.
    found = [
        *("--head", heads[0], "--last-id", ""),
        *("--long-every", every.group(1), "--long-head", heads[-1], "--long-last-id", ""),
    ]
    flags.write_text(json.dumps(found))
    return data, found


def measure(pid: int) -> tuple[float, int, int]:
    """Now, the process's RSS in KB, and the CPU ticks it has used."""
    rss = int(re.search(r"VmRSS:\s+(\d+)", Path(f"/proc/{pid}/status").read_text()).group(1))
    fields = Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()
    return time.monotonic(), rss, int(fields[11]) + int(fields[12])


def sample(pid: int, into: list[tuple[float, int, int]], done: threading.Event) -> None:
    """`measure` every second until done."""
    while not done.wait(1.0):
        try:
            into.append(measure(pid))
        except (OSError, AttributeError):
            return


def main() -> None:
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("--users", type=int, default=50_000)
    parser.add_argument("--connections", type=int, default=500)
    parser.add_argument("--ramp", type=float, default=100)
    parser.add_argument("--hold", type=float, default=120)
    parser.add_argument("--server-bin", type=Path, default=RELEASE / "schlift")
    args, extra = parser.parse_known_args()

    if args.server_bin == RELEASE / "schlift":
        subprocess.run(
            ["cargo", "build", "--release", "-p", "schlift", "--bin", "schlift"],
            cwd=ROOT,
            check=True,
        )
    subprocess.run(
        [
            "cargo",
            "build",
            "--release",
            "-p",
            "schlift-load",
            "--bin",
            "seed-population",
            "--bin",
            "schlift-population",
        ],
        cwd=ROOT,
        check=True,
    )
    data, flags = seed(args.server_bin, args.users)
    server, port = start_server(args.server_bin, data, OUT / "server.log")
    # Before any app opens.
    samples = [measure(server.pid)]
    done = threading.Event()
    sampler = threading.Thread(target=sample, args=(server.pid, samples, done))
    sampler.start()
    report = OUT / "report.json"
    try:
        subprocess.run(
            [
                str(RELEASE / "schlift-population"),
                *("--server", f"http://127.0.0.1:{port}"),
                *("--count", str(args.users), "--connections", str(args.connections)),
                *("--ramp", str(args.ramp), "--hold", str(args.hold)),
                *("--out", str(report)),
                *flags,
                *extra,
            ],
            cwd=ROOT,
            check=True,
            stdout=subprocess.DEVNULL,
        )
    finally:
        done.set()
        sampler.join()
        loadserver.stop(server)

    if len(samples) < 3:
        sys.exit("too few samples of the server")
    ops = json.loads(report.read_text())["ops"]
    idle_kb = samples[0][1]
    # Held: the last third of the hold, every stream open.
    held = [s for s in samples if s[0] >= samples[-1][0] - args.hold / 3]
    held_kb = sum(s[1] for s in held) / len(held)
    cpu_s = (samples[-1][2] - samples[0][2]) / TICK
    opens = ops.get("open", {}).get("count", 0)
    failed = sum(ops.get("open", {}).get("errors", {}).values())
    if failed:
        sys.exit(f"{failed} of {args.users} opens failed, so the memory per stream would be wrong")
    print(f"{args.users} streams over {args.connections} connections,", end="")
    print(f" {args.ramp:.0f}s ramp, {args.hold:.0f}s held")
    print(f"server memory: {idle_kb / 1024:.0f} MB idle, {held_kb / 1024:.0f} MB held", end="")
    print(f" = {(held_kb - idle_kb) / args.users:.1f} KB a stream")
    per_open = 1000 * cpu_s / max(opens, 1)
    print(f"server CPU: {cpu_s:.1f} s, {per_open:.3f} ms an open (heartbeats and all)")
    print(f"\n{'operation':<16}{'count':>9}{'errors':>8}{'p50 ms':>9}{'p95 ms':>9}{'p99 ms':>9}")
    for name, op in ops.items():
        errors = sum(op["errors"].values())
        times = "".join(f"{op[p]:>9.2f}" for p in ("p50_ms", "p95_ms", "p99_ms"))
        print(f"{name:<16}{op['count']:>9}{errors:>8}{times}")


if __name__ == "__main__":
    main()
