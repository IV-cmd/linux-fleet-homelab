#!/usr/bin/env bash
# Builds the whole lab host from scratch: virtualization stack, isolated
# network, PXE boot files, kickstart server, and the empty fleet VMs.
# Idempotent: every step checks before it creates.
set -euo pipefail

ALMA_VERSION=9.5
ALMA_MIRROR="https://vault.almalinux.org/${ALMA_VERSION}/BaseOS/x86_64/os"
TFTP_ROOT=/var/lib/libvirt/tftp
WWW_ROOT=/srv/lab-www
REPO_ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)

if [[ $EUID -ne 0 ]]; then
  echo "run as root: sudo $0" >&2
  exit 1
fi

echo '==> installing packages'
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq qemu-kvm libvirt-daemon-system libvirt-clients virtinst \
  syslinux-common pxelinux ansible curl python3

echo '==> defining the labnet network'
if ! virsh net-info labnet >/dev/null 2>&1; then
  virsh net-define "$REPO_ROOT/network/labnet.xml"
fi
virsh net-start labnet 2>/dev/null || true
virsh net-autostart labnet >/dev/null

echo '==> copying the PXE boot files'
mkdir -p "$TFTP_ROOT/alma9" "$TFTP_ROOT/pxelinux.cfg"
cp -u /usr/lib/PXELINUX/pxelinux.0 "$TFTP_ROOT/"
cp -u /usr/lib/syslinux/modules/bios/ldlinux.c32 "$TFTP_ROOT/"
cp -u "$REPO_ROOT/network/tftp/pxelinux.cfg/default" "$TFTP_ROOT/pxelinux.cfg/default"
for file in vmlinuz initrd.img; do
  if [[ ! -s "$TFTP_ROOT/alma9/$file" ]]; then
    curl -fSL -o "$TFTP_ROOT/alma9/$file" "$ALMA_MIRROR/images/pxeboot/$file"
  fi
done

echo '==> serving the kickstart file'
mkdir -p "$WWW_ROOT"
cp -u "$REPO_ROOT/kickstart/ks.cfg" "$WWW_ROOT/ks.cfg"
cat > /etc/systemd/system/lab-www.service <<UNIT
[Unit]
Description=Kickstart and lab file server
After=network.target

[Service]
ExecStart=/usr/bin/python3 -m http.server 8000 --directory $WWW_ROOT
Restart=always
RestartSec=2

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now lab-www

echo '==> creating the empty fleet VMs'
# boot order hd,network: an empty disk falls through to PXE, an installed
# disk boots the OS. That is what makes the fleet self-installing.
create_vm() {
  local name=$1 mac=$2 memory=$3
  if virsh dominfo "$name" >/dev/null 2>&1; then
    echo "    $name exists, skipping"
    return
  fi
  virt-install \
    --name "$name" --memory "$memory" --vcpus 1 \
    --disk size=18,pool=default,format=qcow2,bus=virtio \
    --network network=labnet,mac="$mac",model=virtio \
    --boot hd,network \
    --os-variant centos-stream9 \
    --graphics none --noautoconsole --noreboot >/dev/null
  virsh start "$name" >/dev/null
  echo "    $name created and started"
}
# 3 GB during install: the installer stage2 image (~890 MB) loads into a RAM
# tmpfs sized at half the memory. Shrink to the service size after install.
create_vm infra 52:54:00:aa:00:10 3072
create_vm node1 52:54:00:aa:00:11 3072
create_vm node2 52:54:00:aa:00:12 3072
create_vm node3 52:54:00:aa:00:13 3072
create_vm web1  52:54:00:aa:00:14 3072

echo '==> done: VMs are now PXE-installing AlmaLinux'
echo '    watch progress: virsh console infra'
echo '    after install: scripts/finalize-fleet.sh shrinks memory and tests ssh'
