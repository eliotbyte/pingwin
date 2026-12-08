#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Frames of a window animation on the stand (T50), beside the Windows reference.

    tools/vm/winanim.py neon-6.8b --style 11 --action all --sheet
    tools/vm/winanim.py neon-6.8b --style xp --action minimize --action restore

For every action the tool opens a window on the stand, plans a set of moments,
takes one frame at each (each frame is a process of its own: KWin answers a
second request from one process with the picture it took first - AGENTS.md),
and pulls the trigger once, at the first moment, with a KWin script. The ms of
every frame are counted from the trigger.

    action      what is filmed
    minimize    the window's own minimize (KWin scripting: minimized = true)
    restore     it coming back
    maximize    it maximized (setMaximize(true, true))
    unmaximize  and back to its own size
    open        a window appearing (kdialog, launched right before the frames)
    close       a window going away (closeWindow())

Frames go to `~/VMs/<VM>-shots/t50/<style>/<action>/` (one run, NNN.png and
frames.json), the sheet to `research/vm/<VM>/t50/<style>-<action>.png`: a row
of the stand's frames under the matching row of the Windows reference
(`~/VMs/win11-files/anim/<action>/`, T48) for styles 10 and 11, and the stand's
row alone for XP and 7, which have no reference VM.
"""

import argparse
import glob
import json
import os
import shlex
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.realpath(__file__))
sys.path.insert(0, HERE)
import scenes  # noqa: E402
from animref import font  # noqa: E402
from PIL import Image, ImageDraw, ImageFont  # noqa: E402

REPO = os.path.realpath(os.path.join(HERE, "..", ".."))
VM_ROOT = os.path.expanduser(os.environ.get("VM_ROOT", "~/VMs"))
GUEST_DIR = "/tmp/t50-winanim"
GUEST_SCRIPT = os.path.join(HERE, "winanim_guest.py")

# The moments of each action, in ms from the trigger. A minimize animation is
# 150-250 ms long, so the frames come every 30 ms; opening and closing a window
# take longer and are sampled more coarsely.
TIMES = {
    "minimize": "-100,0,30,60,90,120,150,180,210,240,270,300,340,400,500,650",
    "restore": "-100,0,30,60,90,120,150,180,210,240,270,300,340,400,500,650",
    "maximize": "-100,0,30,60,90,120,150,180,210,240,270,300,340,400,500,650",
    "unmaximize": "-100,0,30,60,90,120,150,180,210,240,270,300,340,400,500,650",
    # A program takes anything from 50 to 600 ms to put its window up, and
    # that time is not the same twice: the frames are dense from the start and
    # the still ones before and after the animation are dropped afterwards.
    "open": ",".join(str(t) for t in range(-50, 800, 25)),
    "close": "-100,0,30,60,90,120,150,180,210,240,270,300,340,400,500,650",
}

# The trigger of each action: a KWin script, `w` being the window.
TRIGGERS = {
    "minimize": "w.minimized = true;",
    "restore": "w.minimized = false;",
    "maximize": "w.setMaximize(true, true);",
    "unmaximize": "w.setMaximize(false, false);",
    "close": "w.closeWindow();",
    "open": None,  # a program that is started instead
}

# The reference action of T48 that films the same moment.
# The label T48's frames carry while the action itself runs.
REFERENCE_LABEL = {
    "minimize": ("minimizing",),
    "restore": ("restoring",),
    "maximize": ("maximizing", "restoring"),
    "unmaximize": ("restoring", "maximizing"),
    "open": ("opening", "enter"),
    "close": ("closing",),
}

REFERENCE = {
    "minimize": "win-minimize",
    "restore": "win-restore",
    "maximize": "win-maximize",
    "unmaximize": "win-maximize",
    "open": "win-open",
    "close": "win-close",
}


def ssh(name, script, check=True):
    r = subprocess.run([os.path.join(HERE, "ssh.sh"), name, scenes.SESSION_ENV + script],
                       capture_output=True, text=True)
    if check and r.returncode:
        sys.exit(f"ssh {name}: {script}\n{r.stdout}{r.stderr}")
    return r.stdout


# ---------- the window under the animation ----------

FIND_DOLPHIN = """
const ws = workspace.windowList ? workspace.windowList() : workspace.clientList();
const w = ws.find(w => String(w.resourceClass).toLowerCase().includes("dolphin"));
if (!w) { print("ATP-NOWINDOW"); } else { print("ATP-GEO " + w.frameGeometry.x + " " + w.frameGeometry.y + " "
    + w.frameGeometry.width + " " + w.frameGeometry.height + " min=" + w.minimized
    + " max=" + w.maximizeMode); }
