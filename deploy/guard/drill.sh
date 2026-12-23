#!/usr/bin/env bash
# Is the guard really looking? Acts out a break-in on production, harmlessly,
# and checks that each part of it was said. Run it after changing anything in
# deploy/guard, from the owner's computer. Discord gets the alerts.
#
#   deploy/guard/drill.sh ubuntu@<production>
set -euo pipefail
host=$1
here=$(mktemp -d)
began=$(ssh "$host" date +%s)
tidy() {
	# The keys as they were, whatever happened.
	ssh "$host" '[ ! -e ~/.ssh/before-drill ] || mv ~/.ssh/before-drill ~/.ssh/authorized_keys'
	rm -rf "$here"
}
trap tidy EXIT

echo "a stranger's key is let in, and used (it can only run 'true')"
ssh-keygen -q -t ed25519 -N '' -C drill -f "$here/key"
ssh "$host" 'cp -p ~/.ssh/authorized_keys ~/.ssh/before-drill; cat >> ~/.ssh/authorized_keys' \
	< <(printf 'restrict,command="true" %s\n' "$(cat "$here/key.pub")")
ssh -F /dev/null -o IdentitiesOnly=yes -o IdentityAgent=none -o BatchMode=yes \
	-o UserKnownHostsFile="$HOME/.ssh/known_hosts" -i "$here/key" "$host"
tidy

echo "a backend that was got into tries for a shell"
# The unit's own limits, with Python let through to play the part.
# shellcheck disable=SC2016 # expanded there
ssh "$host" 'python=$(readlink -f /usr/bin/python3); sudo systemd-run --quiet --wait --pipe --uid=schlift-dev \
	-p NoNewPrivileges=yes -p NoExecPaths=/ -p "ExecPaths=/usr/lib/aarch64-linux-gnu $python" \
	"$python" -c "
import os
try:
    os.execv(\"/usr/bin/bash\", [\"bash\", \"-c\", \"echo GOT A SHELL\"])
except PermissionError:
    print(\"  refused by the kernel\")"'

echo "a script is sent, and reads a secret"
ssh "$host" 'sudo bash -s' <<<'head -c 0 /opt/schlift/shared/secrets.env; cat /opt/schlift/shared/secrets.env >/dev/null; /usr/bin/id -u >/dev/null'

echo "a person runs something as a backend's user, and lists the secrets"
ssh -n "$host" 'sudo -u schlift-dev /usr/bin/printf drill-as-backend >/dev/null; sudo ls -la /opt/schlift-backup >/dev/null'

echo "a backend that was got into says it is a person"
# shellcheck disable=SC2016 # expanded there
ssh "$host" 'python=$(readlink -f /usr/bin/python3); sudo systemd-run --quiet --wait --pipe --uid=schlift-dev \
	-p NoNewPrivileges=yes -p NoExecPaths=/ -p "ExecPaths=/usr/lib/aarch64-linux-gnu $python" \
	"$python" -c "
import os
try:
    open(\"/proc/self/loginuid\", \"w\").write(\"1001\")
    print(\"  the kernel let it\")
except OSError as error:
    print(\"  the kernel did not let it:\", error)
try:
    os.execv(\"/usr/bin/id\", [\"id\"])
except PermissionError:
    print(\"  refused by the kernel\")"'

echo "an update sets a file's owner again, and changes nothing"
ssh -n "$host" sudo systemd-run --quiet --wait chown root:root /etc/sudoers

echo "someone looks around at a terminal"
ssh -tt "$host" 'uptime; sudo ls /root; echo token=drill-secret' </dev/null >/dev/null 2>&1 || true

echo "waiting for the guard"
sleep 75
said=$(ssh "$host" bash -s <<<"sudo journalctl -u schlift-guard --since @$began --no-pager -o cat")
missed=0
heard() { # what, pattern
	if grep -qE -- "$2" <<<"$said"; then echo "  ✓ $1"; else echo "  ✗ $1" && missed=1; fi
}
heard "the stranger's login" '🔴 .*Login to production by ubuntu .* not known'
heard "the key they came in by" '🟠 Changed by ubuntu: .*authorized_keys'
heard "the backend's try for a shell" '🔴 .*schlift-dev.* was stopped from starting a program: .*bash'
heard "the same, saying it is a person" '🔴 .*schlift-dev.* was stopped from starting a program: .*/usr/bin/id'
heard "the owner's login" '🔑 ubuntu \(the owner'
heard "the secret being read" '🟠 Secrets read by ubuntu: .*secrets.env'
heard "what the script ran" '↳ .*id -u'
heard "what was run without a terminal" '^cp -p ~/.ssh/authorized_keys'
heard "what was run at the terminal" '^uptime'
heard "and as root" 'ls /root'
if grep -q drill-secret <<<"$said"; then echo "  ✗ a secret was said" && missed=1; else echo "  ✓ no secret"; fi
if grep -q 'Changed by.*/etc/sudoers`' <<<"$said"; then echo "  ✗ a change that wasn't one" && missed=1; else echo "  ✓ no false alarm"; fi
if grep -qE '🔴.*drill-as-backend|🟠 Secrets read.*discord-webhook' <<<"$said"; then echo "  ✗ a person's own work said as a break-in" && missed=1; else echo "  ✓ nor for a person's own work"; fi
exit "$missed"
