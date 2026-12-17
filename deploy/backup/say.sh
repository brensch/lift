#!/usr/bin/env bash
# Say $1 in the owner's Discord channel. The webhook is a secret, so it is
# read from a file and handed to curl unseen by `ps`.
set -euo pipefail
url=$(cat "$(dirname "$0")/discord-webhook")
python3 -c 'import json,sys; print(json.dumps({"content": sys.argv[1], "allowed_mentions": {"parse": []}}))' "$1" |
	curl -fsS -m 20 --retry 3 -H 'Content-Type: application/json' --data-binary @- -K <(printf 'url = "%s"\n' "$url")