"""


def run_kwin_script(name, script, tag, tries=20):
    """Run a KWin script and return the last line it printed with `tag`."""
    path = f"{GUEST_DIR}/script.js"
    ssh(name, f"mkdir -p {GUEST_DIR}; printf '%s\\n' {shlex.quote(script)} > {path}; "
              f"qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript {path} >/dev/null; "
              f"qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start")
    for _ in range(tries):
        time.sleep(0.15)
        out = ssh(name, f'journalctl --user -o cat --since "-10s" 2>/dev/null | grep {shlex.quote(tag)} | tail -1',
                  check=False)
        if out.strip():
            return out.strip()
    return ""


def open_window(name):
    """A Dolphin window in the home folder, not maximized, as the scene's own."""
    ssh(name, "pkill -x dolphin || true; mkdir -p /tmp/t50-dolphin; "
              "(setsid -f dolphin --new-window ~ >/dev/null 2>&1 &)", check=False)
    time.sleep(4.0)
    run_kwin_script(name, "const ws = workspace.windowList ? workspace.windowList() : workspace.clientList();"
                          "const w = ws.find(w => String(w.resourceClass).toLowerCase().includes('dolphin'));"
                          "if (w) { w.setMaximize(false, false); w.minimized = false; }", "ATP-")
    time.sleep(0.8)
    geo = run_kwin_script(name, FIND_DOLPHIN, "ATP-GEO")
    if "ATP-GEO" not in geo:
        sys.exit(f"no Dolphin window on {name}")
    parts = geo.split()
    return tuple(int(v) for v in parts[1:5])


DOLPHIN_JS = ("const ws = workspace.windowList ? workspace.windowList() : workspace.clientList();"
              "const w = ws.find(w => String(w.resourceClass).toLowerCase().includes('dolphin'));"
              "if (w) { %s }")


def window_state(name, state):
    """Put the window in the state an action starts from."""
    if state == "minimized":
        what = "w.setMaximize(false, false); w.minimized = true;"
    elif state == "maximized":
        what = "w.minimized = false; w.setMaximize(true, true);"
    else:
        what = "w.minimized = false; w.setMaximize(false, false);"
    run_kwin_script(name, DOLPHIN_JS % what, "ATP-")
    time.sleep(1.0)


# The state each action starts from: a restore only animates a window that is
# already in the taskbar, an unmaximize only one that is maximized.
FROM = {
    "minimize": "visible",
    "restore": "minimized",
    "maximize": "visible",
    "unmaximize": "maximized",
    "close": "visible",
    "open": None,
}


# ---------- the frames ----------

def film(name, style, action, geo, times=None, tag=""):
    outdir = os.path.join(VM_ROOT, f"{name}-shots", "t50", style, action + (f"-{tag}" if tag else ""))
    os.makedirs(outdir, exist_ok=True)
    for old in glob.glob(os.path.join(outdir, "*.png")):
        os.remove(old)
    ssh(name, f"rm -rf {GUEST_DIR}/frames; mkdir -p {GUEST_DIR}/frames")

    # "open-probe" films the same action, only with a coarser grid.
    trigger = TRIGGERS[action.replace("-probe", "")]
    trigger_arg = ""
    launch = ""
    if trigger is None:
        # A window that comes up on its own: the program is the trigger, and it
        # starts at moment 0, not before the frames are ready.
        launch = ("--run " + shlex.quote("kdialog --title 'Открытие окна' --msgbox "
                                         "'AeroShell: анимация появления окна'"))
    else:
        script = ("const ws = workspace.windowList ? workspace.windowList() : workspace.clientList();"
                  "const w = ws.find(w => String(w.resourceClass).toLowerCase().includes('dolphin'));"
                  f"if (w) {{ {trigger} }}")
        trigger_arg = f"--trigger {GUEST_DIR}/trigger.js"
        ssh(name, f"printf '%s\\n' {shlex.quote(script)} > {GUEST_DIR}/trigger.js")

    started = time.monotonic()
    out = ssh(name, f"cd {GUEST_DIR} && python3 {GUEST_DIR}/winanim_guest.py film "
                    f"--outdir {GUEST_DIR}/frames {trigger_arg} {launch} --times='{times or TIMES[action]}' "
                    f"--lead 900 > {GUEST_DIR}/frames.json")
    elapsed = time.monotonic() - started
    data = json.loads(ssh(name, f"cat {GUEST_DIR}/frames.json"))
    raw = []
    for index, frame in enumerate(data["frames"]):
        local = os.path.join(outdir, "%03d.png" % (index + 1))
        blob = subprocess.run([os.path.join(HERE, "ssh.sh"), name, f"cat {frame['file']}"],
                              capture_output=True, check=True).stdout
        image = Image.frombuffer("RGBA", (frame["width"], frame["height"]), blob,
                                 "raw", "RGBA", frame["stride"], 1).convert("RGB")
        image.save(local)
        raw.append({"ms": frame["ms"], "file": os.path.basename(local)})
    frames = stills_removed(raw, outdir)
    with open(os.path.join(outdir, "frames.json"), "w") as f:
        json.dump({"vm": name, "style": style, "action": action,
                   "window": geo, "frames": frames}, f, indent=1)
    print(f"{style} {action}: {len(frames)} of {len(raw)} frames differ, "
          f"{elapsed:.1f}s -> {outdir}", flush=True)
    return frames


