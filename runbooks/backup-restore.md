# Backup and restore

## What is backed up

`/usr/local/bin/fleet-backup.sh` runs nightly at 03:17 from root's cron on
infra. It backs up `/etc/prometheus`, `/etc/grafana` and `/etc/alertmanager`
into the local restic repo at `/backups/fleet`, then copies the snapshot
off-box into a second repo on the lab host at `/backups/fleet-mirror`
(over sftp), then prunes to 7 snapshots. Two copies, two machines, same
password.

The password is not a demo value. It is a random 48-hex string held in two
places only: `/root/.restic-password` on infra and `restic_password` in the
Ansible vault. Losing both means losing every backup with them. That is the
correct trade for encryption at rest.

## The drill that matters

Backups are rumors until restored. Both copies have been restore-tested.

Local copy, the original drill:

1. `md5sum /etc/prometheus/prometheus.yml` — record
2. delete the file
3. `restic -r /backups/fleet restore <snapshot> --target /tmp/restore-test`
4. copy back, checksum matches, `systemctl restart prometheus`

Off-box copy, tested on the host itself:

1. `restic -r /backups/fleet-mirror restore latest --target /tmp/restore-test`
2. 27 files restored. Compare sha256 of the restored grafana datasource
   config against the live file on infra: identical.

## Rules

- Test restores quarterly, calendar-scheduled. An untested backup is a hope.
- Restore to a scratch directory first (`--target`), never straight over the
  live path. You want to look before you overwrite.
- The off-box copy is still inside the same building (the lab host). A real
  setup adds a third copy off-site or in a cloud bucket. The mechanism is
  identical: one more `restic copy` line.
- Backup coverage is worthless without restore speed. Know the number.
