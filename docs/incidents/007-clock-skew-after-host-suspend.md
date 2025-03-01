# Every clock-skew alert fires after the host suspends

**Date:** 2025-03-01 (observed after leaving the lab host suspended overnight)
**Type:** real incident, recurring, mitigated not fixed

## Symptom

ClockSkew firing on every fleet machine at once. Nothing was wrong with any
individual VM: chrony on each was running, sources reachable, leap status
normal.

## Diagnosis

`chronyc tracking` on a node said:

    System time : 11880.152343750 seconds slow of NTP time

11880 seconds is 3.3 hours — exactly how long the host machine had been
suspended. When the host sleeps, qemu freezes the guests' virtual CPUs and
their clocks freeze with them. On resume, every guest is behind real time by
the length of the nap, all at once.

chrony corrects the offset by *slewing* — speeding the clock slightly, by
default at most about 10% — rather than stepping it, because stepping breaks
anything comparing timestamps. Correcting 3.3 hours at slew rate takes hours,
so the alerts fire for a long time even though nothing is broken.

## Mitigation

Two choices, both defensible:

1. Accept the slew. Timestamps stay monotonic; the alerts are noise for a few
   hours. This is what the fleet does.
2. `chronyc makestep` on each guest forces an immediate step. Faster recovery,
   but time jumps backwards/forwards in one go — fine for a lab, dangerous
   anywhere with databases.

The alert was retuned: 300s offset for 15 minutes instead of 60s for 5, so a
recovering host nap clears itself before the alert fires. Recording the
incident mattered more than silencing it: a skew alert you can't explain is a
symptom you can't trust.

## The meta-lesson

This is why "the lab is a copy of real life" holds even here: laptops and
small hosts sleep, and every fleet inherited from one inherits its naps.
The same failure exists in production as clock drift after VM live-migration
or suspend-to-disk — the mechanisms differ, the shape doesn't.
