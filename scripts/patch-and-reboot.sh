#!/usr/bin/env bash
# Patches every fleet machine and reboots the ones that need it, one at a time.
# Usage: patch-and-reboot.sh [--yes]
set -euo pipefail

SSH="ssh -i $HOME/.ssh/lab_key -o StrictHostKeyChecking=no -o BatchMode=yes"
HOSTS="192.168.100.10 192.168.100.11 192.168.100.12 192.168.100.13 192.168.100.14"

[[ ${1:-} == --yes ]] || { read -r -p "patch and reboot the whole fleet? [y/N] " c; [[ $c == y ]] || exit 1; }

for ip in $HOSTS; do
  name=$($SSH labadmin@"$ip" hostname)
  echo "==> $name: patching"
  $SSH labadmin@"$ip" 'sudo dnf update -y -q' </dev/null
  if $SSH labadmin@"$ip" 'sudo dnf needs-restarting -r >/dev/null 2>&1'; then
    echo "    no reboot needed"
  else
    echo "    rebooting"
    $SSH labadmin@"$ip" 'sudo systemctl reboot' </dev/null || true
    # Wait until ssh dies, then until it comes back.
    sleep 10
    for attempt in $(seq 1 40); do
      $SSH -o ConnectTimeout=2 labadmin@"$ip" true 2>/dev/null && break
      [[ $attempt == 40 ]] && { echo "    $name did not come back" >&2; exit 1; }
      sleep 5
    done
    echo "    back up: $($SSH labadmin@"$ip" uptime -p)"
  fi
done
echo '==> fleet patched'
