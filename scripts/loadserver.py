"""A throwaway release server for the load scripts: where it is built, how it
is started and when it is ready, in one place. loadtest/src/server.rs starts
the harness's own the same way."""

from __future__ import annotations

import os
import socket
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
# Where cargo puts what it builds: CARGO_TARGET_DIR when set, as cargo reads it.
# A relative one is from the repo, where cargo runs.
RELEASE = (ROOT / os.environ.get("CARGO_TARGET_DIR", "target")).resolve() / "release"
ORIGIN = "http://localhost:5173"


def free_port() -> int:
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


def env(data: Path, port: int) -> dict[str, str]:
    """The server's environment: a fresh data directory, no app version
    required."""
    out = {
        **os.environ,
        "DATA_DIR": str(data),
        "PORT": str(port),
        "RUST_LOG": "warn",
        # A write outside a workout is placed once quiet: 90 s by default,
        # which each restore would sit out. A second, as CI runs it (idle
        # streams write nothing, so it changes no memory figure).
        "LEDGER_QUIET_MS": os.environ.get("LEDGER_QUIET_MS", "1000"),
        "WEBAUTHN_RP_ID": "localhost",
        "WEBAUTHN_RP_ORIGIN": ORIGIN,
    }
    out.pop("MIN_APP_VERSION", None)
    return out


def wait_ready(process: subprocess.Popen, port: int, log: Path) -> None:
    """Returns once the server answers its health check; exits if it stops
    or never does."""
    for _ in range(300):
        try:
            urllib.request.urlopen(f"http://127.0.0.1:{port}/api/health", timeout=1)
            return
        except (urllib.error.URLError, ConnectionError):
            if process.poll() is not None:
                sys.exit(f"the server stopped; see {log}")
            time.sleep(0.1)
    process.kill()
    sys.exit(f"the server never became ready; see {log}")


def stop(process: subprocess.Popen) -> None:
    process.terminate()
    try:
        process.wait(timeout=30)
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait()
