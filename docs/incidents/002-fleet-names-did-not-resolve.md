# Fleet names did not resolve, even though dnsmasq "knew" them

**Date:** 2025-01-19 (found while verifying the PXE step)
**Severity:** lab-wide — anything addressing machines by name failed

## Symptom

`getent hosts node1.lab` on a fleet machine returned nothing. Reverse lookups
answered with a garbage upstream name instead of the machine's name. But the
fixed DHCP leases worked fine — every machine always got the right address.

## Diagnosis

libvirt's network XML has two different host-entry mechanisms that look alike:

- `<dhcp><host mac=... name=... ip=...>` fixes a lease. The name rides along
  in the DHCP offer, but dnsmasq does not promise a permanent DNS record for
  it — the generated `addnhosts` file stayed empty.
- `<dns><host ip=...><hostname>...</hostname></host></dns>` writes an
  unconditional static DNS record.

The lab network only had the first kind. Name resolution depended on lease
state and client behavior instead of being a fact about the network.

## Fix

Added explicit `<dns><host>` records for all five machines to
`network/labnet.xml`. Forward lookups, FQDN lookups and reverse lookups all
answer correctly now.

## Prevention

- An address and a name are separate facts. Fixing one does not fix the other.
- `dig @192.168.100.1 <name>` straight at dnsmasq is the test that matters.
  `getent` hides which server answered what.
- If reverse lookups answer with your ISP or cloud provider's name, dnsmasq is
  forwarding queries it should answer itself.

## Follow-up damage: restarting the network under running VMs

Applying the fix meant redefining the network, and I destroyed it first. Every
VM lost connectivity: their tap interfaces detached from the bridge and did
not reattach when the network came back. A guest reboot does not help — the
qemu process and its taps survive a reboot. Only a full shutdown and start
recreates the taps on the bridge.

Lesson: never destroy a network that has running guests. For incremental
changes use `virsh net-update labnet add dns-host '<host ip=...>'`, which
edits the live network without tearing it down.
