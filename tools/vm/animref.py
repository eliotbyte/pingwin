#!/usr/bin/env python3
"""Frame series of the reference Windows VMs: how the taskbar and the windows
move (T48).

    tools/vm/animref.py win11 --action start-press --repeat 3
    tools/vm/animref.py win11 --action list
    tools/vm/animref.py win10 --action all --repeat 2 --sheet

Every action is one recording: the input (a move, a press, a key) and the
frames come from one script on the host over QMP, so the moment of each frame
is known to a few milliseconds. Frames are raw PPM screendumps, the same way
`timing.py` takes them (150 a second at 1024x768, the Windows VMs have no GL
display, so `screendump` works); only frames that differ from the one before
are kept, with the time they were taken.

Where things go (nothing of Windows is committed: research/ is not in git):

    ~/VMs/<VM>-files/anim/<action>/<run>/NNNN.png   frames, full screen
    ~/VMs/<VM>-files/anim/<action>/<run>/frames.json  ms of each frame, labels
    research/vm/<VM>/anim/<action>.png               the sheet (crop, ms, run)

The sheet is a strip of the frames around the element, each upscaled, with the
time in ms from the start of the recording under it.
"""
import argparse
import json
import os
import sys
import time

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from qmp import QMP, png_size  # noqa: E402

REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
VM_ROOT = os.path.expanduser("~/VMs")
SHM = "/dev/shm"
TASKBAR = {"win10": 40, "win11": 48}

# The taskbar's items, as distances from the middle of the Start button: the
# group is centred in Windows 11 and moves as a whole when an app is started
# and its button joins it, so only Start's own place is found in each take
# (`start_x`), and the rest follow it. The distances are measured on a
# screendump (Windows 11 24H2: search box 129 px right of Start, Task View 271,
# the first pinned app 306, its neighbours every 55).
OFF = {
    "win11": {"search": 129, "taskview": 271, "app1": 306, "step": 55,
              "tray": -112, "clock": -61, "hidden": -157},
    # Windows 10 keeps Start at the left, so its place does not move; the bar's
    # own distances are from its middle too (Start 24, measured 1024x768).
    "win10": {"search": 130, "taskview": 363, "app1": 421, "step": 43,
              "tray": -112, "clock": -61, "hidden": -157},
}


# ---------- recording ----------

