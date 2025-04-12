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

## RAID 5 degraded array — treat as an emergency

A degraded RAID 5 is not a ticket for next week. The array has zero
redundancy until the rebuild completes, and the rebuild window is hours on
real disks (a 4 TB member at 150 MB/s is degraded for ~7 hours). Sequence:

1. Confirm: `cat /proc/mdstat`, note `finish=` and `speed=` — that is the
   exposure window.
2. If no rebuild is running: identify the replacement disk,
   `mdadm /dev/mdN --add /dev/sdX`, verify `recovery` starts.
3. Do not reboot, do not fail anything else, do not run heavy I/O unless
   the data matters less than the rebuild time.
4. If a second member shows errors mid-rebuild: the array is already lost.
   Stop touching it and go to the restore path — this is what the off-box
   restic copy is for. See incident 010 for the demonstrated endgame.
5. After rebuild: check the event count matches the member count
   (`mdadm --detail`), then figure out why the first disk died.
