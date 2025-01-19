#!/usr/bin/env bash
# After the fleet finishes its unattended install: shrink install-time memory
# to service size, wait for ssh, and smoke-test every machine.
set -euo pipefail

declare -A MEMORY=( [infra]=2048 [node1]=1536 [node2]=1024 [node3]=1024 [web1]=1024 )

for vm in "${!MEMORY[@]}"; do
  current=$(sudo virsh dominfo "$vm" | awk '/^Max memory/ {print $3}')
  target=$(( MEMORY[$vm] * 1024 ))
  if [[ $current != "$target" ]]; then
    sudo virsh setmaxmem "$vm" --config "${MEMORY[$vm]}M" >/dev/null
    sudo virsh setmem "$vm" --config "${MEMORY[$vm]}M" >/dev/null
    echo "$vm: memory set to ${MEMORY[$vm]}M (active on next boot)"
  fi
done

echo '==> waiting for ssh on every machine'
for ip in 192.168.100.1{0,1,2,3,4}; do
  for attempt in $(seq 1 60); do
    if ssh -i ~/.ssh/lab_key -o StrictHostKeyChecking=no -o ConnectTimeout=2 -o BatchMode=yes \
        labadmin@"$ip" true 2>/dev/null; then
      echo "    $ip reachable"
      break
    fi
    if [[ $attempt == 60 ]]; then
      echo "    $ip never came up" >&2
      exit 1
    fi
    sleep 5
  done
done

echo '==> smoke test'
for ip in 192.168.100.1{0,1,2,3,4}; do
  ssh -i ~/.ssh/lab_key -o StrictHostKeyChecking=no -o BatchMode=yes labadmin@"$ip" \
    'echo "    $(hostname): $(cat /etc/almalinux-release), $(nproc) cpu, $(free -m | awk "/^Mem/ {print \$2}")M ram"'
done
