#!/bin/bash
# Keep taking screenshots of a running test VM for the stand's live view
# (research/vm.html, http://127.0.0.1:8765/vm.html).
#
#   tools/vm/live.sh NAME [INTERVAL_SECONDS]
#
# Writes research/vm/NAME.png (replaced atomically) and research/vm/NAME.json
# ({name, time, width, height, active}) until stopped with Ctrl+C.
#
# On start it turns off screen blanking and the automatic screen lock in the
# VM's Plasma session (over SSH, best effort) and moves the mouse once to wake
# a screen that is already off: KWin powers the output down when idle, and
# QEMU then shows "Display output is not active".
set -euo pipefail

NAME=${1:?name}
INTERVAL=${2:-1}
VM_ROOT=${VM_ROOT:-$HOME/VMs}
DIR=$VM_ROOT/$NAME
HERE=$(dirname "$0")
REPO=$(realpath "$HERE/../..")
OUT=$REPO/research/vm
mkdir -p "$OUT"

[[ -S $DIR/qmp.sock ]] || { echo "$NAME is not running (no $DIR/qmp.sock)" >&2; exit 1; }

echo "== keeping the screen on in $NAME"
"$HERE/ssh.sh" "$NAME" '
    kwriteconfig6 --file powerdevilrc --group AC --group Display --key TurnOffDisplayWhenIdle false
    kwriteconfig6 --file powerdevilrc --group AC --group Display --key DimDisplayWhenIdle false
    kwriteconfig6 --file powerdevilrc --group AC --group SuspendAndShutdown --key AutoSuspendAction 0
    kwriteconfig6 --file kscreenlockerrc --group Daemon --key Autolock false
    kwriteconfig6 --file kscreenlockerrc --group Daemon --key LockOnResume false
    export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u)/bus
    qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement reparseConfiguration >/dev/null 2>&1 || true
    qdbus6 org.freedesktop.ScreenSaver /ScreenSaver configure >/dev/null 2>&1 || true
' || echo "   (could not reach $NAME over SSH; the screen may still go dark when idle)"

echo "== $NAME -> $OUT/$NAME.png every ${INTERVAL}s (Ctrl+C to stop)"
exec python3 -I - "$DIR/qmp.sock" "$OUT" "$NAME" "$INTERVAL" <<'EOF'
import json, os, socket, struct, sys, time, zlib

sock_path, out, name, interval = sys.argv[1], sys.argv[2], sys.argv[3], float(sys.argv[4])
png, meta = os.path.join(out, name + ".png"), os.path.join(out, name + ".json")
tmp_png = os.path.join(out, "." + name + ".tmp.png")

s = socket.socket(socket.AF_UNIX)
s.connect(sock_path)
f = s.makefile("rw")

def cmd(c, **args):
    f.write(json.dumps({"execute": c, "arguments": args} if args else {"execute": c}) + "\n")
    f.flush()
    while True:
        r = json.loads(f.readline())
        if "return" in r or "error" in r:
            return r

def mouse(x, y):
    cmd("input-send-event", events=[{"type": "abs", "data": {"axis": "x", "value": x}},
                                    {"type": "abs", "data": {"axis": "y", "value": y}}])

def png_size(path):
    with open(path, "rb") as p:
        head = p.read(24)
    return struct.unpack(">II", head[16:24])

def inactive(path):
    # QEMU draws a black frame with one line of text when the guest has
    # switched its output off. Tell it apart by the share of non-black pixels
    # being tiny; cheap enough to check from the raw IDAT stream.
    with open(path, "rb") as p:
        data = p.read()
    i, idat = 8, b""
    while i < len(data):
        n, kind = struct.unpack(">I4s", data[i:i + 8])
        if kind == b"IDAT":
            idat += data[i + 8:i + 8 + n]
        i += 12 + n
    raw = zlib.decompress(idat)
    return raw.count(0) > len(raw) * 0.99

f.readline()  # greeting
cmd("qmp_capabilities")
mouse(16000, 16000); time.sleep(0.2); mouse(16100, 16000)

frames = 0
try:
    while True:
        r = cmd("screendump", filename=tmp_png, format="png")
        if "error" in r:
            sys.exit(r["error"]["desc"])
        w, h = png_size(tmp_png)
        active = not inactive(tmp_png)
        os.replace(tmp_png, png)
        with open(meta + ".tmp", "w") as m:
            json.dump({"name": name, "time": time.time(), "width": w, "height": h, "active": active}, m)
        os.replace(meta + ".tmp", meta)
        frames += 1
        if frames == 1 or frames % 60 == 0:
            print(f"   frame {frames}: {w}x{h}{'' if active else ' (display output is off)'}", flush=True)
        time.sleep(interval)
except KeyboardInterrupt:
    pass
EOF
