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

# Reference Windows VMs (create-windows.sh): devices Windows has drivers for
# out of the box (SATA, e1000e, standard VGA), BIOS boot. The install ISO and
# the autounattend disc stay attached until Windows is installed
# (until `touch ~/VMs/NAME/installed` - do it once Windows is on the disk).
if [[ ${OS:-linux} == windows ]]; then
    install=()
    if [[ ! -e $DIR/installed ]]; then
        install=(-drive file="$INSTALL_ISO",media=cdrom,readonly=on,if=none,id=cd0
                 -device ide-cd,drive=cd0,bus=ide.1,bootindex=1)
        if [[ -e $DIR/unattend.iso ]]; then
            install+=(-drive file="$DIR/unattend.iso",media=cdrom,readonly=on,if=none,id=cd1
                      -device ide-cd,drive=cd1,bus=ide.2)
        fi
    fi
    exec qemu-system-x86_64 \
        -name "$NAME" \
        -machine q35,accel=kvm \
        -cpu host,hv_relaxed,hv_spinlocks=0x1fff,hv_vapic,hv_time \
        -smp "${VM_CPUS:-4}" -m "${VM_MEMORY:-4G}" \
        -drive file="$DIR/disk.qcow2",if=none,id=disk0,discard=unmap \
        -device ide-hd,drive=disk0,bus=ide.0,bootindex=0 \
        "${install[@]}" \
        -nic user,model=e1000e \
        -device VGA,xres="${SCREEN%x*}",yres="${SCREEN#*x}",edid=on \
        -device qemu-xhci -device usb-tablet \
        -rtc base=localtime \
        -qmp unix:"$DIR/qmp.sock",server=on,wait=off \
        "${display[@]}"
fi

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
