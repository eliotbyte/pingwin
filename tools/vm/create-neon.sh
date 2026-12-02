#!/bin/bash
# Create the Plasma 6.8 test VM: Ubuntu 24.04 cloud image + KDE neon (User
# Edition), the only place this tree builds whole (it pins Plasma 6.8).
#
#   tools/vm/create-neon.sh [NAME]          (default neon-6.8)
#
# Needs ~/VMs/iso/ubuntu-24.04-server-cloudimg-amd64.img, checked against the
# signed SHA256SUMS (ubuntu-cloudimage-keyring). The neon archive key is
# fetched and refused unless its fingerprint is the one below (cross-checked
# with keyserver.ubuntu.com on 2026-12-02).
set -euo pipefail

NAME=${1:-neon-6.8}
HERE=$(cd "$(dirname "$0")" && pwd)
IMG=${VM_ROOT:-$HOME/VMs}/iso/ubuntu-24.04-server-cloudimg-amd64.img
NEON_FPR=444DABCF3667D0283F894EDDE6D4736255751E5D

key=$(mktemp)
trap 'rm -f "$key"' EXIT
curl -sf https://archive.neon.kde.org/public.key -o "$key"
fpr=$(gpg --show-keys --with-colons "$key" 2>/dev/null | awk -F: '/^fpr/{print $10; exit}')
[[ $fpr == "$NEON_FPR" ]] || { echo "neon key fingerprint $fpr, expected $NEON_FPR" >&2; exit 1; }

EXTRA_APT="deb http://archive.neon.kde.org/user noble main" EXTRA_APT_KEY=$key \
    "$HERE/create.sh" "$NAME" "$IMG" neon-desktop 60
