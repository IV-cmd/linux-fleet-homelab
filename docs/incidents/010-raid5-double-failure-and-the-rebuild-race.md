# 010: RAID 5 double failure and the rebuild race

## What I did

Built a 3-member RAID 5 on web1 (loopback files behind dm-linear passthroughs,
so device mapper could inject real I/O errors later). Wrote 300 MB of random
data, recorded its checksum. Then the drill: fail one disk, remove it, add a
replacement, and fail a second disk while the rebuild is still running.

## What actually happened, in order

**Attempt 1 — the rebuild won.** Unthrottled, the 1 GB rebuild finished in
about 5 seconds (300 MB/s). The second failure landed after the rebuild, so
the array had full redundancy again and shrugged it off. Checksum intact.
First lesson: RAID 5 does not protect against two failures in total. It
protects against two failures **inside the rebuild window**. The window is
the product.

**Attempt 2 — mdadm refused.** With the array degraded mid-rebuild,
`mdadm --fail` of a surviving member was rejected, even with `--force`:
"array will be failed." mdadm will not let an administrator destroy the last
redundancy by command. Real hardware does not ask permission. This is why the
drill needs error injection (`dmsetup` swapping the device table to `error`,
which is what a dying disk actually looks like to the kernel) and not just
administrative commands.

**Attempt 3 — the throttle made the window honest.** Loop devices rebuild in
seconds, which makes the race unwinnable by hand. Real disks do not:
a 4 TB drive rebuilding at a realistic 100-200 MB/s is degraded for
**6 to 11 hours**. I capped the rebuild at 1 MB/s
(`echo 1000 > /proc/sys/dev/raid/speed_limit_max`), which stretched the
window to 15 minutes — visible in `/proc/mdstat` as
`finish=15.0min speed=1152K/sec`. That number is the exposure. Every minute
of it, one more disk death costs everything.

**Then the second disk died for real.** dm-error injection mid-rebuild:

```
md1 : broken raid5 dm-2[3] dm-3[2] dm-1[0](F)
      2093056 blocks super 1.2 level 5, algorithm 2 [3/1] [__U]
kernel: md/raid:md1: Cannot continue operation (2/3 failed).
```

`broken` is the kernel's own word. Reads of the test file returned
`Input/output error`. And the part that matters: **restoring the dead disk
did not bring the data back.** Once two members are gone in RAID 5, the
parity math has no solution. The array stays broken with the hardware fully
healthy. This is the difference between degradation and loss, and it is
permanent.

## When RAID 1, when RAID 5, when neither

- **RAID 1**: small arrays, boot disks, anything where simplicity beats
  capacity. Rebuild is a straight copy of one disk — fast, and the window
  is short. Costs half your capacity.
- **RAID 5**: reads-heavy bulk storage where capacity matters. Costs one
  disk of capacity. The rebuild is long (every surviving disk must be read
  in full) and the window is dangerous exactly because disks in an array
  are the same age, same batch, same workload — failures cluster.
- **Neither protects against**: deletion, corruption, fire, or ransomware.
  RAID is availability, not backup. The off-box restic copy in this same
  repo is what survives the scenario this incident demonstrates.
- The real answer to the rebuild race at scale is RAID 6 (two parity
  blocks, survives two failures) plus hot spares plus alerts on degraded
  state — the `MdRaidDegraded` alert in this lab is not decoration, it is
  the alarm that the window is open.

## What I changed because of this

The disk-failure runbook now includes the RAID 5 specific sequence:
a degraded RAID 5 is a rebuild-emergency, not a ticket for next week,
because the second failure is uncorrectable. The throttle lesson generalizes:
when you drill, control the clock, or the drill teaches nothing.
