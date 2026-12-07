#!/usr/bin/env python3
"""Time how long the stand takes to show a window, a folder or a menu.

    tools/vm/timing.py NAME [--style FAMILY/VARIANT/MODE ...] [--action ID ...]
                             [--runs 10] [--frames DIR] [--out FILE]

For every style the tool plays four actions, `--runs` times each:

  explorer-open    Win+E on the empty desktop    -> the explorer window is drawn
  explorer-folder  a double click on a folder     -> the address bar names it
  explorer-menu    a right click on a file        -> its menu is drawn
  desktop-menu     a right click on the desktop   -> the menu is drawn

It measures what PERF-006 asks for (docs/experience/spec/01-foundations.md):
the time from the input to the first frame that shows the result, taken over a
series of QMP screendumps (QEMU writes raw PPM, 130+ a second at 1366x768) and
compared, inside a region of interest, with the frame taken just before the
action. A small change (the pointer, a selection highlight) is below the
threshold; the region of each action keeps out what is not the result:
a folder's navigation is timed on the address bar, a menu's opening on the
strip of screen where the menu appears, right of the clicked icon.

It prints a table of the median and the worst run per action and style and
writes the same numbers to research/vm/NAME/timing.json, which is not in git.
Nothing here changes the VM: it kills and starts the explorer and clicks.

Win+E: on the stand (neon, Plasma 6.8.4) pressing Meta+E opens nothing - the
action is registered as org.kde.dolphin.desktop/_launch and bound to Meta+E,
but no component holds the key, and Ctrl+Shift+Esc behaves the same (T25's
report). So this action calls that action through kglobalaccel, which is the
same launch with the key press missing.

QMP serves one client at a time, so do not run this next to scenes.py.
"""
import argparse
import json
import os
import statistics
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.realpath(__file__))
sys.path.insert(0, HERE)
from qmp import QMP  # noqa: E402
import scenes  # noqa: E402

SHM = "/dev/shm"


# ---------- frames ----------

class Frame:
    """One screendump: its pixels without the PPM header, and the moment it
    was in hand (QEMU has finished writing it, i.e. the capture is at most one
    frame earlier: an upper bound, never a flattering one)."""

    def __init__(self, data, w, h, at):
        self.data, self.w, self.h, self.at = data, w, h, at


def shot(q, path, w):
    """Take a screendump into `path` and return the frame."""
    if os.path.exists(path):
        os.unlink(path)
    q.cmd("screendump", filename=path, format="ppm")
    at = time.perf_counter()
    with open(path, "rb") as f:
        raw = f.read()
    start = raw.index(b"\n255\n") + 5
    h = (len(raw) - start) // (w * 3)
    return Frame(raw[start:], w, h, at)


def changed(a, b, region):
    """Bytes that differ between two frames inside a region (x, y, w, h)."""
    x, y, rw, rh = region
    stride = a.w * 3
    total = 0
    for row in range(y, y + rh):
        o = row * stride + x * 3
        sa, sb = a.data[o:o + rw * 3], b.data[o:o + rw * 3]
        if sa != sb:
            total += (int.from_bytes(sa, "big") ^ int.from_bytes(sb, "big")).bit_count() // 8
    return total


def stable(q, path, w, region, gap=0.02, tries=40):
    """A frame the screen holds still on: two in a row that are identical."""
    prev = shot(q, path, w)
    for _ in range(tries):
        time.sleep(gap)
        cur = shot(q, path, w)
        if changed(prev, cur, region) == 0:
            return cur
        prev = cur
    return prev


# ---------- preparation ----------
# The screen and the panel, read once: the scenes' reset() clicks the desktop.

