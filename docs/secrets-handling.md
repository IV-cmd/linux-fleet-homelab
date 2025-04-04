# How this repo handles secrets

The lab password is deliberately published — the machines are unreachable
outside the host's NAT, and a homelab that needs real secrets management to
log into itself is solving the wrong problem. That is stated in the README
and it is still true.

But real fleets have real secrets, so the mechanism is demonstrated, not just
described: `ansible/group_vars/secrets.yml` is encrypted with **Ansible
Vault** (AES256, check the file — it is ciphertext in git). The password file
is gitignored. Workflows:

    ansible-vault view  group_vars/secrets.yml --vault-password-file ~/.vaultpass
    ansible-vault edit  group_vars/secrets.yml --vault-password-file ~/.vaultpass
    ansible-playbook playbooks/base.yml --vault-password-file ~/.vaultpass

The rules that matter wherever this is copied:

- The vault password never enters git, shell history, or documentation.
- Encrypt whole variable files, not individual strings inline, until the team
  is comfortable — inline vault strings are readable in `git log` diffs in a
  way that invites mistakes.
- Whoever can decrypt can be audited: vault access is the access list.
