#!/bin/bash
# Refresh the stand's VM screenshots and serve them, in one command.
#
#   tools/vm/gallery.sh [VM] [--style FAMILY/VARIANT/MODE ...] [--scene ID ...]
#
# What it does:
#   1. starts the VM if it is not running (headless) and waits for ssh;
#   2. shoots every scene for every installed style (or the ones given), with
#      tools/vm/scenes.py, which also rewrites research/vm/VM/scenes.json;
#   3. starts the local web server for research/ if it is not already there.
#
# Then open the printed URL. Ctrl+Shift+R in the browser: the page's images are
# cached by the browser, the manifest is not.
#
# To keep the screenshots fresh on a schedule:
#   tools/vm/gallery.sh --timer 30        # every 30 minutes, systemd --user
#   systemctl --user list-timers 'aerothemeplasma-gallery*'
#   tools/vm/gallery.sh --timer 0         # remove the timer
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/../.." && pwd)
PORT=${GALLERY_PORT:-8765}

NAME=""
TIMER=""
ARGS=()
while [[ $# -gt 0 ]]; do
    case $1 in
        --timer) TIMER=${2:?minutes}; shift 2 ;;
        --style|--scene) ARGS+=("$1" "${2:?}"); shift 2 ;;
        -h|--help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) NAME=$1; shift ;;
    esac
done
NAME=${NAME:-kubuntu-26.04}

if [[ -n $TIMER ]]; then
    unit=$HOME/.config/systemd/user/aerothemeplasma-gallery
    mkdir -p "$(dirname "$unit")"
    systemctl --user stop aerothemeplasma-gallery.timer 2>/dev/null || true
    if [[ $TIMER == 0 ]]; then
        rm -f "$unit.service" "$unit.timer"
        systemctl --user daemon-reload
        echo "timer removed"
        exit 0
    fi
    cat > "$unit.service" <<EOF
[Unit]
Description=Refresh the AeroThemePlasma stand screenshots ($NAME)

[Service]
Type=oneshot
ExecStart=$HERE/gallery.sh $NAME
EOF
    cat > "$unit.timer" <<EOF
[Unit]
Description=Refresh the AeroThemePlasma stand screenshots every $TIMER minutes

[Timer]
OnBootSec=5min
OnUnitActiveSec=$TIMER
Persistent=false

[Install]
WantedBy=timers.target
EOF
    systemctl --user daemon-reload
    systemctl --user enable --now aerothemeplasma-gallery.timer
    echo "timer: every $TIMER min (systemctl --user list-timers 'aerothemeplasma-gallery*')"
    exit 0
fi

# 1. The VM has to answer over ssh; start it headless if it does not.
if ! "$HERE/ssh.sh" "$NAME" true >/dev/null 2>&1; then
    echo "== starting $NAME"
    setsid -f "$HERE/run.sh" "$NAME" --headless >/dev/null 2>&1
    for _ in $(seq 1 60); do
        sleep 2
        "$HERE/ssh.sh" "$NAME" true >/dev/null 2>&1 && break
    done
    "$HERE/ssh.sh" "$NAME" true >/dev/null 2>&1 || { echo "VM $NAME did not come up" >&2; exit 1; }
fi

# 2. The scenes. A style change reloads Plasma, so give it a moment between.
echo "== shooting $NAME"
python3 "$HERE/scenes.py" "$NAME" "${ARGS[@]}"

# 3. Serve research/ so the stand page can read the shots.
if curl -sf -o /dev/null "http://127.0.0.1:$PORT/vm.html"; then
    echo "== server already on $PORT"
else
    echo "== starting the web server on $PORT"
    setsid -f python3 -m http.server "$PORT" --directory "$REPO/research" >/dev/null 2>&1
    sleep 1
fi

echo
echo "http://127.0.0.1:$PORT/vm.html"
echo "reload with Ctrl+Shift+R to see the new shots"
