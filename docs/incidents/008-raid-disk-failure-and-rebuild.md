# RAID disk failure and rebuild

**Date:** 2025-03-22 (deliberate drill on web1: 2 GB RAID1 over two virtio disks)
**Type:** deliberate breakage drill, data intact throughout

## What I did

Built a RAID1 mirror over vdc+vdd with mdadm, put a file on it, then failed
one member: `mdadm /dev/md0 --fail /dev/vdd`.

## What happened, copied from the terminal

After the fail:

    md0 : active raid1 vdd[1](F) vdc[0]
          2094080 blocks super 1.2 [2/1] [U_]

`[U_]` — one member up, one down. The array is degraded but **the data was
still readable**: `cat /mnt/raid/proof` answered with the file's contents.
That is the entire point of mirroring.

Then the rebuild:

    mdadm /dev/md0 --remove /dev/vdd
    mdadm /dev/md0 --add /dev/vde

    [=====>...............]  recovery = 28.7% finish=0.0min speed=300928K/sec

mdadm resyncs the mirror in the background while the filesystem stays online.
Small arrays finish in seconds; the same mechanics at 8 TB take hours, which
is exactly the window where a second disk failure is fatal.

## What I took away

- RAID is not backup. It answers one question — "a disk died at 3 AM, is the
  service still up?" — and answers nothing about deletion or corruption.
- Degraded-but-serving is the state that matters. The drill is boring on
  purpose: boring is what you want from disk failures.
- The replacement workflow is fail → remove → add, and `/proc/mdstat` is the
  honest source of truth.

## Appendix: LVM live resize, same machine

While the array rebuilt, I grew the scratch logical volume from 1 GB to 3 GB
with the filesystem **mounted and in use**: `lvextend` then `xfs_growfs
/mnt/scratch`. xfs only grows online, never shrinks — a real constraint worth
knowing before you need it. First attempt failed with "256 extents needed,
255 available": LVM arithmetic is exact, not approximate.
