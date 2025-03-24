# Out-of-band power control with IPMI

**Date:** 2025-03-24 (drill: VirtualBMC + ipmitool against web1)
**Type:** deliberate drill

## What this is

Real servers have a BMC — a small independent computer on the motherboard
that stays powered even when the server is off. You reach it over the network
with IPMI and can power-cycle a machine that is completely frozen, which is
the difference between fixing it from your desk and driving to the datacenter.

The lab has no physical BMCs, so VirtualBMC emulates one: it translates IPMI
commands into libvirt calls. The point of the drill is that the *workflow* is
identical to real hardware.

## The drill, copied from the terminal

    ipmitool -I lanplus -H <bmc> -U admin -P *** power status
    Chassis Power is on

    ipmitool -I lanplus -H <bmc> -U admin -P *** power off
    Chassis Power Control: Down/Off
    → virsh domstate web1: shut off

    ipmitool -I lanplus -H <bmc> -U admin -P *** power on
    → virsh domstate web1: running

## What I took away

- Out-of-band means exactly that: this channel works when ssh, the OS and
  even the bootloader are all dead. It controls power, nothing else.
- The hard part in the lab was not IPMI but plumbing: libvirt's socket is
  group-restricted, group membership does not apply to already-running
  sessions, and the BMC daemon needs the right credentials end to end. Real
  BMC work feels like this too: the protocol is simple, the access path is
  the job.
- Never `power off` a machine you can't physically or virtually reach. I
  checked the power path both directions before relying on it.
