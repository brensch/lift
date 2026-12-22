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

import hashlib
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
QUIET = 1 << 12  # Discord's SUPPRESS_NOTIFICATIONS: in the channel, but no ping
MOST = 10  # alerts said one by one in a run; the rest are counted
UNSET = "4294967295"  # the auid of what no one logged in started

# What service users start in the ordinary way: their own program.
EXPECTED = re.compile(
    r"^(/opt/schlift(-dev)?/releases/[\w.-]+/schlift"
    r"|/opt/schlift-puller/work/preflight\.\w+/schlift"
    r"|/usr/bin/caddy)$"
)
# Users whose unit lets the kernel start nothing but their own program
# (NoExecPaths): what they are seen to start otherwise, a person started.
CONFINED = ("opc", "schlift-dev")
REFUSED = "-13"  # EACCES: what NoExecPaths answers
# Asking about a file isn't reading it: `ls -l` asks for its attributes, which
# the kernel counts as a read (getxattr to flistxattr, on this machine's
# arm64), and lsattr (Ansible's, for each file) opens it and prints its flags.
ASKING = {("c00000b7", str(call)) for call in range(8, 14)}
LSATTR = "/usr/bin/lsattr"
# The package manager changes units and users; unattended upgrades run it.
PACKAGING = re.compile(
    r"^/usr/(bin/(dpkg|apt|apt-get|deb-systemd-helper|unattended-upgrade)|lib/(apt|dpkg)/|sbin/(user|group)(add|mod))"
)
PACKAGED = ("/etc/sudoers", "/etc/passwd", "/etc/shadow", "/etc/ssh/sshd_config")
# A shell or Python that is given what to do as input: its name says nothing.
SCRIPT = re.compile(r"^(sudo )?(/\S*/)?((ba|da|z)?sh( -s\b.*)?|python3?)( -)?$")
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
    found = [parse(lines) for lines in events.values()]
    # A rule put in or taken out is recorded under the rule's own key, as if
    # it were what the rule looks for. foothold_alerts says those, once.
    return [event for event in found if key == "foothold" or not event["rules"]]


def text(value):
    """An audit field: quoted, or hex when it holds a space or a quote."""
    if value.startswith('"'):
        return value.strip('"')
    try:
        return bytes.fromhex(value).decode(errors="replace")
    except ValueError:
        return value


