#!/usr/bin/env python3
"""Say in Discord what happens on production that shouldn't go unseen.

Run every minute by schlift-guard.timer, as root. It reads what the kernel
recorded since the last time (auditd, guard.rules) and says:

  red     a backend or Caddy started a program; a login with a key or from an
          account not known; a file that could give someone a way to stay was
          changed by something other than the package manager
  grey    each login's commands, as they were typed or sent

What was said is off the machine within the minute, out of reach of whoever
is on it. The whole record stays in /var/log/audit.
"""

import json
import re
import subprocess
import time
import urllib.request
from collections import defaultdict
from pathlib import Path

ROOT = Path("/opt/schlift-guard")
STATE = Path("/var/lib/schlift-guard")
ALIVE = Path("/opt/schlift-backup/outbox/GUARD")
LIMIT = 1900  # Discord's is 2000 characters a message

# What service users start in the ordinary way: their own program.
EXPECTED = re.compile(
    r"^(/opt/schlift(-dev)?/releases/[\w.-]+/schlift"
    r"|/opt/schlift-puller/work/preflight\.\w+/schlift"
    r"|/usr/bin/caddy)$"
)
# The package manager changes units and users; unattended upgrades run it.
PACKAGING = re.compile(
    r"^/usr/(bin/(dpkg|apt|apt-get|deb-systemd-helper|unattended-upgrade)|lib/(apt|dpkg)/|sbin/(user|group)(add|mod))"
)
# Names an edit or a copy leaves there for a moment.
SCRATCH = re.compile(r"^\(null\)$|/\.ansible/|\.ansible_tmp|/sed\w{6}$|\.sw[px]$|~$")
# Ansible's own steps (`make servers`): one line for all of them.
ANSIBLE = re.compile(
    r"BECOME-SUCCESS|\.ansible|^(/bin/sh -c ')?echo ~\w+'?$|^/usr/lib/openssh/sftp-server$"
)
SECRET = re.compile(
    r"(?i)((?:token|secret|password|passwd|webhook|api[_-]?key|authorization)[\w-]*"
    r"(?:\s*[=:]\s*|\s+)(?:(?:bearer|basic)\s+)?)(\S+)"
    r"|(https://discord\.com/api/webhooks/)\S+"
    r"|(AGE-SECRET-KEY-)\S+"
)


def run(*command, also_fine=()):
    """What a command prints. One that fails ends this run, unsaid things
    kept: no GUARD is written, and the backup machine says so."""
    done = subprocess.run(command, capture_output=True, text=True, check=False)
    if done.returncode not in (0, *also_fine):
        raise RuntimeError(f"{command}: {done.returncode}: {done.stderr.strip()}")
    return done


def new_records(key):
    """The audit events with this key since the last run, oldest first."""
    checkpoint = STATE / f"{key}.checkpoint"
    search = ("ausearch", "--input-logs", "--raw", "-k", key, "--checkpoint", str(checkpoint))
    # 1: nothing new. 10 to 12: the place it had got to is gone from the log.
    found = run(*search, also_fine=(1, 10, 11, 12))
    if found.returncode >= 10:
        checkpoint.unlink(missing_ok=True)
        found = run(*search, "--start", "recent", also_fine=(1,))
    out = found.stdout
    events = defaultdict(list)
    for line in out.splitlines():
        stamp = re.search(r"msg=audit\(([\d.]+:\d+)\)", line)
        if stamp:
            events[stamp[1]].append(line)
    return [parse(lines) for lines in events.values()]


def text(value):
    """An audit field: quoted, or hex when it holds a space or a quote."""
    if value.startswith('"'):
        return value.strip('"')
    try:
        return bytes.fromhex(value).decode(errors="replace")
    except ValueError:
        return value


def parse(lines):
    event = {"args": [], "paths": []}
    for line in lines:
        kind = re.search(r"type=(\w+)", line)[1]
        # After \x1d auditd adds the names of the ids before it.
        fields = dict(re.findall(r"([\w\[\]]+)=(\"[^\"]*\"|\S+)", line.split("\x1d")[0]))
        if kind == "SYSCALL":
            event.update(
                {
                    k: fields.get(k, "")
                    for k in ("pid", "ppid", "uid", "auid", "ses", "tty", "success")
                }
            )
            event["exe"] = text(fields.get("exe", ""))
        elif kind == "EXECVE":
            args = defaultdict(str)
            for name, value in fields.items():
                part = re.fullmatch(r"a(\d+)(\[\d+\])?", name)
                if part and part[2]:
                    args[int(part[1])] += value
                elif part:
                    args[int(part[1])] = value
            event["args"] = [text(args[i]) for i in sorted(args)]
        elif kind == "PATH" and fields.get("nametype") != "PARENT":
            event["paths"].append(text(fields.get("name", "")))
    return event


def users():
    names = {}
    for line in Path("/etc/passwd").read_text().splitlines():
        name, _, uid, *_ = line.split(":")
        names[uid] = name
    return names


def shown(args):
    """A command as one line, its secrets hidden, short enough to read."""
    # What ssh was asked to run comes as `bash -c <it>`.
    command = args[2] if len(args) == 3 and args[1] == "-c" else " ".join(args)
    command = SECRET.sub(lambda m: (m[1] or m[3] or m[4]) + "…", " ".join(command.split()))
    command = command.replace("`", "'")
    return command if len(command) <= 300 else command[:300] + "…"


def service_alerts(names):
    said = set()
    for event in new_records("service-exec"):
        if EXPECTED.match(event["exe"]) and event.get("success") == "yes":
            continue
        command = shown(event["args"]) or ", ".join(event["paths"][:1]) or event["exe"]
        blocked = "was stopped from starting" if event.get("success") == "no" else "STARTED"
        said.add(
            f"🔴 **{names.get(event.get('uid'), '?')}** {blocked} a program: `{command}`. "
            "It never should: someone may be in it."
        )
    return sorted(said)


