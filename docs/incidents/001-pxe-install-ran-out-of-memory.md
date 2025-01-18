# PXE installs die silently on small VMs

**Date:** 2025-01-18 (during initial lab build)
**Severity:** build blocker, no service impact — nothing existed yet

## Symptom

Five empty VMs PXE-booted, pulled the kernel and initrd over TFTP, and then
went quiet. No kickstart was ever fetched (the host's HTTP log showed zero
requests) and the disks stayed empty. No error anywhere obvious.

## Diagnosis

Watching the serial console during boot showed dracut failing with
`write error: No space left on device` and the VM halting seconds later.

The AlmaLinux network installer downloads its stage2 image (`install.img`,
about 890 MB) into a tmpfs. That tmpfs is sized at half the VM's memory by
default. With 1–2 GB VMs the tmpfs was at most ~950 MB, and the boot
environment had already eaten some of it. The download filled the filesystem
and the installer died before it ever read the kickstart.

## Fix

Bumped every VM to 3 GB for the install, then shrank memory back to service
size after the install completed (`scripts/finalize-fleet.sh`).

## Prevention

- `scripts/setup-lab.sh` creates VMs with 3 GB for exactly this reason.
- Rule of thumb learned: network installs need **install.img size × 2** RAM
  at minimum, plus slack. 2 GB is never enough for EL9 network installs.
- When a PXE boot dies silently, watch the serial console — the error is
  there even when nothing reaches the network.
