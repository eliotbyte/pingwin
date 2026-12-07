#!/usr/bin/env python3
"""Shoot the reference Windows VMs with the same scene ids as our stand.

    tools/vm/reference.py VM [--scene ID ...] [--settle 1.5]
    tools/vm/reference.py win10
    tools/vm/reference.py win11 --scene start --scene desktop-menu
    tools/vm/reference.py win11 --dark          # the dark theme, separate folder

The VMs come from tools/vm/create-windows.sh and are driven only through
QEMU (QMP): screenshots, keys and the USB tablet; nothing runs inside them.
Shots go to research/vm/VM/scenes/reference/<scene>.png (research/ is not
published: these are pictures of Windows, see VISION.md). tools/vm/sheet.py
--reference VM puts them next to ours. With --dark the VM's dark mode is
switched on first and the shots go to scenes/reference-dark/, so the light
ones stay as they were (T20: styles 10 and 11 have a dark mode now).

Scenes rely on Windows defaults (taskbar at the bottom, Start left in 10 and
centred in 11). They start from a clean desktop: Win+D, Esc.
"""

import argparse
import os
import sys
import time

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from qmp import QMP, png_size  # noqa: E402

REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
TASKBAR = {"win10": 40, "win11": 48}


def screen(q, tmp):
    q.screendump(tmp)
    size = png_size(tmp)
    os.remove(tmp)
    return size


