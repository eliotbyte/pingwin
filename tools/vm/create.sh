#!/bin/bash
# Create a test VM from an Ubuntu cloud image and install a Plasma desktop
# into it with cloud-init (no installer to click through).
#
#   tools/vm/create.sh NAME BASE_IMAGE [DESKTOP_PACKAGE] [DISK_GB]
#   tools/vm/create.sh kubuntu-26.04 ~/VMs/iso/ubuntu-26.04-server-cloudimg-amd64.img
#
# Creates $VM_ROOT/NAME/ (default VM_ROOT=~/VMs):
#   disk.qcow2   overlay on top of the base image
#   seed.iso     cloud-init data
#   id_ed25519   SSH key for the test user
#   credentials  login and password of the test user (mode 600)
#   vm.conf      SSH port etc. for run.sh / ssh.sh
#
# The first boot installs DESKTOP_PACKAGE (default kubuntu-desktop) and
# reboots into Plasma with automatic login. Watch it with run.sh.
#
# An extra apt repository (KDE neon for Plasma 6.8) is added before anything
# is installed when both are set:
#   EXTRA_APT="deb http://archive.neon.kde.org/user noble main"
#   EXTRA_APT_KEY=path/to/armored.key   (check its fingerprint first)
# See tools/vm/create-neon.sh.
set -euo pipefail

NAME=${1:?name}
BASE=$(realpath "${2:?base image}")
DESKTOP=${3:-kubuntu-desktop}
DISK_GB=${4:-60}
VM_ROOT=${VM_ROOT:-$HOME/VMs}
DIR=$VM_ROOT/$NAME
USER_NAME=tester

if [[ -e $DIR/disk.qcow2 ]]; then
    echo "$DIR/disk.qcow2 already exists" >&2
    exit 1
fi
mkdir -p "$DIR"
chmod 700 "$DIR"

# Free host port for SSH, stable per VM
port=2222
while grep -qs "SSH_PORT=$port\$" "$VM_ROOT"/*/vm.conf; do port=$((port + 1)); done
cat > "$DIR/vm.conf" <<EOF
SSH_PORT=$port
USER_NAME=$USER_NAME
EOF

ssh-keygen -q -t ed25519 -N '' -C "$NAME-test" -f "$DIR/id_ed25519"
password=$(openssl rand -base64 18)
printf 'login: %s\npassword: %s\n' "$USER_NAME" "$password" > "$DIR/credentials"
chmod 600 "$DIR/credentials"
hash=$(openssl passwd -6 "$password")

apt_block=""
if [[ -n ${EXTRA_APT:-} ]]; then
    [[ -f ${EXTRA_APT_KEY:-} ]] || { echo "EXTRA_APT needs EXTRA_APT_KEY" >&2; exit 1; }
    apt_block=$(printf 'apt:
  sources:
    extra.list:
      source: "%s"
      key: |
%s
' \
        "$EXTRA_APT" "$(sed 's/^/        /' "$EXTRA_APT_KEY")")
fi

qemu-img create -q -f qcow2 -F qcow2 -b "$BASE" "$DIR/disk.qcow2" "${DISK_GB}G"

seed=$(mktemp -d)
trap 'rm -rf "$seed"' EXIT
cat > "$seed/meta-data" <<EOF
instance-id: $NAME
local-hostname: $NAME
EOF
cat > "$seed/user-data" <<EOF
#cloud-config
users:
  - name: $USER_NAME
    gecos: Test User
    groups: [adm, sudo]
    shell: /bin/bash
    sudo: ALL=(ALL) NOPASSWD:ALL
    lock_passwd: false
    passwd: '$hash'
    ssh_authorized_keys:
      - $(cat "$DIR/id_ed25519.pub")
ssh_pwauth: false
$apt_block
locale: ru_RU.UTF-8
timezone: Europe/Moscow
keyboard:
  layout: us,ru
  options: grp:alt_shift_toggle
package_update: true
package_upgrade: true
packages:
  - $DESKTOP
  - language-pack-ru
  - language-pack-kde-ru
  - qemu-guest-agent
  - spice-vdagent
  - git
  - build-essential
  - cmake
  - extra-cmake-modules
write_files:
  - path: /etc/sddm.conf.d/autologin.conf
    content: |
      [Autologin]
      User=$USER_NAME
      Session=plasma
  # Plasma 6.8 on neon logs in with plasmalogin (Plasma Login Manager), not SDDM.
  - path: /etc/plasmalogin.conf
    content: |
      [Autologin]
      User=$USER_NAME
      Session=plasma
      Relogin=true
runcmd:
  - [systemctl, set-default, graphical.target]
  - [mkdir, -p, /mnt/repo]
  - [sh, -c, 'echo "repo /mnt/repo 9p trans=virtio,version=9p2000.L,ro,nofail 0 0" >> /etc/fstab']
power_state:
  mode: reboot
  message: Desktop installed, rebooting into Plasma
  timeout: 30
EOF
genisoimage -quiet -output "$DIR/seed.iso" -volid cidata -joliet -rock "$seed/user-data" "$seed/meta-data"

echo "Created $DIR (SSH port $port). Start it with: tools/vm/run.sh $NAME"
