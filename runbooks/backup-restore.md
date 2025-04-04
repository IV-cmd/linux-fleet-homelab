# Backup and restore

## What is backed up

restic repo at `/backups/fleet` on infra: `/etc/prometheus`, `/etc/grafana`,
user homes. Snapshots are deduplicated, so nightly backups cost little after
the first. The repo password is a lab demo value; on anything real it lives
in the vault, because losing it means losing every backup with it.

## The drill that matters

Backups are rumors until restored. The tested sequence, actually run:

1. `md5sum /etc/prometheus/prometheus.yml` — record
2. delete the file
3. `restic -r /backups/fleet restore <snapshot> --target /tmp/restore-test`
4. copy back, checksum matches, `systemctl restart prometheus`

## Rules

- Test restores quarterly, calendar-scheduled. An untested backup is a hope.
- Restore to a scratch directory first (`--target`), never straight over the
  live path. You want to look before you overwrite.
- Backup coverage is worthless without restore speed. Know the number.