def parse(lines):
    event = {"args": [], "paths": [], "rules": False}
    for line in lines:
        kind = re.search(r"type=(\w+)", line)[1]
        # After \x1d auditd adds the names of the ids before it.
        fields = dict(re.findall(r"([\w\[\]]+)=(\"[^\"]*\"|\S+)", line.split("\x1d")[0]))
        if kind == "CONFIG_CHANGE":
            event["rules"] = True
        elif kind == "SYSCALL":
            event.update(
                {
                    k: fields.get(k, "")
                    for k in (
                        *("pid", "ppid", "uid", "auid", "ses", "tty"),
                        *("success", "exit", "arch", "syscall"),
                    )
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


def by_a_person(event, name):
    """Whether someone who logged in started this as a backend's user (`sudo
    -u opc …`), not the backend: their login and commands are said anyway.

    Not by the auid alone, which a backend that was got into could set for
    itself. It can't start a program, though: the kernel refuses it, and one
    refused is said whoever it says it is."""
    return (
        name in CONFINED
        and event.get("auid", UNSET) not in (UNSET, "")
        and event.get("exit") != REFUSED
    )


def service_alerts(names):
    """One alert for each user and what came of it, however many programs."""
    said = defaultdict(dict)
    for event in new_records("service-exec"):
        name, started = names.get(event.get("uid"), "?"), event.get("success") == "yes"
        if (started and EXPECTED.match(event["exe"])) or by_a_person(event, name):
            continue
        command = shown(event["args"]) or ", ".join(event["paths"][:1]) or event["exe"]
        said[name, started][command] = True
    alerts = []
    for (name, started), ran in sorted(said.items()):
        what = "STARTED" if started else "was stopped from starting"
        listed = ", ".join(f"`{command}`" for command in list(ran)[:5])
        more = f" and {len(ran) - 5} more" if len(ran) > 5 else ""
        alerts.append(
            f"🔴 **{name}** {what} a program: {listed}{more}. "
            "It never should: someone may be in it."
        )
    return alerts


def secret_alerts(names):
    read = defaultdict(set)
    for event in new_records("secret"):
        asked = (event.get("arch"), event.get("syscall")) in ASKING or event["exe"] == LSATTR
        if event.get("success") == "yes" and not asked:
            read[names.get(event["auid"], event["auid"])] |= set(event["paths"])
    return [
        f"🟠 Secrets read by {who}: " + ", ".join(f"`{p}`" for p in sorted(paths))
        for who, paths in read.items()
    ]


def as_it_was(path, known):
    """Whether a file is just as it was when last looked at: a package being
    installed sets its files' owners again, and changes nothing."""
    file = Path(path)
    if not file.is_file():
        known.pop(path, None)
        return False
    at, what = file.stat(), hashlib.sha256(file.read_bytes()).hexdigest()
    now = f"{at.st_mode} {at.st_uid} {at.st_gid} {what}"
    before, known[path] = known.get(path), now
    return now == before


def foothold_alerts(names):
    changed = defaultdict(set)
    for event in new_records("foothold"):
        if event.get("success") != "yes" or PACKAGING.match(event["exe"]):
            continue
        who = names.get(event.get("auid"), "no one logged in")
        if event["rules"]:
            changed[who].add("what the recorder records (auditctl)")
            continue
        # Of a move's names, where it went; not an editor's copy beside it.
        paths = {p for p in event["paths"] if not SCRATCH.search(p)}
        if event["paths"] and not paths:
            continue
        changed[who] |= paths or {"a kernel module"}
    known_file = STATE / "files.json"
    known = json.loads(known_file.read_text()) if known_file.exists() else {}
    touched = {p for paths in changed.values() for p in paths if p.startswith("/")}
    same = {p for p in touched if as_it_was(p, known)}
    # The ones packages touch, as they are now, for the next time.
    for path in PACKAGED:
        as_it_was(path, known)
    known_file.write_text(json.dumps(known))
    return [
        f"🟠 Changed by {who}: " + ", ".join(f"`{p}`" for p in sorted(paths)[:15])
        for who, paths in ((who, paths - same) for who, paths in changed.items())
        if paths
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
        command, script = shown(event["args"]), f"{session} script"
        if event["tty"] == "(none)":
            if event["pid"] in started:
                continue  # `bash -c` becoming what it was asked to run
            # What sshd started. (As root it starts its own things, before it
            # becomes the user.)
            mine = event["uid"] == event["auid"]
            if mine and event["ppid"] == seen.setdefault(session, event["ppid"]):
                if SCRIPT.match(command):
                    seen[script] = "yes"
            elif script in seen and not SCRIPT.match(command):
                command = f"  ↳ {command}"
            else:
                continue
            started.add(event["pid"])
        if ANSIBLE.search(command):
            ansible[who] += 1
        else:
            lines[who].append(command)
    seen_file.write_text(json.dumps(dict(list(seen.items())[-500:])))
    for who, count in ansible.items():
        lines[who].append(f"(make servers: {count} steps)")
    return lines


def say(webhook, message, flags=0):
    if len(message) > LIMIT:
        message = message[:LIMIT] + "…"
    body = json.dumps(
        {"content": message, "allowed_mentions": {"parse": []}, "flags": flags}
    ).encode()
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
    alerts = red + service_alerts(names) + secret_alerts(names) + foothold_alerts(names)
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
    if len(alerts) > MOST:
        left = len(alerts) - MOST
        alerts[MOST:] = [f"🔴 …and {left} more alerts this minute: /var/log/audit has them"]
    unsaid += [[alerts_to, alert] for alert in alerts]
    # Said at once, so that no one on the machine can take it back, but
    # without a ping: only alerts do that.
    if routine:
        unsaid.append([log_to, "\n".join(routine), QUIET])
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
