# Baseline hardening — what the fleet ships with, with proof

Everything below is live output from the fleet, not aspiration.

## SELinux

    $ getenforce
    Enforcing

Enforcing since the kickstart (`selinux --enforcing`), never disabled.
Zero AVC denials in normal operation — the baseline services all run inside
policy. When something does get denied, `ausearch -m avc -ts today` is the
first command, and the answer is almost never "disable SELinux".

## firewalld

Every machine runs firewalld with a role-based policy: ssh plus exactly the
ports the role needs (9100 fleet-wide for prometheus scraping, 6443/10250/
8472udp on k3s nodes, monitoring ports on infra). Defined in
`ansible/playbooks/firewalld.yml`, applied with `immediate: true` so runtime
and permanent config never drift apart.

## ssh

    $ sudo sshd -T | grep -E 'passwordauthentication|x11forwarding|maxauthtries'
    passwordauthentication no
    x11forwarding no
    maxauthtries 3

Key-only login. Root login is key-only by el9 default
(`permitrootlogin without-password`). The lesson hiding here: el9 loads
`sshd_config.d/` drop-ins **before** the main file and first match wins —
hardening must be an early drop-in (`00-lab-hardening.conf`), editing
`sshd_config` alone loses silently to the stock drop-ins.

## sudo

    labadmin ALL=(ALL) NOPASSWD:ALL
    %wheel    ALL=(ALL) NOPASSWD:ALL

Passwordless sudo is a deliberate lab trade — the machines are unreachable
outside the NAT. On anything real, NOPASSWD comes off. The sudoers files are
written by Ansible with `validate: visudo -cf %s` — a syntax error can't
lock everyone out because the file is checked before it is installed.

## time

chronyd everywhere, enforced by the baseline playbook. It matters more than
it looks: TLS, Kerberos, log correlation and alert evaluation all quietly
depend on sane clocks — see incident 007 for what happens when they aren't.

## storage layout

The fleet installs use plain partitions (`autopart --type=plain` in the
kickstart): simple, correct for disposable VMs. LVM is practiced as a drill
on web1 — pv/vg/lv creation plus a live online resize of a mounted xfs
filesystem (incident 008 appendix), because that is the operation that
actually comes up in incidents.