def foothold_alerts(names):
    changed = defaultdict(set)
    for event in new_records("foothold"):
        if event.get("success") != "yes" or PACKAGING.match(event["exe"]):
            continue
        who = names.get(event.get("auid"), "no one logged in")
        # Of a move's names, where it went; not an editor's copy beside it.
        paths = {p for p in event["paths"] if not SCRATCH.search(p)}
        if event["paths"] and not paths:
            continue
        changed[who] |= paths or {"a kernel module"}
    return [
        f"🟠 Changed by {who}: " + ", ".join(f"`{p}`" for p in sorted(paths)[:15])
        for who, paths in changed.items()
    ]


def logins():
    """(red alerts, ordinary lines) for each SSH login."""
    cursor = STATE / "ssh.cursor"
    first = [] if cursor.exists() else ["--lines=5"]
    out = run(
        *("journalctl", "-u", "ssh", "-o", "cat", "--no-pager"),
        *(f"--cursor-file={cursor}", *first),
    ).stdout
    known = {
        line.split()[0]: " ".join(line.split()[1:])
        for line in (ROOT / "known_keys").read_text().splitlines()
        if line.strip()
    }
    red, ordinary = [], defaultdict(int)
    for how, user, ip, key in re.findall(
        r"^Accepted (\S+) for (\S+) from (\S+) port \d+ ssh2(?:: \S+ (\S+))?", out, re.M
    ):
        if user == "schlift-backup" and key in known:
            continue  # every few minutes
        if key in known and known[key].split()[0] == user:
            ordinary[f"{user} ({known[key].split(maxsplit=1)[1]}) from {ip}"] += 1
        else:
            red.append(
                f"🔴 **Login to production by {user} from {ip} with {how} {key}, "
                "which is not known.**"
            )
    return red, ordinary


def commands(names):
    """What each person who logged in ran: all of it typed at a terminal,
    else what ssh was asked to run (not all that started in turn)."""
    seen_file = STATE / "sessions.json"
    seen = json.loads(seen_file.read_text()) if seen_file.exists() else {}
    lines, ansible, started = defaultdict(list), defaultdict(int), set()
    for event in new_records("session"):
        if not event["args"] or event.get("success") != "yes":
            continue
        session, who = event["ses"], names.get(event["auid"], event["auid"])
        if who == "schlift-backup":
            continue  # serve-backup.sh, whatever it asked for
        # A login also starts the user's own systemd, in a session of its own.
        if event["exe"].startswith("/usr/lib/systemd/"):
            seen.setdefault(session, "systemd")
        if seen.get(session) == "systemd" or event["exe"] == "/usr/sbin/unix_chkpwd":
            continue
        if event["tty"] == "(none)":
            # Only what sshd started (as root it starts its own things, before
            # it becomes the user), and not again when `bash -c` becomes it.
            if event["uid"] != event["auid"]:
                continue
            if event["ppid"] != seen.setdefault(session, event["ppid"]):
                continue
            if event["pid"] in started:
                continue
            started.add(event["pid"])
        command = shown(event["args"])
        if ANSIBLE.search(command):
            ansible[who] += 1
        else:
            lines[who].append(command)
    seen_file.write_text(json.dumps(dict(list(seen.items())[-500:])))
    for who, count in ansible.items():
        lines[who].append(f"(make servers: {count} steps)")
    return lines


def say(webhook, message):
    if len(message) > LIMIT:
        message = message[:LIMIT] + "…"
    body = json.dumps({"content": message, "allowed_mentions": {"parse": []}}).encode()
    request = urllib.request.Request(
        webhook, body, {"Content-Type": "application/json", "User-Agent": "schlift-guard"}
    )
    urllib.request.urlopen(request, timeout=20).close()


def main():
    STATE.mkdir(mode=0o700, exist_ok=True)
    alerts_to = Path("/opt/schlift-backup/discord-webhook").read_text().strip()
    log = ROOT / "discord-log-webhook"
    log_to = log.read_text().strip() if log.exists() else alerts_to
    names = users()
    red, ordinary = logins()
    alerts = red + service_alerts(names) + foothold_alerts(names)
    if run("systemctl", "is-active", "auditd", also_fine=(3, 4)).stdout.strip() != "active":
        alerts.append(
            "🔴 Production's recorder (auditd) isn't running: what happens there isn't seen."
        )
    routine = [f"🔑 {who}" + (f", {n} times" if n > 1 else "") for who, n in ordinary.items()]
    for who, ran in commands(names).items():
        shown_lines = "\n".join(ran[:25]) + (
            f"\n… and {len(ran) - 25} more" if len(ran) > 25 else ""
        )
        routine.append(f"**{who}** ran\n```\n{shown_lines[:1500]}\n```")
    # Kept until said: Discord being away loses nothing.
    unsaid_file = STATE / "unsaid.json"
    unsaid = json.loads(unsaid_file.read_text()) if unsaid_file.exists() else []
    unsaid += [[alerts_to, alert] for alert in alerts[:10]]
    if routine:
        unsaid.append([log_to, "\n".join(routine)])
    unsaid_file.write_text(json.dumps(unsaid[-200:]))
    while unsaid:
        say(*unsaid[0])
        print(unsaid[0][1], flush=True)
        unsaid.pop(0)
        unsaid_file.write_text(json.dumps(unsaid))
    # The backup machine looks at this: silence is said too.
    ALIVE.write_text(f"{int(time.time())}\n")


if __name__ == "__main__":
    main()
