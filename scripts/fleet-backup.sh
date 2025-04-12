#!/bin/bash
# Nightly fleet backup: local repo on infra, then copied off-box to the host mirror.
# Password lives in /root/.restic-password (same value is in the Ansible vault).
set -euo pipefail
export RESTIC_PASSWORD_FILE=/root/.restic-password
export RESTIC_FROM_PASSWORD_FILE=/root/.restic-password
SOURCES="/etc/prometheus /etc/grafana /etc/alertmanager"
restic -r /backups/fleet backup $SOURCES --quiet
restic copy --from-repo /backups/fleet --repo sftp:ubuntu@192.168.100.1:/backups/fleet-mirror --quiet
restic -r /backups/fleet forget --keep-last 7 --prune --quiet
echo "backup ok: $(date -Iseconds)"
