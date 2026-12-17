#!/usr/bin/env bash
# On the production server: the only thing the backup machine's SSH key can
# run (authorized_keys names it). It reads the outbox and nothing else.
set -euo pipefail
# Looking only at whether the guard is alive (watch-site.sh) isn't a fetch.
case "${SSH_ORIGINAL_COMMAND:-}" in
*/GUARD) ;;
*) touch /opt/schlift-backup/fetched/last ;;
esac
exec rrsync -ro /opt/schlift-backup/outbox
