# The guard

What happens on production that shouldn't go unseen is said in Discord within
a minute, and so is off the machine, out of reach of whoever is on it.

| Said | When |
|---|---|
| 🔴 | A backend or Caddy starts a program, or tries to. The backends never do, so this is someone in one |
| 🔴 | A login with a key that isn't in `known_keys` |
| 🟠 | Something that could give a way to stay is changed: SSH keys, users, sudo, units, the deploy agent, the guard. The package manager's own changes aren't said |
| 🔑 | Each login, and the commands it ran: all of them at a terminal, else what ssh was asked to run. Secrets in them are hidden |
| 🔴 | The recorder is off, or (from the backup machine) the guard has gone quiet for ten minutes |

The kernel records (`auditd`, `guard.rules`); `guard.py` reads that every
minute. The whole record, each program every login started, is in
`/var/log/audit` (a gigabyte, then the oldest goes) and in each night's backup
(`audit.tar.zst.age`).

```sh
sudo ausearch -i -k session --start today      # every command, root's by sudo too
sudo ausearch -i -k service-exec               # what the backends tried
sudo ausearch -i -k foothold                   # what was changed
deploy/guard/drill.sh ubuntu@<production>      # act out a break-in: is it all said?
```

Run the drill after changing anything here. It fails if a part isn't said.

It also stops one thing: the backends' unit lets the kernel start no program
but the backend itself (`NoExecPaths`), so a hole in it gives no shell.

Alerts go to `discord-webhook`. The logins and commands go to
`discord-log-webhook` if there is one, so that alerts stand out.

**What it can't do.** Someone who becomes root can turn it off. What they did
up to then is said, and so is the silence after, but not what they do in it.
