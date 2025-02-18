# The disk alert fires before the disk is full — that is the point

**Date:** 2025-02-18 (deliberate drill: filled web1's disk with dd)
**Type:** deliberate breakage drill, everything recovered

## What I did

`dd if=/dev/zero of=bigfile bs=1M count=11500` on web1 — about 11.5 GB on a
17 GB disk, taking it from 13% used to about 80%.

## What happened

The DiskAlmostFull alert went pending within one scrape interval (15s) of the
usage crossing 70%, and fired after the 5-minute `for:` elapsed — minutes
before the disk would actually fill. rm the file, and the alert cleared on
its own at the next evaluation.

## Why the timeline matters

- alert at 70% for 5 minutes: you hear about it while you can still act
- a full disk: ssh may still work, but journald, rpm and half the tools start
  failing in creative ways
- the drill's real lesson: an alert you never test is a rumor. The whole
  chain (node_exporter → prometheus → rule → notification) has to be proven
  with real fire, not assumed.
