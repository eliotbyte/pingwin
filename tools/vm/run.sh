#!/bin/bash
# Start a test VM created by create.sh, in a window on this desktop.
#
#   tools/vm/run.sh NAME [--headless]
#
# - SSH: tools/vm/ssh.sh NAME
# - this repository is mounted read-only in the VM at /mnt/repo
# - screenshots: tools/vm/screenshot.sh NAME out.png (QMP socket)
# - screen size: VM_SCREEN=WxH (default 1366x768, the stand's scene size)
set -euo pipefail

NAME=${1:?name}
VM_ROOT=${VM_ROOT:-$HOME/VMs}
DIR=$VM_ROOT/$NAME
REPO=$(realpath "$(dirname "$0")/../..")
source "$DIR/vm.conf"

SCREEN=${VM_SCREEN:-1366x768}

display=(-display gtk,zoom-to-fit=on)
[[ ${2:-} == --headless ]] && display=(-display none)

exec qemu-system-x86_64 \
    -name "$NAME" \
    -machine q35,accel=kvm \
    -cpu host -smp "${VM_CPUS:-4}" -m "${VM_MEMORY:-6G}" \
    -drive file="$DIR/disk.qcow2",if=virtio,discard=unmap \
    -drive file="$DIR/seed.iso",media=cdrom,readonly=on \
    -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:"$SSH_PORT"-:22 \
    -device virtio-vga,edid=on,xres="${SCREEN%x*}",yres="${SCREEN#*x}" \
    -device qemu-xhci -device usb-tablet \
    -virtfs local,path="$REPO",mount_tag=repo,security_model=none,readonly=on \
    -qmp unix:"$DIR/qmp.sock",server=on,wait=off \
    -serial file:"$DIR/serial.log" \
    "${display[@]}"
