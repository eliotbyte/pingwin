#!/bin/bash
# SSH into a test VM: tools/vm/ssh.sh NAME [command...]
set -euo pipefail

NAME=${1:?name}
shift
VM_ROOT=${VM_ROOT:-$HOME/VMs}
DIR=$VM_ROOT/$NAME
source "$DIR/vm.conf"

exec ssh -i "$DIR/id_ed25519" -p "$SSH_PORT" \
    -o StrictHostKeyChecking=no -o UserKnownHostsFile="$DIR/known_hosts" \
    -o ConnectTimeout=5 -o LogLevel=ERROR \
    "$USER_NAME@127.0.0.1" "$@"