def prepare_open(q, scr):
    """An empty desktop and no explorer: Meta+E starts it from nothing."""
    scenes.ssh(VM, "pkill -x dolphin", check=False)
    scenes.reset(q, scr)
    time.sleep(0.8)
    q.move(scr[0] * 2 // 3, scr[1] // 3, scr)


def open_explorer(name, folder="~/Documents"):
    """A fresh, maximized explorer window on one folder.

    Maximized because the icons then start at the same place whatever style
    the window is drawn in; the window's own size is remembered between runs
    otherwise.
    """
    scenes.ssh(name, "pkill -x dolphin; sleep 0.6; "
                     f"(setsid dolphin --new-window {folder} >/dev/null 2>&1 &)", check=False)
    for _ in range(40):
        time.sleep(0.25)
        if "dolphin" in scenes.ssh(name, "pgrep -x dolphin", check=False):
            break
    time.sleep(2.5)
    scenes.set_dolphin_maximized(name)
    time.sleep(1.5)


def icons(frame, band, x_from):
    """Centre x of every icon in the row at `band` (y), as the picture shows it.

    The view's own background is taken from the empty right end of the band;
    a column whose pixels differ from it in more than a few rows is an icon.
    """
    stride = frame.w * 3
    bg = frame.data[(band[0] * frame.w + frame.w - 40) * 3:
                    (band[0] * frame.w + frame.w - 40) * 3 + 3]
    hits, run = [], None
    for x in range(x_from, frame.w - 30):
        n = 0
        for y in band:
            o = (y * frame.w + x) * 3
            px = frame.data[o:o + 3]
            if sum(abs(px[i] - bg[i]) for i in range(3)) > 40:
                n += 1
        busy = n >= 3
        if busy and run is None:
            run = x
        elif not busy and run is not None:
            if x - run >= 12:
                hits.append((run + x) // 2)
            run = None
    if run is not None:
        hits.append((run + frame.w - 30) // 2)
    return hits


# ---------- the actions ----------
# Each: how to get ready, what the input is, the screen region the result
# shows in, how much of a change counts as the result, and when to give up.
# Coordinates are for the stand's 1366x768 with the panel at the bottom.

# What Win+E does when kglobalaccel's key grab works: the "services" action of
# org.kde.dolphin.desktop. On the stand a Meta+E press does nothing (the action
# is registered and bound to Meta+E but no component holds the key, seen on
# Plasma 6.8.4), so the tool calls the action itself - the same launch, the
# key press missing. busctl rather than qdbus6: no Qt startup in the number.
LAUNCH_EXPLORER = ("busctl --user call org.kde.kglobalaccel "
                   "/component/org_kde_dolphin_desktop "
                   "org.kde.kglobalaccel.Component invokeShortcut s _launch")


class Trigger:
    """One line on an already open connection runs one command in the VM.

    A fresh ssh per run costs ~100 ms, most of the number being measured; this
    keeps one connection open and the in-VM shell runs the line it reads
    (about 10 ms for busctl and the bus round trip).
    """

    def __init__(self, name):
        self.p = subprocess.Popen([os.path.join(HERE, "ssh.sh"), name,
                                   "while IFS= read -r l; do eval \"$l\" || echo ERR; echo .; done"],
                                  stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                  text=True, bufsize=1)
        time.sleep(1.0)

    def __call__(self, command):
        self.p.stdin.write(command + "\n")
        self.p.stdin.flush()

    def close(self):
        try:
            self.p.stdin.close()
        finally:
            self.p.wait(timeout=10)

def act_explorer_open(q, scr, trigger):
    prepare_open(q, scr)
    return dict(
        region=(0, 0, scr[0], scr[1] - 40),
        min_changed=20000,
        move=(scr[0] * 2 // 3, scr[1] // 3),
        # Win+E would be the key press; it is the same kglobalaccel action
        # (org.kde.dolphin.desktop, "_launch"), see `trigger()` below.
        do=lambda: trigger(LAUNCH_EXPLORER),
        timeout=10.0,
        what="Win+E (kglobalaccel's explorer launch)")


def _folder_window(q, scr):
    open_explorer(VM, "~/Documents")
    q.move(scr[0] * 2 // 3, scr[1] // 3, scr)
    time.sleep(0.4)
    probe = shot(q, TMP, scr[0])
    centres = icons(probe, band=range(96, 126), x_from=200)
    if not centres:
        sys.exit("timing: no icons in the explorer's view - is it maximized on ~/Documents?")
    return centres


def act_explorer_folder(q, scr, trigger):
    centres = _folder_window(q, scr)
    x, y = centres[0], 110
    # The address bar is what changes once the folder is open: the click's own
    # selection highlight is below it, the icons are below it as well.
    return dict(
        region=(200, 40, 600, 30),
        min_changed=300,
        move=(x, y),
        do=lambda: double_click(q, x, y, scr),
        timeout=5.0,
        what=f"double click on the first folder at ({x}, {y})")


def act_explorer_menu(q, scr, trigger):
    centres = _folder_window(q, scr)
    x, y = centres[2], 110  # the third item of ~/Documents is a file
    # Right of the clicked icon: the menu opens there, the selection highlight
    # the click makes does not reach.
    return dict(
        region=(x + 80, y + 10, 320, 400),
        min_changed=3000,
        move=(x, y),
        do=lambda: q.click(x, y, scr, button="right"),
        timeout=5.0,
        what=f"right click on the file at ({x}, {y})")


def act_desktop_menu(q, scr, trigger):
    prepare_open(q, scr)
    x, y = 900, 400
    return dict(
        region=(x, y, 400, 330),
        min_changed=3000,
        move=(x, y),
        do=lambda: q.click(x, y, scr, button="right"),
        timeout=5.0,
        what=f"right click on the desktop at ({x}, {y})")


def double_click(q, x, y, scr, gap=0.08):
    q.click(x, y, scr)
    time.sleep(gap)
    q.click(x, y, scr)


ACTIONS = {
    "explorer-open": act_explorer_open,
    "explorer-folder": act_explorer_folder,
    "explorer-menu": act_explorer_menu,
    "desktop-menu": act_desktop_menu,
}


# ---------- one run ----------

def one_run(q, scr, act, tmp, frames=None):
    """One measurement: a still screen, the input, then frames until the result
    is drawn and the screen holds still again."""
    q.move(*act["move"], scr)
    time.sleep(0.25)
    before = stable(q, tmp, scr[0], act["region"])
    t0 = time.perf_counter()
    act["do"]()
    first, settled, prev, frames_n, frames_before = None, None, before, 0, 0
    while True:
        frame = shot(q, tmp, scr[0])
        frames_n += 1
        t = frame.at - t0
        if first is None and changed(before, frame, act["region"]) >= act["min_changed"]:
            first = t
            if frames is not None:
                before.save_png(frames + "-before.png")
                frame.save_png(frames + "-first.png")
        elif first is not None and changed(prev, frame, act["region"]) == 0:
            # The screen has stopped changing: the result is drawn whole.
            settled = t
            break
        if first is None:
            frames_before += 1
        prev = frame
        if t > act["timeout"]:
            break
    if first is None:
        raise RuntimeError(f"nothing appeared within {act['timeout']} s ({act['what']})")
    last = frame.at - t0
    # Frames per second while the screen was still: after the result the run
    # stops at once, and the rate over it would flatter the series.
    fps = frames_before / first if frames_before else 0
    return {"first": first, "settled": settled if settled is not None else last,
            "frames": frames_n, "fps": fps}


def save_png(self, path):
    """The frame as a PNG, for the report (the raw PPM is not handy to look at)."""
    from PIL import Image
    Image.frombytes("RGB", (self.w, self.h), self.data).save(path)


Frame.save_png = save_png


# ---------- the table ----------

def report(results, runs):
    lines = []
    for action in ACTIONS:
        lines.append(f"\n### {action}\n")
        lines.append("| Стиль | Медиана, мс | Худший, мс | Все, мс | Кадров/с |")
        lines.append("|---|---|---|---|---|")
        for sid, acts in results.items():
            r = acts.get(action)
            if not r:
                continue
            ms = sorted(round(v * 1000) for v in r["first"])
            lines.append(f"| {sid} | {round(statistics.median(ms))} | {max(ms)} | "
                         f"{', '.join(str(m) for m in ms)} | {round(statistics.median(r['fps']))} |")
    return "\n".join(lines)


VM = None
TMP = os.path.join(SHM, "atp-timing.ppm")


def main():
    global VM, TMP
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("name")
    ap.add_argument("--style", action="append", help="FAMILY/VARIANT/MODE, e.g. 7/aero/light; repeatable")
    ap.add_argument("--action", action="append", choices=list(ACTIONS), help="repeatable; default: all")
    ap.add_argument("--runs", type=int, default=10, help="measurements per action and style (default 10)")
    ap.add_argument("--frames", help="folder for one before/first pair per action and style")
    ap.add_argument("--out", help="JSON to write (default research/vm/NAME/timing.json)")
    a = ap.parse_args()
    VM = a.name
    scenes.VM["name"] = a.name

    installed, active = scenes.styles_installed(a.name)
    if a.style:
        want = []
        for spec in a.style:
            f, v, m = (spec.split("/") + ["", ""])[:3]
            s = next((x for x in installed if x["family"] == f and (not v or x["variant"] == v)), None)
            if not s:
                sys.exit(f"style {spec} is not installed in {a.name}")
            want.append({**s, "mode": m or s["mode"]})
    else:
        want = installed
    actions = a.action or list(ACTIONS)

    out = a.out or os.path.join(scenes.REPO, "research", "vm", a.name, "timing.json")
    try:
        with open(out) as f:
            results = json.load(f).get("styles", {})
    except (OSError, ValueError):
        results = {}

    if a.frames:
        os.makedirs(a.frames, exist_ok=True)

    trigger = Trigger(a.name)
    try:
        for s in want:
            sid = f"{s['family']}-{s['variant']}-{s['mode']}"
            scenes.apply(a.name, s)
            entry = results.setdefault(sid, {})
            for action in actions:
                runs = []
                for run in range(a.runs):
                    with QMP(a.name) as q:
                        scr = (1366, 768)
                        act = ACTIONS[action](q, scr, trigger)
                        frames = None
                        if a.frames and run == 0:
                            frames = os.path.join(a.frames, f"{sid}-{action}")
                        r = one_run(q, scr, act, TMP, frames)
                    runs.append(r)
                    print(f"   {sid} {action} {run + 1}/{a.runs}: "
                          f"{round(r['first'] * 1000)} ms", flush=True)
                entry[action] = {
                    "what": act["what"],
                    "first": [r["first"] for r in runs],
                    "settled": [r["settled"] for r in runs],
                    "fps": [r["fps"] for r in runs],
                }
                with open(out + ".tmp", "w") as f:
                    json.dump({"vm": a.name, "runs": a.runs, "styles": results},
                              f, ensure_ascii=False, indent=1)
                os.replace(out + ".tmp", out)
    finally:
        trigger.close()
        if active:
            scenes.apply(a.name, active)
    print(report(results, a.runs))
    print(f"\n== {out}")


if __name__ == "__main__":
    main()