def frame_signature(path):
    """A coarse grey thumbnail: enough to say "this frame changed" cheaply."""
    im = Image.open(path).convert("L").resize((128, 72))
    return im.tobytes()


def appearance_ms(frames, outdir):
    """The moment a window first shows: the first frame that is not the one
    before the program was started."""
    prev = None
    for frame in frames:
        sig = frame_signature(os.path.join(outdir, frame["file"]))
        if prev is not None:
            changed = sum(abs(a - b) for a, b in zip(sig, prev)) / len(sig)
            if changed > 2.0:
                return frame["ms"]
        prev = sig
    return frames[len(frames) // 2]["ms"]


def stills_removed(frames, outdir):
    """Drop the frames in which nothing moved, keeping the one before the
    animation and the one after it - a program needs a moment to put its
    window up, and the frames before that are all the same desktop."""
    if not frames:
        return frames
    kept = [frames[0]]
    previous = frame_signature(os.path.join(outdir, frames[0]["file"]))
    for frame in frames[1:]:
        current = frame_signature(os.path.join(outdir, frame["file"]))
        changed = sum(abs(a - b) for a, b in zip(current, previous)) / len(current)
        if changed > 0.5:
            kept.append(frame)
            previous = current
    # ... and the frame after the last change, so the row ends on the result.
    if len(kept) < len(frames):
        kept.append(frames[len(frames) - 1])
    return kept


# ---------- the sheet ----------

def load_reference(action, style):
    """The reference frames of the same action, if this style has a VM."""
    vm = {"10": "win10", "11": "win11"}.get(style)
    if not vm:
        return []
    base = os.path.join(VM_ROOT, f"{vm}-files", "anim", REFERENCE[action])
    runs = sorted(glob.glob(os.path.join(base, "*", "frames.json")))
    if not runs:
        return []
    data = json.load(open(runs[0]))
    # The reference dumps every changed frame of one long take (the menu, the
    # click, the animation): keep the frames of the animation itself, with the
    # still frame before it as the starting point.
    wanted = REFERENCE_LABEL.get(action, [])
    frames = []
    for frame in data["frames"]:
        path = os.path.join(os.path.dirname(runs[0]), frame["file"])
        if os.path.exists(path):
            frames.append((frame["ms"], frame.get("label", ""), path))
    for index, (_, label, _) in enumerate(frames):
        if label in wanted:
            start = max(0, index - 1)
            return frames[start:]
    return []


def sheet(rows, out, title, tile=330):
    """Rows of frames: [(name, [(ms, label, path), ...], (x0, y0, x1, y1)), ...].

    Every row has its name over it and its own box (the stand's window and
    taskbar, the reference's desk); all tiles get the same width, and each
    frame carries its millisecond under it.
    """
    cols = 6
    limit = 18
    prepared = []
    for name, frames, box in rows:
        pick = frames if len(frames) <= limit else [
            frames[round(i * (len(frames) - 1) / (limit - 1))] for i in range(limit)]
        prepared.append((name, pick, box))
    k = tile / max(box[2] - box[0] for _, _, box in prepared)
    th = round(max(box[3] - box[1] for _, _, box in prepared) * k)
    label_h = 26
    row_h = 22
    head_h = 30
    image = Image.new("RGB", (cols * (tile + 6) + 6,
                              head_h + sum(row_h + ((len(f) + cols - 1) // cols) * (th + label_h)
                                           for _, f, _ in prepared)), "#dedede")
    draw = ImageDraw.Draw(image)
    draw.text((8, 6), title, fill="#111111", font=font(18))
    f = font(14)
    bold = font(15)
    y = head_h
    for name, frames, box in prepared:
        draw.text((8, y + 2), name, fill="#111111", font=bold)
        y += row_h
        for i, (ms, label, path) in enumerate(frames):
            x = 6 + (i % cols) * (tile + 6)
            yy = y + (i // cols) * (th + label_h)
            im = Image.open(path).convert("RGB").crop(box)
            im = im.resize((round(im.size[0] * k), round(im.size[1] * k)), Image.LANCZOS)
            image.paste(im, (x, yy))
            draw.rectangle((x, yy, x + im.size[0] - 1, yy + im.size[1] - 1), outline="#888888")
            text = f"{ms:.0f} ms" + (f"  {label}" if label else "")
            draw.text((x + 3, yy + im.size[1] + 4), text, fill="#111111", font=f)
        y += ((len(frames) + cols - 1) // cols) * (th + label_h)
    image.save(out)
    print("sheet", out, flush=True)


def stand_crop(path, geo):
    """The stand's frame cut to the window and the taskbar under it."""
    width, height = Image.open(path).size
    x, y, w, h = geo
    return (max(0, x - 30), max(0, y - 30), min(width, x + w + 30), height)


def full_crop(path):
    """The whole frame: a window that grows or appears is not inside its old box."""
    width, height = Image.open(path).size
    return (0, 0, width, height)


def reference_crop(path):
    """The reference's frame cut to the desk and the taskbar."""
    width, height = Image.open(path).size
    return (0, height // 3, width, height)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("vm", nargs="?", default="neon-6.8b")
    ap.add_argument("--style", action="append", default=[],
                    help="style family (xp, 7, 10, 11) or family/variant/mode")
    ap.add_argument("--action", action="append", default=[])
    ap.add_argument("--sheet", action="store_true")
    ap.add_argument("--tag", default="",
                    help="a name the frames and the sheet carry, e.g. anims-off: the stand with "
                         "the \"Animation effects\" switch off, beside the same action with it on")
    ap.add_argument("--times", default="",
                    help="the moments of the frames in ms, comma separated, instead of the "
                         "action's own grid - a lighter grid leaves the compositor enough time "
                         "to paint a short animation (T55)")
    a = ap.parse_args()

    styles = a.style or ["xp", "7", "10", "11"]
    actions = list(TIMES) if (not a.action or "all" in a.action) else a.action
    research = os.path.join(REPO, "research", "vm", a.vm, "t50")
    os.makedirs(research, exist_ok=True)
    ssh(a.vm, f"mkdir -p {GUEST_DIR}; pkill -x kdialog || true")
    subprocess.run([os.path.join(HERE, "ssh.sh"), a.vm, f"cat > {GUEST_DIR}/winanim_guest.py"],
                   input=open(GUEST_SCRIPT, "rb").read(), check=True)

    for style in styles:
        family, _, rest = style.partition("/")
        variant, _, mode = rest.partition("/")
        variant = variant or {"xp": "blue", "7": "aero"}.get(family, "default")
        mode = mode or "light"
        scenes.apply(a.vm, {"family": family, "variant": variant, "mode": mode})
        geo = open_window(a.vm)
        print(f"window at {geo}")
        for action in actions:
            # Nothing of a previous run may be on the desk in the frames.
            ssh(a.vm, "pkill -x kdialog || true", check=False)
            if action == "open":
                # Nothing but the desktop behind the window that appears.
                window_state(a.vm, "visible")
                ssh(a.vm, "pkill -x dolphin || true", check=False)
                time.sleep(0.8)
            elif FROM[action]:
                window_state(a.vm, FROM[action])
            frames = film(a.vm, family, action, geo, times=a.times or None, tag=a.tag)
            if action in ("close", "open"):
                open_window(a.vm)
            elif FROM[action]:
                window_state(a.vm, "visible")
            if a.sheet:
                our = [(f["ms"], "", os.path.join(VM_ROOT, f"{a.vm}-shots", "t50", family,
                                                 action + (f"-{a.tag}" if a.tag else ""),
                                                 f["file"])) for f in frames]
                rows = []
                if our:
                    box = (stand_crop(our[0][2], geo) if action in ("minimize", "restore")
                           else full_crop(our[0][2]))
                    rows.append((f"{a.vm} {style} {action}", our, box))
                ref = load_reference(action, family)
                if ref:
                    rows.append((f"Windows {action}", ref, reference_crop(ref[0][2])))
                name = f"{family}-{action}" + (f"-{a.tag}" if a.tag else "")
                sheet(rows, os.path.join(research, name + ".png"),
                      f"T50  {a.vm}  {style}  {action}" + (f"  ({a.tag})" if a.tag else ""))


if __name__ == "__main__":
    main()
