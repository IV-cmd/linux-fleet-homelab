# SMART notes — what is real in a VM and what is not

`smartctl` reads disk self-monitoring data (reallocated sectors, temperature,
power-on hours) straight from the drive firmware. It is the first place to
look when hardware is suspected: a rising reallocated-sector count means the
disk is dying *before* it fails.

**In this lab there is nothing real to read.** virtio disks are files on the
host; `smartctl -a /dev/vda` on a guest reports the device does not support
SMART, because there is no physical drive underneath. qemu can emulate some
of it for SATA devices, but it is a simulation of a simulation.

What transfers to real hardware:

- `smartctl -a` first, always. Look at Reallocated_Sector_Ct,
  Current_Pending_Sector, and Power_On_Hours before anything else.
- `smartd` runs as a daemon and mails on threshold crossings — on real
  hardware it belongs in the baseline package set.
- The drill that matters is the RAID one (incident 008): SMART tells you a
  disk is dying, mdadm is what you do about it.
