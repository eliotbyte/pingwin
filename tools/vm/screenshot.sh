#!/bin/bash
# Screenshot of a running test VM's screen: tools/vm/screenshot.sh NAME out.png
set -euo pipefail

NAME=${1:?name}
OUT=$(realpath -m "${2:?output .png}")
VM_ROOT=${VM_ROOT:-$HOME/VMs}
DIR=$VM_ROOT/$NAME

python3 -I - "$DIR/qmp.sock" "$OUT" <<'EOF'
import json, socket, sys
sock_path, out = sys.argv[1], sys.argv[2]
s = socket.socket(socket.AF_UNIX)
s.connect(sock_path)
f = s.makefile("rw")
def cmd(c, **args):
    f.write(json.dumps({"execute": c, "arguments": args} if args else {"execute": c}) + "\n"); f.flush()
    while True:
        r = json.loads(f.readline())
        if "return" in r or "error" in r:
            return r
f.readline()  # greeting
cmd("qmp_capabilities")
r = cmd("screendump", filename=out, format="png")
if "error" in r:
    sys.exit(r["error"]["desc"])
EOF
echo "$OUT"
