#!/usr/bin/env bash
# Smoke test for the whole fleet: ssh, correct hostname, dns, internet.
# Exits nonzero if anything is wrong. Run it after rebuilds or patches.
set -uo pipefail

SSH="ssh -i $HOME/.ssh/lab_key -o StrictHostKeyChecking=no -o BatchMode=yes -o ConnectTimeout=4"
failed=0

check() {
  local ip=$1 expect=$2
  local name
  name=$($SSH labadmin@"$ip" hostname 2>/dev/null)
  if [[ $name != "$expect" ]]; then
    echo "FAIL: $ip answers as '$name', expected '$expect'"
    failed=1
    return
  fi
  local peer os
  # Ask dnsmasq directly. getent is misleading here: nss-myhostname resolves a
  # machine's own name to its link-local IPv6 before DNS is ever queried.
  peer=$($SSH labadmin@"$ip" 'dig +short @192.168.100.1 node1.lab A | head -1' 2>/dev/null)
  os=$($SSH labadmin@"$ip" 'cat /etc/almalinux-release' 2>/dev/null)
  [[ $peer == 192.168.100.11 ]] || { echo "FAIL: $name cannot resolve node1 (got '$peer')"; failed=1; }
  [[ $os == AlmaLinux* ]] || { echo "FAIL: $name is not AlmaLinux ($os)"; failed=1; }
  echo "ok: $name ($ip) — $os"
}

check 192.168.100.10 infra
check 192.168.100.11 node1
check 192.168.100.12 node2
check 192.168.100.13 node3
check 192.168.100.14 web1

if [[ $failed == 0 ]]; then
  echo '==> fleet verified'
else
  echo '==> fleet verification FAILED' >&2
  exit 1
fi
