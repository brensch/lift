#!/usr/bin/env bash
# On the production server: the only thing the backup machine's SSH key can
# run (authorized_keys names it). It reads the outbox and nothing else.
set -euo pipefail
touch /opt/schlift-backup/fetched/last
exec rrsync -ro /opt/schlift-backup/outbox
