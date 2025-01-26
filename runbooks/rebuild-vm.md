# Rebuild a VM from scratch

Any machine in the fleet can be wiped and rebuilt in about ten minutes.
That is the point of the lab: nothing is precious, everything is in Git.

1. `scripts/rebuild-vm.sh web1` — destroys the VM, deletes its disk, creates
   an empty one with the same MAC address.
2. The empty VM PXE-boots and reinstalls AlmaLinux unattended. Because the
   MAC is unchanged, dnsmasq gives it the same fixed lease, the same address,
   and the same name.
3. `scripts/finalize-fleet.sh` — shrinks memory back to service size.
4. `cd ansible && ansible-playbook playbooks/base.yml --limit web1` plus the
   role playbooks that apply.

If the boot loop ever reinstalls a machine that already has an OS, the boot
order is wrong: it must be `hd,network`, not `network,hd`. An empty disk
fails to boot and falls through to PXE; an installed disk boots first.
