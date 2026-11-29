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
#
# It connects to QMP once per frame, so tools/vm/scenes.py can run meanwhile.
set -euo pipefail

NAME=${1:?name}
INTERVAL=${2:-1}
VM_ROOT=${VM_ROOT:-$HOME/VMs}
DIR=$VM_ROOT/$NAME
HERE=$(realpath "$(dirname "$0")")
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
exec python3 - "$HERE" "$OUT" "$NAME" "$INTERVAL" <<'PY'
import json, os, sys, time
sys.path.insert(0, sys.argv[1])
from qmp import QMP, png_size, output_off

out, name, interval = sys.argv[2], sys.argv[3], float(sys.argv[4])
png, meta = os.path.join(out, name + ".png"), os.path.join(out, name + ".json")
tmp = os.path.join(out, "." + name + ".tmp.png")

with QMP(name) as q:  # wake a screen that is already off
    q.cmd("input-send-event", events=[{"type": "rel", "data": {"axis": "x", "value": 1}}])

frames = 0
try:
    while True:
        with QMP(name) as q:
            q.screendump(tmp)
        w, h = png_size(tmp)
        active = not output_off(tmp)
        os.replace(tmp, png)
        with open(meta + ".tmp", "w") as m:
            json.dump({"name": name, "time": time.time(), "width": w, "height": h, "active": active}, m)
        os.replace(meta + ".tmp", meta)
        frames += 1
        if frames == 1 or frames % 60 == 0:
            print(f"   frame {frames}: {w}x{h}{'' if active else ' (display output is off)'}", flush=True)
        time.sleep(interval)
except KeyboardInterrupt:
    pass
PY
