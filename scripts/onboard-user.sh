#!/usr/bin/env bash
# Adds a user to every fleet machine with their ssh key.
# Users are declared in ansible/playbooks/users.yml; this script inserts the
# entry there and applies the users playbook.
# Usage: onboard-user.sh <username> <ssh-public-key-file>
set -euo pipefail

user=${1:?usage: onboard-user.sh <username> <ssh-public-key-file>}
keyfile=${2:?usage: onboard-user.sh <username> <ssh-public-key-file>}
key=$(cat "$keyfile")

cd "$(dirname "$0")/../ansible"
if grep -q "name: $user\$" playbooks/users.yml; then
  echo "$user is already in playbooks/users.yml" >&2
  exit 1
fi

# Insert the new entry at the end of the lab_users list, just before "  tasks:".
# Insert the new entry before the tasks list. YAML is whitespace-sensitive, so
# edit it line-wise instead of trusting shell string concatenation.
USER="$user" KEY="$key" python3 - <<'PYEOF'
import os
lines = open('playbooks/users.yml').read().splitlines(keepends=True)
entry = [f'      - name: {os.environ["USER"]}\n', '        groups: []\n', f'        ssh_key: "{os.environ["KEY"]}"\n']
idx = next(i for i, line in enumerate(lines) if line.startswith('  tasks:'))
lines[idx:idx] = entry
open('playbooks/users.yml', 'w').write(''.join(lines))
PYEOF

ansible-playbook playbooks/users.yml
echo "$user onboarded; remove the entry and rerun the playbook to offboard"
