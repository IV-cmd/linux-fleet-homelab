# Grafana installed fine but refused to start on boot

**Date:** 2025-02-05 (found while finishing the monitoring step)
**Severity:** monitoring machine only, but silently — everything looked done

## Symptom

Ansible said "Unable to enable service grafana-server" and the playbook
stopped. The odd part: the grafana RPM was installed and `systemctl start`
worked when run by hand.

## Diagnosis

```
Failed to execute /usr/lib/systemd/systemd-sysv-install: No such file or directory
```

`/usr/lib/systemd/systemd-sysv-install` is a symlink to `chkconfig`, and the
AlmaLinux minimal install does not include the `chkconfig` package. The
symlink was dangling. Enabling any service that goes through the SysV
compatibility path — the grafana RPM still ships one — fails, even though
starting the same service works fine.

## Fix

`dnf install chkconfig`, then `systemctl enable --now grafana-server` works.
`chkconfig` is now in the base package list so every machine gets it at
baseline time.

## Prevention

- "installed" and "enabled" are different facts. The playbook recap counts
  them separately; read both.
- A dangling symlink inside /usr/lib/systemd is a great reminder that minimal
  images trade completeness for size, and the missing pieces show up far from
  their cause.
