# 011: the clock never steps after a suspend

## Symptom

Three days after a long host suspend, every node except web1 was still
2-3 days behind real time. `chronyd` was active on all of them. ClockSkew
alerts pending continuously. `chronyc sources` showed reachable servers
(reach 377) with small microsecond-level offsets — while
`chronyc tracking` reported the system clock **268,677 seconds slow**.

## Why

This looks impossible and isn't. Two mechanisms combine:

1. chrony's default config (`makestep 1.0 3` on el9) only *steps* the clock —
   jumps it — during the first few updates after startup. After that it only
   *slews*: adjusts the clock speed, never the time. Maximum slew rate means
   a 3-day offset corrects over weeks.
2. The small offsets in `chronyc sources` are not the system clock error.
   They are chrony's internal estimate of source quality, measured against
   its own model. The model itself was wrong by 3 days. The column to read
   first is `chronyc tracking` -> `System time`, not the sources table.

web1 escaped because it was rebooted after the host resumed. A fresh boot
steps the clock at startup. The nodes that stayed running carried the debt.

## The one-command fix

```
sudo chronyc makestep
```

forces a step outside the startup window. All four nodes went from 268,677
seconds slow to under a nanosecond in one second. ClockSkew alerts cleared
at the next evaluation.

## What this teaches

- An NTP daemon being "active" is not evidence of a correct clock. Health
  is the tracking output, not the service state.
- Slewing exists to protect applications that hate backward jumps
  (databases, anything with monotonic-time assumptions). The trade is that
  recovery from big offsets is slow by design.
- Host suspend/resume is a recurring fault injector in this lab — this is
  the third clock incident (007, the ClockSkew retune, and this one). The
  pattern is now documented once, here, instead of rediscovered each time.
- The makestep config line deserves one thought in any environment where
  machines sleep: `makestep 1.0 -1` steps at any time, not just startup.
  Right for ephemeral VMs, wrong for databases. Left at default here,
  because knowing why beats changing it.
