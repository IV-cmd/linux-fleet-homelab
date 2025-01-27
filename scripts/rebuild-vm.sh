#!/usr/bin/env bash
# Wipes one VM and lets it reinstall itself from PXE. Usage: rebuild-vm.sh web1
set -euo pipefail

vm=${1:?usage: rebuild-vm.sh <vm-name>}
read -r -p "really wipe and reinstall $vm? [y/N] " confirm
[[ $confirm == y ]] || exit 1

sudo virsh destroy "$vm" 2>/dev/null || true
sudo virsh undefine "$vm" --nvram 2>/dev/null || sudo virsh undefine "$vm"
sudo rm -f "/var/lib/libvirt/images/$vm.qcow2"

mac=$(awk -F'"' -v n="$vm" '$0 ~ "name=.${n}." {print $2}' /dev/null 2>/dev/null || true)
mac=$(grep "name='$vm'" "$(dirname "$0")/../network/labnet.xml" | sed -E "s/.*mac='([^']+)'.*/\1/")
[[ -n $mac ]] || { echo "no fixed lease for $vm in network/labnet.xml" >&2; exit 1; }

sudo virt-install \
  --name "$vm" --memory 3072 --vcpus 1 \
  --disk size=18,pool=default,format=qcow2,bus=virtio \
  --network network=labnet,mac="$mac",model=virtio \
  --boot hd,network --os-variant centos-stream9 \
  --graphics none --noautoconsole --noreboot >/dev/null
sudo virsh start "$vm" >/dev/null
# A rebuilt machine gets new ssh host keys; forget the old ones now so the
# first login after the install does not fail verification.
ip=$(grep "name='$vm'" "$(dirname "$0")/../network/labnet.xml" | sed -E "s/.*ip='([^']+)'.*/\1/")
ssh-keygen -R "$ip" -f "$HOME/.ssh/known_hosts" >/dev/null 2>&1 || true
echo "$vm is reinstalling; watch with: sudo virsh console $vm"
