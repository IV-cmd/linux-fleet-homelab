# Disk failure runbook

## Detect

- Prometheus: the MachineDown/DiskAlmostFull alerts cover space and reachability.
  mdadm state is checked with `cat /proc/mdstat` — a `_` in the `[UU]` string
  means degraded.
- On real hardware: smartd mails before the failure. Act on it, don't archive it.

## Degraded array (what incident 008 practiced)

1. Confirm: `cat /proc/mdstat` — look for `(F)` members and `[U_]`.
2. The filesystem keeps working. You have time; use it carefully, not slowly.
3. Replace the disk (in the lab: attach a fresh virtio disk).
4. `mdadm /dev/md0 --remove /dev/vdX` the dead member.
5. `mdadm /dev/md0 --add /dev/vdY` the replacement.
6. Watch recovery in `/proc/mdstat` until `[UU]`.

## The one rule

Verify the rebuild finished **before** declaring victory. A degraded array
that never rebuilds is a time bomb with a countdown you can't see.