def reset(q, scr):
    for _ in range(3):
        q.key("esc")
        time.sleep(0.2)
    q.key("meta_l", "d")      # show the desktop (twice would bring windows back)
    time.sleep(0.8)
    q.move(scr[0] // 2, scr[1] // 3, scr)
    time.sleep(0.3)


def close_front(q):
    q.key("alt", "f4")
    time.sleep(0.8)


def desktop(q, scr, vm):
    pass


def start(q, scr, vm):
    q.key("meta_l")
    time.sleep(1.2)


# What a person types to find Notepad, as keys: win10 is Russian with the
# Russian layout active ("блокнот"), win11 English ("notepad").
SEARCH_KEYS = {"win10": ["comma", "k", "j", "r", "y", "j", "n"], "win11": list("notepad")}


def start_type(q, scr, vm):
    q.key("meta_l")
    time.sleep(1.2)
    for k in SEARCH_KEYS.get(vm, SEARCH_KEYS["win11"]):
        q.key(k)
        time.sleep(0.08)
    time.sleep(2.0)


def start_allapps(q, scr, vm):
    """Windows 11's "All apps": Win, then the button at the menu's right margin.

    Measured on the reference (1024x768): the menu is 640 wide and centred
    (x=192), the button's row is 153 px down, the button ends at x=776.
    """
    q.key("meta_l")
    time.sleep(1.4)
    q.click((scr[0] - 640) // 2 + 640 - 32 - 50, 153, scr)
    time.sleep(1.2)


def start_menu_rclick(q, scr, vm):
    """Win+X: the same menu as a right click on Start, and it does not depend
    on where Start is."""
    q.key("meta_l", "x")
    time.sleep(2.0)


def desktop_menu(q, scr, vm):
    q.click(scr[0] * 2 // 3, scr[1] // 3, scr, button="right")
    time.sleep(1.0)


def panel_menu(q, scr, vm):
    # 10: empty space right of the task buttons; 11: right of the centred group.
    # Empty taskbar between the pinned apps and the tray at 1024 px.
    x = scr[0] * 645 // 1000 if vm == "win10" else scr[0] * 7 // 10
    q.click(x, scr[1] - TASKBAR.get(vm, 40) // 2, scr, button="right")
    time.sleep(1.0)


def taskbar_settings(q, scr, vm):
    """Windows' own window with the taskbar options (T13), opened the way a
    person opens it: right click the empty taskbar, then its last item —
    "Параметры панели задач" in the Russian 10, "Taskbar settings" in 11.
    The menu's last row sits 10 px above the taskbar; the keyboard does not
    reach it over QMP, the pointer does."""
    x = scr[0] * 645 // 1000 if vm == "win10" else scr[0] * 7 // 10
    bar = TASKBAR.get(vm, 40)
    q.click(x, scr[1] - bar // 2, scr, button="right")
    time.sleep(1.2)
    # 10's menu is ten short and ends above the taskbar; 11's two-row menu
    # reaches over it, so its last row sits on the taskbar's own bottom edge.
    q.click(x + 40, scr[1] - bar - 10 if vm == "win10" else scr[1] - bar + 2, scr)
    time.sleep(3.0)


def clock(q, scr, vm):
    q.click(scr[0] - 60, scr[1] - TASKBAR.get(vm, 40) // 2, scr)
    time.sleep(1.2)


def explorer(q, scr, vm):
    q.key("meta_l", "e")
    time.sleep(5.0)


def explorer_menu(q, scr, vm):
    explorer(q, scr, vm)
    q.click(scr[0] // 2, scr[1] * 2 // 3, scr, button="right")
    time.sleep(1.8)


def explorer_max(q, scr, vm):
    """A maximized Explorer: the title bar Windows keeps when the window is
    maximized, without the side and bottom frame (T33)."""
    explorer(q, scr, vm)
    q.key("meta_l", "up")
    time.sleep(2.0)


def explorer_newfolder(q, scr, vm):
    """Ctrl+Shift+N in the Explorer: the inline name field of a new folder
    (FKEY-006). Windows creates the folder at once, its name selected, and
    keeps it if the name is not changed - the reference VM ends up with one
    more "Новая папка" in its home folder, nothing else."""
    explorer(q, scr, vm)
    # Explorer's view has to have the focus; a click into it also moves the
    # pointer away from the tabs, where the new folder's row would come up
    q.click(scr[0] // 2, scr[1] * 2 // 3, scr)
    time.sleep(0.5)
    q.key("ctrl", "shift", "n")
    time.sleep(1.5)


def run_dialog(q, scr, vm):
    q.key("meta_l", "r")
    time.sleep(1.2)


def shutdown_dialog(q, scr, vm):
    """Alt+F4 on the empty desktop (T15): Windows' shutdown window."""
    q.key("alt", "f4")
    time.sleep(1.2)


# Where the Explorer button sits in the taskbar, screen x (1024 px wide):
# win10 has Start, the search box, Task view, then the pinned apps, Explorer
# second; win11 has a centred group of icons, Explorer second there as well.
TASK_BUTTON = {"win10": 478, "win11": 535}


def task_button(q, scr, vm, shift=False):
    """The jump list of a running Explorer (right click on its taskbar button),
    and with Shift its window menu: what MENU-TB-B and MENU-WIN look like in
    Windows.

    Windows 10 has no window menu behind Shift+right click on a task button -
    that opens its "Все окна каскадом…" arrangement menu, which we do not copy
    - so its shot is the same menu from Alt+Space, where 10 does have it.
    """
    explorer(q, scr, vm)
    if shift and vm == "win10":
        q.key("alt", "spc")
    else:
        q.click(TASK_BUTTON.get(vm, 478), scr[1] - TASKBAR.get(vm, 40) // 2, scr,
                button="right", modifiers=["shift"] if shift else ())
    time.sleep(1.5)


def task_menu(q, scr, vm):
    task_button(q, scr, vm)


def task_window_menu(q, scr, vm):
    task_button(q, scr, vm, shift=True)


def form_keys(q, text):
    """Type an ASCII string on the reference keyboard (qcode names, no layout):
    the Run dialog's URI needs a colon and dashes."""
    for character in text:
        if character == ":":
            q.key("shift", "semicolon")
        elif character == "-":
            q.key("minus")
        elif character == ".":
            q.key("dot")
        elif character == "\\":
            q.key("backslash")
        else:
            q.key(character)
        time.sleep(0.06)


def colour(q, scr, vm):
    """Settings > Personalization > Colors (T32): Win+R, the page's URI, then
    the page scrolled to its palette and the surfaces' boxes, as our window
    shows them on one page."""
    q.key("meta_l", "r")
    time.sleep(1.2)
    form_keys(q, "ms-settings:colors")
    time.sleep(0.4)
    q.key("ret")
    time.sleep(6.0)
    q.move(scr[0] * 2 // 3, scr[1] * 3 // 4, scr)
    time.sleep(0.3)
    for _ in range(11):
        q.cmd("input-send-event", events=[
            {"type": "btn", "data": {"down": True, "button": "wheel-down"}},
            {"type": "btn", "data": {"down": False, "button": "wheel-down"}}])
        time.sleep(0.2)
    # Off the palette: a swatch keeps its tooltip, which covered the samples.
    q.move(scr[0] // 2, scr[1] // 2, scr)
    time.sleep(1.2)


def wheel(q, notches, down=True):
    for _ in range(abs(notches)):
        q.cmd("input-send-event", events=[
            {"type": "btn", "data": {"down": True, "button": "wheel-down" if down else "wheel-up"}},
            {"type": "btn", "data": {"down": False, "button": "wheel-down" if down else "wheel-up"}}])
        time.sleep(0.2)


def dark_mode(q, scr, vm):
    """Settings > Personalisation > Colours, with dark chosen (T20).

    Windows 11 has one "Choose your mode" combobox; Windows 10 keeps the
    Windows mode and the app mode apart, and its Windows mode is already dark
    on this VM while the app mode was light - so the app mode is the one that
    has to be switched there. Both pages are scrolled to the top first: the
    radios were measured at the page's own top (the scroll position matters).
    Windows 10's app-mode group is five notches down from there.

    Win10 is reached by clicks alone (Start -> Settings -> Personalization ->
    Colors): typing its URI needs the English layout, and toggling the layout
    is not repeatable - a second run starts from the other one.
    """
    q.key("esc")
    time.sleep(0.3)
    if vm == "win11":
        q.key("meta_l", "r")
        time.sleep(1.2)
        form_keys(q, "ms-settings:colors")
        time.sleep(0.4)
        q.key("ret")
        time.sleep(6.0)
    else:
        q.click(10, scr[1] - 26, scr)   # Start
        time.sleep(1.2)
        q.click(26, 654, scr)           # its gear: Settings
        time.sleep(5.0)
        q.click(128, 263, scr)          # Personalization
        time.sleep(1.5)
        q.click(113, 312, scr)          # Colors
        time.sleep(3.0)
    q.move(scr[0] * 2 // 3, scr[1] * 3 // 4, scr)
    time.sleep(0.3)
    wheel(q, 15, down=False)
    if vm == "win11":
        q.click(740, 385, scr)   # "Choose your mode"
        time.sleep(1.2)
        q.click(715, 428, scr)   # its "Dark" row
        time.sleep(2.0)
    else:
        q.click(424, 617, scr)   # Windows mode: "Тёмный"
        time.sleep(1.5)
        wheel(q, 5)
        q.click(424, 271, scr)   # app mode: "Тёмный"
        time.sleep(2.5)
    q.move(scr[0] // 2, scr[1] // 2, scr)


def is_dark(path):
    """True if the middle of the shot (the Settings window) came out dark."""
    image = Image.open(path).convert("L")
    width, height = image.size
    patch = image.crop((width // 2 - 100, height // 3, width // 2 + 100, height // 3 + 100))
    data = patch.tobytes()
    return sum(data) / len(data) < 100


SCENES = {
    "desktop": desktop,
    "start": start,
    "start-type": start_type,
    "start-allapps": start_allapps,
    "start-menu-rclick": start_menu_rclick,
    "desktop-menu": desktop_menu,
    "panel-menu": panel_menu,
    "taskbar-settings": taskbar_settings,
    "clock": clock,
    "explorer": explorer,
    "explorer-max": explorer_max,
    "explorer-menu": explorer_menu,
    "explorer-newfolder": explorer_newfolder,
    "run-dialog": run_dialog,
    "shutdown-dialog": shutdown_dialog,
    "task-menu": task_menu,
    "task-window-menu": task_window_menu,
    "colour": colour,
}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("vm")
    ap.add_argument("--scene", action="append", choices=list(SCENES))
    ap.add_argument("--dark", action="store_true",
                    help="turn the VM's dark mode on and shoot into scenes/reference-dark")
    ap.add_argument("--settle", type=float, default=1.0)
    a = ap.parse_args()

    out = os.path.join(REPO, "research", "vm", a.vm, "scenes",
                       "reference-dark" if a.dark else "reference")
    os.makedirs(out, exist_ok=True)
    if a.dark:
        with QMP(a.vm) as q:
            scr = screen(q, os.path.join(out, ".size.png"))
            dark_mode(q, scr, a.vm)
        probe = os.path.join(out, ".dark.png")
        with QMP(a.vm) as q:
            q.screendump(probe)
        if not is_dark(probe):
            sys.exit(f"{a.vm}: the dark mode did not take (see {probe}); nothing shot")
        os.remove(probe)
        with QMP(a.vm) as q:
            q.key("alt", "f4")   # the Settings window, so the scenes start clean
            time.sleep(1.5)
    for scene in a.scene or list(SCENES):
        with QMP(a.vm) as q:
            scr = screen(q, os.path.join(out, ".size.png"))
            reset(q, scr)
            SCENES[scene](q, scr, a.vm)
        time.sleep(a.settle)
        path = os.path.join(out, scene + ".png")
        with QMP(a.vm) as q:
            q.screendump(path)
            # leave no window behind for the next scene
            for _ in range(2):
                q.key("esc")
                time.sleep(0.2)
            if scene.startswith(("explorer", "task-", "taskbar-")):
                close_front(q)
        print(path, flush=True)


if __name__ == "__main__":
    main()