class Rec:
    """One recording: QMP, the frames kept, and when each was taken."""

    def __init__(self, vm, outdir):
        self.vm = vm
        self.outdir = outdir
        self.q = QMP(vm)
        self.scr = None
        self.path = os.path.join(SHM, f".animref-{os.getpid()}.ppm")
        self.frames = []      # (ms, label, png path)
        self.t0 = None
        self.prev = None
        self.kept = 0
        os.makedirs(outdir, exist_ok=True)

    def close(self):
        self.q.close()

    def size(self):
        tmp = os.path.join(SHM, f".animref-size-{os.getpid()}.png")
        self.q.screendump(tmp)
        self.scr = png_size(tmp)
        os.remove(tmp)
        return self.scr

    def begin(self, label=""):
        os.makedirs(self.outdir, exist_ok=True)
        self.t0 = time.perf_counter()
        self.prev = None
        self.kept = 0
        self.shot(label)

    def shot(self, label=""):
        if os.path.exists(self.path):
            os.unlink(self.path)
        self.q.cmd("screendump", filename=self.path, format="ppm")
        at = time.perf_counter()
        with open(self.path, "rb") as f:
            raw = f.read()
        if self.prev is None or raw != self.prev:
            if self.t0 is None:      # before the take starts: not a frame of it
                self.prev = raw
                return at
            i = len(self.frames) + 1
            name = os.path.join(self.outdir, f"{i:04d}.png")
            start = raw.index(b"\n255\n") + 5
            w, h = self.scr
            Image.frombytes("RGB", (w, h), raw[start:start + w * h * 3]).save(name)
            self.frames.append((round((at - self.t0) * 1000, 1), label, name))
            self.kept += 1
        self.prev = raw
        return at

    def hold(self, seconds, label="", gap=0.0):
        """Record frames for `seconds`."""
        end = time.perf_counter() + seconds
        while True:
            self.shot(label)
            if time.perf_counter() >= end:
                break
            if gap:
                time.sleep(gap)

    def wait(self, seconds):
        """Let time pass without taking frames (between takes of one run)."""
        time.sleep(seconds)

    def move(self, x, y, steps=1, dt=0.012, label=""):
        """Walk the pointer over in `steps` moves, a `dt` apart. No frame is
        taken on the way: a shot costs about 6 ms and the walk then takes a
        second instead of the tenth of one Windows' hover is timed in."""
        w, h = self.scr
        x0, y0 = getattr(self, "px", w // 2), getattr(self, "py", h // 2)
        for i in range(1, steps + 1):
            nx, ny = round(x0 + (x - x0) * i / steps), round(y0 + (y - y0) * i / steps)
            self.q.move(nx, ny, self.scr)
            time.sleep(dt)
        self.px, self.py = x, y
        self.shot(label)

    def place(self, x, y, settle=0.25, label=""):
        self.q.move(x, y, self.scr)
        self.px, self.py = x, y
        if settle:
            self.hold(settle, label)

    def press(self, label=""):
        self.q.button(True)
        self.hold(0.0, label)

    def release(self, label=""):
        self.q.button(False)
        self.hold(0.0, label)

    def click(self, label=""):
        self.q.button(True)
        self.q.button(False)
        self.hold(0.0, label)

    def key(self, *names, label=""):
        self.q.key(*names)
        self.hold(0.0, label)

    def save(self):
        with open(os.path.join(self.outdir, "frames.json"), "w") as f:
            json.dump({"vm": self.vm, "dir": self.outdir,
                       "frames": [{"ms": m, "label": l, "file": os.path.basename(p)}
                                  for m, l, p in self.frames]}, f, indent=1)


# ---------- getting to a known screen ----------

def reset(rec):
    """A clean desktop: no menu, no flyout, the pointer out of the way."""
    q = rec.q
    for _ in range(3):
        q.key("esc")
        time.sleep(0.2)
    q.key("meta_l", "d")
    time.sleep(0.9)
    q.move(rec.scr[0] // 2, rec.scr[1] // 3, rec.scr)
    rec.px, rec.py = rec.scr[0] // 2, rec.scr[1] // 3
    time.sleep(0.4)


WIN10_START = 24


def start_x(rec):
    """Where the Start button's middle is: the four light-blue squares of its
    logo, the only thing of that colour on the bar (the wallpaper above it is
    blue too, so only the bar's own strip is looked at). Windows 10's logo is
    white and its Start does not move, so its place is a constant."""
    if rec.vm == "win10":
        return WIN10_START
    tmp = os.path.join(SHM, f".animref-find-{os.getpid()}.png")
    rec.q.screendump(tmp)
    im = Image.open(tmp).convert("RGB")
    os.remove(tmp)
    w, h = im.size
    xs = []
    for y in range(h - TASKBAR[rec.vm] + 2, h - 4):
        for x in range(0, min(w, 400)):
            r, g, b = im.getpixel((x, y))
            if b > 195 and 150 < g < 230 and r < 130:
                xs.append(x)
    if not xs:
        return None
    return (min(xs) + max(xs)) // 2


def bar(rec, key, app=1):
    """Screen x, y of a taskbar item, from the Start button found now."""
    sx = start_x(rec)
    if sx is None:
        sys.exit(f"{rec.vm}: the Start button is not on the bar")
    off = {**OFF[rec.vm], "start": 0}
    x = sx + (off["app1"] + off["step"] * (app - 1) if key == "app" else off[key])
    return x, rec.scr[1] - TASKBAR[rec.vm] // 2


def open_explorer(rec, settle=3.5):
    rec.q.key("meta_l", "e")
    rec.wait(settle)
    rec.move(rec.scr[0] // 2, rec.scr[1] // 3)
    rec.wait(0.4)


def close_front(rec):
    rec.q.key("alt", "f4")
    rec.wait(1.2)


def task_buttons(rec):
    """True if the Explorer's taskbar button is there (a pixel of the folder
    icon is yellow-ish)."""
    x, y = bar(rec, "app")
    im = Image.open(rec.frames[-1][2]).convert("RGB") if rec.frames else None
    if im is None:
        return False
    n = 0
    for dx in range(-14, 15, 2):
        for dy in range(-14, 15, 2):
            r, g, b = im.getpixel((x + dx, y + dy))
            if r > 170 and g > 140 and b < 110:
                n += 1
    return n > 3


# ---------- the actions ----------
# Each takes the recording and the run number. It begins the recording itself
# ({BEGIN}), does the input, and returns the crop for the sheet.

def act_start_hover(rec, run):
    x, y = bar(rec, "start")
    reset(rec)
    rec.place(rec.scr[0] // 2, rec.scr[1] // 3, 0.2)
    rec.begin("approach")
    rec.move(x, y, steps=10, dt=0.012, label="move-in")
    rec.hold(1.0, "hover")
    rec.move(x, y - 120, steps=4, dt=0.012, label="move-out")
    rec.hold(0.5, "left")
    return (x - 55, rec.scr[1] - TASKBAR[rec.vm] - 10, x + 55, rec.scr[1])


def act_start_press(rec, run):
    """Press, hold, release: the icon's own animation, then the menu opening."""
    x, y = bar(rec, "start")
    reset(rec)
    rec.place(x, y, 0.6)
    rec.begin("rest")
    rec.press("press")
    rec.hold(0.7, "held")
    rec.release("release")
    rec.hold(1.4, "menu")
    return (x - 40, rec.scr[1] - TASKBAR[rec.vm] - 6, x + 40, rec.scr[1])


def act_start_open(rec, run):
    """The whole menu coming up and going down, from a click on Start."""
    x, y = bar(rec, "start")
    reset(rec)
    rec.place(x, y, 0.6)
    rec.begin("rest")
    rec.click("click")
    rec.hold(1.5, "opening")
    rec.key("esc", label="esc")
    rec.hold(1.0, "closing")
    w, h = rec.scr
    return (150, 80, 880, h)


def act_taskview_press(rec, run):
    x, y = bar(rec, "taskview")
    reset(rec)
    rec.place(x, y, 0.4)
    rec.begin("rest")
    rec.press("press")
    rec.hold(0.7, "held")
    rec.release("release")
    rec.hold(1.6, "view")
    rec.key("esc", label="esc")
    rec.hold(0.9, "closed")
    return (0, rec.scr[1] - 230, rec.scr[0], rec.scr[1])


def act_search_press(rec, run):
    x, y = bar(rec, "search")
    reset(rec)
    rec.place(x, y, 0.4)
    rec.begin("rest")
    rec.press("press")
    rec.hold(0.6, "held")
    rec.release("release")
    rec.hold(1.4, "panel")
    rec.key("esc", label="esc")
    rec.hold(0.8, "closed")
    return (x - 130, rec.scr[1] - TASKBAR[rec.vm] - 8, x + 130, rec.scr[1]) if rec.vm == "win11" \
        else (x - 90, rec.scr[1] - TASKBAR[rec.vm] - 6, x + 90, rec.scr[1])


def act_app_press(rec, run):
    """The Explorer's task button: hover, press, hold, release, activate."""
    x, y = bar(rec, "app")
    reset(rec)
    open_explorer(rec)         # its window is up and active: the button is the
    rec.place(rec.scr[0] // 2, rec.scr[1] // 3, 0.3)   # normal case
    rec.begin("rest")
    rec.move(x, y, steps=8, dt=0.012, label="hover-in")
    rec.hold(0.8, "hover")
    rec.press("press")
    rec.hold(0.8, "held")
    rec.release("release")
    rec.hold(1.2, "restored")
    return (x - 40, rec.scr[1] - TASKBAR[rec.vm] - 8, x + 40, rec.scr[1])


def act_app_launch(rec, run):
    """A new button: the app started from the Start menu's list."""
    reset(rec)
    rec.q.key("meta_l")
    rec.wait(1.2)
    for k in ("n", "o", "t", "e", "p", "a", "d"):
        rec.q.key(k)
        time.sleep(0.06)
    rec.wait(1.2)
    rec.begin("found")
    rec.key("ret", label="enter")
    rec.hold(2.0, "starting")
    # the window comes up over the taskbar; the button appears under it at the
    # first free place right of the pinned apps
    rec.wait(0.5)
    x, y = bar(rec, "app")
    close_front(rec)
    rec.wait(1.0)
    return (400, rec.scr[1] - TASKBAR[rec.vm] - 8, 780, rec.scr[1])


def act_app_close(rec, run):
    reset(rec)
    open_explorer(rec, settle=2.0)
    x, y = bar(rec, "app")
    rec.place(rec.scr[0] // 2, rec.scr[1] // 4, 0.3)
    rec.begin("rest")
    rec.q.key("alt", "f4")
    rec.wait(0.0)
    rec.hold(2.0, "closing")
    return (400, rec.scr[1] - TASKBAR[rec.vm] - 8, 780, rec.scr[1])


def act_app_drag(rec, run):
    """A pinned icon dragged along the bar."""
    x, y = bar(rec, "app", 2)
    reset(rec)
    rec.place(x, y, 0.5)
    rec.begin("rest")
    rec.press("press")
    rec.hold(0.3, "held")
    rec.move(x + 90, y, steps=30, dt=0.012, label="drag")
    rec.hold(0.6, "over")
    rec.release("release")
    rec.hold(1.0, "dropped")
    return (x - 60, rec.scr[1] - TASKBAR[rec.vm] - 10, x + 170, rec.scr[1])


# What to type in the Run dialog: the reference keyboards are laid out
# differently (win11 is English, win10 is Russian, where N is "т").
NOTEPAD_KEYS = {"win11": list("notepad"), "win10": list("comma k j r y j n".split())}


def open_notepad(rec, settle=1.2):
    """Notepad from the Run dialog: it opens at once, so the window's own
    entrance animation is in the frames (the Explorer loads for a second and
    the animation is over before its window is drawn)."""
    if rec.vm == "win10":
        # The Russian reference has no Latin layout to type Notepad's name in
        # (Run answers "Не удалось найти «Блокнот»"), so its window is the
        # explorer, which the key opens at once.
        rec.q.key("meta_l", "e")
        rec.wait(2.2)
        return
    rec.q.key("meta_l", "r")
    rec.wait(1.0)
    for k in NOTEPAD_KEYS[rec.vm]:
        rec.q.key(k)
        time.sleep(0.05)
    rec.wait(0.4)


def act_win_minimize(rec, run):
    """The window's way into the taskbar: Alt+Space, Minimize (the title bar's
    own button sits under the pointer and moves the pointer into the shot)."""
    reset(rec)
    open_explorer(rec, settle=2.5)
    w, h = rec.scr
    rec.place(w // 2, h // 2, 0.3)
    rec.begin("rest")
    rec.q.key("alt", "spc")
    rec.hold(0.4, "menu")
    rec.key("n", label="minimize")
    rec.hold(1.6, "minimizing")
    return (0, h // 2, w, h)


def act_win_restore(rec, run):
    """A click on the taskbar button brings the window back."""
    x, y = bar(rec, "app")
    reset(rec)
    open_explorer(rec, settle=2.5)
    rec.q.key("meta_l", "d")
    rec.wait(1.2)
    rec.place(rec.scr[0] // 2, rec.scr[1] // 3, 0.3)
    rec.begin("rest")
    rec.q.move(x, y, rec.scr)
    rec.px, rec.py = x, y
    rec.hold(0.5, "hover")
    rec.click("click")
    rec.hold(1.8, "restoring")
    w, h = rec.scr
    return (0, h // 2, w, h)


def act_win_maximize(rec, run):
    """Maximize by a double click on the title bar and back."""
    reset(rec)
    open_notepad(rec)
    if rec.vm != "win10":
        rec.q.key("ret")
        rec.wait(1.2)
    else:
        # the explorer opens maximized already; Win+Down gives it back its
        # own size so Win+Up has something to do
        rec.q.key("meta_l", "down")
        rec.wait(1.5)
    rec.begin("rest")
    rec.q.key("meta_l", "up")
    rec.hold(1.4, "maximizing")
    return (0, 0, rec.scr[0], rec.scr[1])


def act_win_open(rec, run):
    """A window appearing: Notepad from the Run dialog."""
    reset(rec)
    open_notepad(rec)
    rec.begin("rest")
    if rec.vm != "win10":
        rec.key("ret", label="enter")
    rec.hold(1.6, "opening")
    return (0, rec.scr[1] // 3, rec.scr[0], rec.scr[1] - TASKBAR[rec.vm])


def act_win_close(rec, run):
    """A window going away: Alt+F4 on Notepad."""
    reset(rec)
    open_notepad(rec)
    if rec.vm != "win10":
        rec.q.key("ret")
        rec.wait(1.5)
    rec.begin("rest")
    rec.q.key("alt", "f4")
    rec.hold(1.2, "closing")
    return (0, rec.scr[1] // 3, rec.scr[0], rec.scr[1] - TASKBAR[rec.vm])


def settings_page(rec):
    rec.q.key("meta_l", "r")
    rec.wait(1.0)
    for ch in "ms-settings:easeofaccess-visualeffects":
        if ch == ":":
            rec.q.key("shift", "semicolon")
        elif ch == "-":
            rec.q.key("minus")
        else:
            rec.q.key(ch)
        time.sleep(0.04)
    rec.wait(0.3)
    rec.q.key("ret")
    rec.wait(5.5)


ANIM_SWITCH = (786, 336)      # Settings > Accessibility > Visual effects


def act_anim_off_setting(rec, run):
    """The switch itself: Animation effects on -> off."""
    reset(rec)
    settings_page(rec)
    rec.place(*ANIM_SWITCH, 0.3)
    rec.begin("rest")
    rec.click("click")
    rec.hold(1.4, "off")
    close_front(rec)          # Settings, so the next take starts clean
    return (600, 300, 860, 380)


def act_anim_on_setting(rec, run):
    reset(rec)
    settings_page(rec)
    rec.place(*ANIM_SWITCH, 0.3)
    rec.begin("rest")
    rec.click("click")
    rec.hold(1.4, "on")
    close_front(rec)
    return (600, 300, 860, 380)


def act_tray_clock(rec, run):
    """Win+N: the notifications and the calendar, which is what a click on the
    clock opens. The key rather than the pointer: the tray's icons move as
    programs come and go (the clock block's width follows the time)."""
    reset(rec)
    rec.place(rec.scr[0] // 2, rec.scr[1] // 3, 0.4)
    rec.begin("rest")
    rec.key("meta_l", "n", label="win+n")
    rec.hold(1.6, "open")
    rec.key("esc", label="esc")
    rec.hold(1.0, "closed")
    w, h = rec.scr
    return (w - 400, h - TASKBAR[rec.vm] - 420, w, h)


def act_tray_net(rec, run):
    """Win+A: Quick Settings (volume, network), anchored to the tray."""
    reset(rec)
    rec.place(rec.scr[0] // 2, rec.scr[1] // 3, 0.4)
    rec.begin("rest")
    rec.key("meta_l", "a", label="win+a")
    rec.hold(1.6, "open")
    rec.key("esc", label="esc")
    rec.hold(1.0, "closed")
    w, h = rec.scr
    return (w - 460, h - TASKBAR[rec.vm] - 500, w, h)


ACTIONS = {
    "start-hover": act_start_hover,
    "start-press": act_start_press,
    "start-open": act_start_open,
    "taskview-press": act_taskview_press,
    "search-press": act_search_press,
    "app-press": act_app_press,
    "app-launch": act_app_launch,
    "app-close": act_app_close,
    "app-drag": act_app_drag,
    "win-minimize": act_win_minimize,
    "win-restore": act_win_restore,
    "win-maximize": act_win_maximize,
    "win-open": act_win_open,
    "win-close": act_win_close,
    "anim-off-setting": act_anim_off_setting,
    "anim-on-setting": act_anim_on_setting,
    "tray-clock": act_tray_clock,
    "tray-net": act_tray_net,
    # the same takes with "Animation effects" off (anim-off-setting first)
    "off-start-press": act_start_press,
    "off-start-open": act_start_open,
    "off-app-press": act_app_press,
    "off-app-close": act_app_close,
    "off-win-open": act_win_open,
    "off-win-minimize": act_win_minimize,
    "off-tray-clock": act_tray_clock,
}


# ---------- the sheet ----------

def font(size):
    for path in ("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
                 "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def sheet(runs, crop, out, title, limit=14, zoom=None):
    """A strip of frames: the same moment of each run, side by side, cropped
    to `crop`, the time in ms under each."""
    x0, y0, x1, y1 = crop
    w, h = x1 - x0, y1 - y0
    cols = 6
    tw = 360
    k = zoom or max(0.6, min(3.0, tw / w))
    tw, th = round(w * k), round(h * k)
    label_h = 26
    rows = 0
    chosen = []
    for frames in runs:
        pick = frames if len(frames) <= limit else [frames[round(i * (len(frames) - 1) / (limit - 1))]
                                                    for i in range(limit)]
        chosen.append(pick)
        rows += (len(pick) + cols - 1) // cols
    image = Image.new("RGB", (cols * (tw + 6) + 6, rows * (th + label_h) + 40 + 6), "#dedede")
    draw = ImageDraw.Draw(image)
    draw.text((8, 10), title, fill="#111111", font=font(18))
    y = 40
    f = font(14)
    for r, pick in enumerate(chosen):
        if r:
            y = 40 + sum(((len(p) + cols - 1) // cols) * (th + label_h) for p in chosen[:r])
        for i, (ms, label, path) in enumerate(pick):
            x = 6 + (i % cols) * (tw + 6)
            yy = y + (i // cols) * (th + label_h)
            im = Image.open(path).convert("RGB").crop((x0, y0, x1, y1))
            if im.size != (tw, th):
                im = im.resize((tw, th), Image.NEAREST if k >= 1 else Image.LANCZOS)
            image.paste(im, (x, yy))
            draw.rectangle((x, yy, x + tw - 1, yy + th - 1), outline="#888888")
            text = f"{ms:.0f} ms" + (f"  {label}" if label else "")
            draw.text((x + 3, yy + th + 4), text, fill="#111111", font=f)
    image.save(out)
    return out


# ---------- main ----------

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("vm", nargs="?", default="win11", choices=["win10", "win11"])
    ap.add_argument("--action", action="append", default=[])
    ap.add_argument("--repeat", type=int, default=2)
    ap.add_argument("--sheet", action="store_true", help="write the sheet as well")
    ap.add_argument("--zoom", type=float, default=0)
    a = ap.parse_args()
    if "list" in a.action:
        print("\n".join(ACTIONS))
        return
    names = list(ACTIONS) if (not a.action or "all" in a.action) else a.action
    files = os.path.join(VM_ROOT, f"{a.vm}-files", "anim")
    research = os.path.join(REPO, "research", "vm", a.vm, "anim")
    os.makedirs(research, exist_ok=True)
    for action in names:
        fn = ACTIONS[action]
        runs = []
        crop = None
        for run in range(1, a.repeat + 1):
            outdir = os.path.join(files, action, str(run))
            rec = Rec(a.vm, outdir)
            rec.size()
            try:
                crop = fn(rec, run) or crop
                rec.save()
            finally:
                rec.close()
            runs.append(rec.frames)
            print(f"{a.vm} {action} run {run}: {len(rec.frames)} frames -> {outdir}", flush=True)
            time.sleep(0.5)
        if a.sheet and crop:
            out = os.path.join(research, action + ".png")
            sheet(runs, crop, out, f"{a.vm}  {action}", zoom=a.zoom or None)
            print("sheet", out, flush=True)


if __name__ == "__main__":
    main()
