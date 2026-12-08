#!/usr/bin/env python3
"""Shoot the stand's Plasma scenes in a running test VM, once per style.

    tools/vm/scenes.py NAME [--style FAMILY/VARIANT/MODE ...] [--scene ID ...]

For every style (default: every installed one, from `pingwin-style list`)
it applies the style in the VM, plays each scene with the mouse and keyboard
over QMP and saves the screen to

    research/vm/NAME/scenes/FAMILY-VARIANT-MODE/SCENE.png

plus research/vm/NAME/scenes.json, which stand/vm.html reads to put each shot
next to the stand's drawing of the same scene. Scene ids match PLASMA_SCENES
in stand/scenes/common.js; scenes that cannot be played automatically yet are
listed in the manifest as missing. The style that was active is restored at
the end.

Start and the clock are clicked where the panel says they are. The VM should
run at the stand's screen size (run.sh does 1366x768).
"""
import argparse
import json
import re
import os
import shlex
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.realpath(__file__))
sys.path.insert(0, HERE)
from qmp import QMP, png_size  # noqa: E402

REPO = os.path.realpath(os.path.join(HERE, "..", ".."))
# The session's Wayland socket: wayland-0 on Kubuntu, wayland-1 on neon (its
# login screen, plasmalogin, holds wayland-0).
SESSION_ENV = ("export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u)/bus "
               "XDG_RUNTIME_DIR=/run/user/$(id -u) "
               "WAYLAND_DISPLAY=$(ls /run/user/$(id -u) | grep -E '^wayland-[0-9]+$' | tail -1) "
               # Without these a program has no KDE platform theme: its icons are
               # not recoloured and come out black in the dark modes (T79).
               "XDG_CURRENT_DESKTOP=KDE KDE_FULL_SESSION=true KDE_SESSION_VERSION=6;")

# Widgets of the VM's bottom panel the scenes click on: Start and our clock.
# ATP's Start orb in the AeroThemePlasma session, Kickoff in a plain Plasma one.
STARTS = ("io.gitgud.wackyideas.SevenStart", "org.kde.plasma.kickoff")
START = "start"
CLOCK = "io.gitgud.wackyideas.digitalclocklite"
WIDGETS = {}  # type -> (x, y, width, height) inside the panel, in logical pixels
# The screen: QMP's clicks are in device pixels, Plasma's scripting answers in
# logical ones, so a screen at 125 % (the style's own scale, T41) needs the
# factor between them. `height` is the panel's, already in device pixels.
PANEL = {"height": 40, "edge": "bottom", "scale": 1.0}


def plasma(name, script):
    """Run a Plasma desktop script in the VM, return what it prints."""
    return ssh(name, "qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "
                     + shlex.quote(script))


def screen_scale(name):
    """The screen's KScreen scale, e.g. 1.25 for XP's own 125 % (T41)."""
    out = ssh(name, "kscreen-doctor -j 2>/dev/null", check=False)
    try:
        outputs = json.loads(out)["outputs"]
    except (ValueError, KeyError, TypeError):
        return 1.0
    enabled = [o for o in outputs if o.get("enabled") and o.get("connected")]
    return float(enabled[0].get("scale", 1) or 1) if enabled else 1.0


def read_panel(name):
    """Where the widgets are now; pingwin-style has set the panel height."""
    height = int(plasma(name, "print(panels()[0].height)").strip())
    edge = plasma(name, "print(panels()[0].location)").strip()
    out = plasma(name, 'panels()[0].widgets().forEach(function (w) { var g = w.geometry; '
                       'print(w.type + " " + [g.x, g.y, g.width, g.height].join(" ") + "\\n") })')
    WIDGETS.clear()
    for line in out.split("\n"):
        parts = line.split()
        if len(parts) == 5:
            WIDGETS[parts[0]] = tuple(float(v) for v in parts[1:])
    for widget in STARTS:
        if widget in WIDGETS:
            WIDGETS[START] = WIDGETS[widget]
            break
    missing = [w for w in (START, CLOCK) if w not in WIDGETS]
    if missing:
        sys.exit(f"{name}: the panel has no {', '.join(missing)}")
    PANEL["scale"] = screen_scale(name)
    PANEL["height"] = height * PANEL["scale"]
    PANEL["edge"] = edge


def set_panel_edge(name, edge):
    """Put the panel on one edge, as the taskbar settings do, and read it again."""
    plasma(name, f'panels()[0].location = "{edge}"')
    time.sleep(1.5)
    read_panel(name)


def set_small_buttons(name, on):
    """Windows' "Use small taskbar buttons": the panel's own key, which it
    follows at once, as the settings window's Apply does (TB-015)."""
    plasma(name, 'var p = panels()[0]; p.currentConfigGroup = ["General"]; '
                 f'p.writeConfig("smallButtons", {"true" if on else "false"})')
    time.sleep(1.5)
    read_panel(name)
    PANEL["small"] = on


# The layout of the Start menu the scenes below ask for (ST-016): SevenStart's
# own key. Every scene of LAYOUT_SCENES writes the layout it draws first; the
# loop puts the key back to the style's own ("auto") for the scenes that show
# the style's own menu, and at the end of each style - a restart of the shell
# per change, so not one per scene, as it does for the panel's edges.
LAYOUT = {"layout": "auto"}


def set_start_layout(name, layout):
    """Windows' Start menu layouts, apart from the style (ST-016, T28): the
    applet's own key, written as the settings window writes it. A desktop
    script's writeConfig does not reach the applet's config map, so the shell is
    restarted afterwards (the key is in appletsrc either way)."""
    plasma(name, 'panels()[0].widgets().forEach(function (w) { '
                 'if (w.type === "io.gitgud.wackyideas.SevenStart") { '
                 'w.currentConfigGroup = ["General"]; '
                 'w.writeConfig("startLayout", "%s"); } });' % layout)
    ssh(name, "systemctl --user restart plasma-plasmashell.service", check=False)
    wait_plasma(name)
    read_panel(name)
    LAYOUT["layout"] = layout


def wait_plasma(name, tries=150):
    """Wait until the restarted shell answers its desktop-script call again:
    right after the restart the object is there before its methods are."""
    for _ in range(tries):
        time.sleep(1)
        out = ssh(name, "systemctl --user is-active plasma-plasmashell; "
                        "qdbus6 org.kde.plasmashell /PlasmaShell "
                        "org.kde.PlasmaShell.evaluateScript 'print(1)' 2>&1", check=False)
        if out.strip().endswith("1"):
            time.sleep(2)
            return
        if "inactive" in out or "failed" in out:
            ssh(name, "systemctl --user reset-failed plasma-plasmashell.service; "
                      "systemctl --user start plasma-plasmashell.service", check=False)
    sys.exit(f"{name}: plasmashell did not come back")



# T32: the person's colour choice, pingwinrc [Colour]. Scenes that change it
# put the style's own inputs back after the shot, as with the panel's edge.
COLOUR = {"written": False}
RED = "#e81123"


def set_accent(name, colour):
    ssh(name, "pingwin-style colour --accent %s" % shlex.quote(colour))
    COLOUR["written"] = True


def clear_accent(name):
    ssh(name, "pingwin-style colour --reset")
    COLOUR["written"] = False


# ST-018's places of the Start menu (T30): SevenStart's own key, "id=mode"
# entries as the settings window writes them. A place the key does not name
# keeps the style's default, so an empty list is "nothing was ever set".
PLACES = {"written": False}


def set_start_places(name, entries):
    """The places' "id=mode" list, written through the applet's config map."""
    items = ",".join('"%s"' % entry for entry in entries)
    plasma(name, 'panels()[0].widgets().forEach(function (w) { '
                 'if (w.type === "io.gitgud.wackyideas.SevenStart") { '
                 'w.currentConfigGroup = ["General"]; '
                 'w.writeConfig("startPlaces", [%s]); } });' % items)
    restart_shell(name)
    PLACES["written"] = True


# T45: the XP Start button's face - Windows' word on it, or the flag alone.
FACE = {"written": False}


def set_start_face(name, face):
    """The XP button's face ("label" or "flag"), through the applet's config
    map - what the settings window's "Start button" radios write on Apply."""
    plasma(name, 'panels()[0].widgets().forEach(function (w) { '
                 'if (w.type === "io.gitgud.wackyideas.SevenStart") { '
                 'w.currentConfigGroup = ["General"]; '
                 'w.writeConfig("startButtonFace", "%s"); } });' % face)
    FACE["written"] = True


def restart_shell(name):
    ssh(name, "systemctl --user reset-failed plasma-plasmashell.service; "
              "systemctl --user restart plasma-plasmashell.service", check=False)
    wait_plasma(name)
    read_panel(name)


# ST-019: the Start button's own picture, as the settings window's "Browse..."
# writes it (a file URL in the applet's customButtonImage). It stays over the
# styles that follow: the scene leaves it behind on purpose, so the shots of
# the styles after it show that a style change keeps it (STY-022).
BUTTON = {"written": False, "file": "~/.local/share/atp/t30-button.svg"}
BUTTON_IMAGE = """<svg xmlns="http://www.w3.org/2000/svg" width="40" height="40" viewBox="0 0 40 40">
<rect width="40" height="40" rx="8" fill="#c62828"/>
<circle cx="20" cy="20" r="10" fill="#ffd54f"/>
</svg>
"""


def clear_start_button(name):
    """Back to the style's own picture."""
    plasma(name, 'panels()[0].widgets().forEach(function (w) { '
                 'if (w.type === "io.gitgud.wackyideas.SevenStart") { '
                 'w.currentConfigGroup = ["General"]; '
                 'w.writeConfig("customButtonImage", ""); '
                 'w.writeConfig("useCustomButtonImage", false); } });')
    restart_shell(name)
    BUTTON["written"] = False


def set_start_button(name, path):
    """Put a picture of our own on the Start button; "" is the style's."""
    ssh(name, f"mkdir -p ~/.local/share/atp; cat > {path} <<'EOF'\n{BUTTON_IMAGE}EOF", check=True)
    plasma(name, 'panels()[0].widgets().forEach(function (w) { '
                 'if (w.type === "io.gitgud.wackyideas.SevenStart") { '
                 'w.currentConfigGroup = ["General"]; '
                 'w.writeConfig("customButtonImage", "file://%s"); '
                 'w.writeConfig("useCustomButtonImage", true); } });'
           % path.replace("~", "/home/tester"))
    restart_shell(name)
    BUTTON["written"] = True

LAYOUT_SCENES = {"start-xp", "start-seven", "start-ten", "start-eleven", "start-classic",
                 "start-classic-programs", "start-places-classic",
                 "start-search-xp", "start-search-seven", "start-search-ten",
                 "start-search-eleven", "start-search-classic"}


def ssh(name, script, check=True):
    r = subprocess.run([os.path.join(HERE, "ssh.sh"), name, SESSION_ENV + script],
                       capture_output=True, text=True)
    if check and r.returncode:
        sys.exit(f"ssh {name}: {script}\n{r.stdout}{r.stderr}")
    return r.stdout


def plasma_version(name, cache={}):
    """(major, minor) of the VM's Plasma, from the package (no display needed)."""
    if name not in cache:
        out = ssh(name, "dpkg-query -W -f='${Version}' plasma-workspace", check=False)
        m = re.search(r"(?:\d+:)?(\d+)\.(\d+)", out)
        cache[name] = (int(m.group(1)), int(m.group(2))) if m else (0, 0)
    return cache[name]


def style_block(family, variant, mode, section):
    """One merged top-level section of styles/<family>.json for a style and mode."""
    path = os.path.join(REPO, "styles", f"{family}.json")
    try:
        with open(path) as f:
            style = json.load(f)
    except OSError:
        return {}
    variants = style.get("variants", {})
    v = variants.get(variant, {})
    m = v.get("modes", {}).get(mode, {})
    out = {}

    def merge(d):
        for key, value in (d or {}).items():
            out[key] = value

    merge(style.get(section))
    merge(v.get(section))
    merge(m.get(section))
    return out


def style_lookandfeel(family, variant, mode):
    """The lookandfeel block of styles/<family>.json for one style and mode."""
    return style_block(family, variant, mode, "lookandfeel")


def apply_visuals(name, s):
    """Set the parts a look-and-feel package carries, without its manager.

    In a real session Plasma applies these from the package's `defaults`; over
    ssh `plasma-apply-lookandfeel` does nothing, so a scene would otherwise be
    shot in the previous style's colours. Only used by this screenshot tool.
    """
    lookandfeel = style_lookandfeel(s["family"], s["variant"], s["mode"])
    if not lookandfeel:
        return
    script = []
    for group, entries in lookandfeel.items():
        if "/" not in group:
            continue  # [Wallpaper] and friends are handled below
        cfg, section = group.split("/", 1)
        for key, value in entries.items():
            script.append(f"kwriteconfig6 --file {shlex.quote(cfg)} --group {shlex.quote(section)} "
                          f"--key {shlex.quote(key)} {shlex.quote(str(value))}")
    general = lookandfeel.get("kdeglobals/General", {})
    if "ColorScheme" in general:
        script.append(f"plasma-apply-colorscheme {shlex.quote(general['ColorScheme'])}")
    theme = lookandfeel.get("plasmarc/Theme", {}).get("name")
    if theme:
        script.append(f"plasma-apply-desktoptheme {shlex.quote(theme)}")
    wallpaper = lookandfeel.get("Wallpaper", {}).get("Image")
    if wallpaper:
        # The image wallpaper picks images_dark by itself when the scheme is
        # dark, but only for a wallpaper it has not cached before: ask for the
        # right folder outright.
        # The largest picture in the folder, whatever its name and format
        # (XPLuna has one 1920x1080.png, the others JPEGs).
        folder = "images_dark" if s["mode"] == "dark" else "images"
        pictures = shlex.quote(f"/usr/share/wallpapers/{wallpaper}/contents/{folder}")
        script.append(f'pic=$(ls -S {pictures}/* 2>/dev/null | head -n1); '
                      f'[ -n "$pic" ] && plasma-apply-wallpaperimage "$pic"')
    decoration = lookandfeel.get("kwinrc/org.kde.kdecoration2", {})
    # The Alt+Tab switcher (T58) is KWin's kwinrc [TabBox] LayoutName. The style
    # applier writes it, but over ssh its first step (plasma-apply-lookandfeel)
    # fails and stops the plan, so this tool writes the style's apply.tabbox
    # itself - as it does for the decoration's theme name below.
    tabbox = style_block(s["family"], s["variant"], s["mode"], "apply").get("tabbox", {})
    if tabbox.get("layout"):
        script.append(f"kwriteconfig6 --file kwinrc --group TabBox --key LayoutName "
                      f"{shlex.quote(tabbox['layout'])}")
    if "showDesktop" in tabbox:
        script.append(f"kwriteconfig6 --file kwinrc --group TabBox --key ShowDesktopMode "
                      f"{'1' if tabbox['showDesktop'] else '0'}")
    if "theme" in decoration:
        script.append(f"kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme "
                      f"{shlex.quote(decoration['theme'])}")
        if decoration["theme"].startswith("__aurorae__svg__"):
            script.append(f"/usr/lib/x86_64-linux-gnu/libexec/plasma-apply-aurorae "
                          f"{shlex.quote(decoration['theme'])} >/dev/null 2>&1")
        # Aurorae reloads by itself; a switch to another decoration library
        # (SMOD, Breeze) needs KWin to reread kwinrc.
        script.append("qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || "
                      "dbus-send --session --dest=org.kde.KWin --type=method_call /KWin org.kde.KWin.reconfigure")
    ssh(name, "; ".join(script) if script else "true", check=False)
    # Plasma caches every theme's SVGs per theme name, and KIconLoader caches
    # icons per theme: without clearing both a switched style keeps drawing the
    # previous panel background and the previous style's icons. KWin holds
    # QIcons of its own (the Alt+Tab switcher and other KWin windows draw
    # them): it rereads the theme only when told, so plasma-changeicons does
    # that after the keys are written - otherwise a new style's switcher keeps
    # showing the previous style's icons.
    ssh(name, "rm -rf ~/.cache/plasma-svgelements* ~/.cache/icon-cache.kcache", check=False)
    icons_theme = lookandfeel.get("kdeglobals/Icons", {}).get("Theme")
    if icons_theme:
        ssh(name, f"command -v plasma-changeicons >/dev/null && "
                  f"plasma-changeicons {shlex.quote(icons_theme)}", check=False)
    # A restart counts against systemd's start limit: a shell restarted many
    # times in a row (a shot of every Start layout is one) would fail to come
    # back at all. Reset that first, then wait until it answers again.
    ssh(name, "systemctl --user reset-failed plasma-plasmashell.service 2>/dev/null; "
              "systemctl --user restart plasma-plasmashell.service", check=False)
    wait_plasma(name)
    time.sleep(2)


def styles_installed(name):
    """Parse `pingwin-style list`: family lines, then indented variant lines."""
    out, family, active = [], None, None
    for line in ssh(name, "pingwin-style list").splitlines():
        if not line.strip():
            continue
        if not line.startswith(" "):
            family, label = line.split(None, 1)
            continue
        star = line.lstrip().startswith("*")
        variant, mode, label = line.replace("*", " ").split(None, 2)
        style = {"family": family, "variant": variant, "mode": mode, "label": f"{family} {label.rsplit(None, 1)[0]}"}
        out.append(style)
        if star:
            active = style
    return out, active


def apply(name, s):
    print(f"== {s['family']}/{s['variant']}/{s['mode']}", flush=True)
    # An idle VM may have locked its screen: every shot would be the lock screen.
    ssh(name, "sudo -n loginctl unlock-sessions", check=False)
    ssh(name, f"pingwin-style apply --family {shlex.quote(s['family'])} "
              f"--variant {shlex.quote(s['variant'])} --mode {shlex.quote(s['mode'])}")
    PANEL["family"] = s["family"]
    apply_visuals(name, s)
    time.sleep(6)  # plasmashell reloads the theme, KWin the decoration
    read_panel(name)


# ---------- scenes ----------
# Each takes (qmp, (W, H)) and leaves the screen in the state to shoot.

def widget_box(widget):
    """The widget's (x, y, width, height) inside the panel, in device pixels."""
    return tuple(v * PANEL["scale"] for v in WIDGETS[widget])


def widget_xy(widget, scr):
    """The widget's point on the screen, wherever the panel is (TB-012).

    WIDGETS holds the applet's geometry inside the panel; a panel is not always
    at the bottom any more: at the top its origin is the screen's, on the right
    edge its left side is the screen's width less the panel's thickness.
    """
    x, y, w, h = widget_box(widget)
    edge = PANEL["edge"]
    if edge == "top" or edge == "left":
        return round(x + w / 2), round(y + h / 2)
    if edge == "right":
        return round(scr[0] - PANEL["height"] + x + w / 2), round(y + h / 2)
    return round(x + w / 2), round(scr[1] - PANEL["height"] + y + h / 2)


def desktop(q, scr):
    # A clean desktop starts from an empty bin, as Windows' does (T52).
    empty_trash(VM["name"])
    q.move(scr[0] // 2, scr[1] // 3, scr)


# ---------- the two system icons of the desktop (T52) ----------

# The cells the desktop's icons sit in, at the stand's 100 % and 48 px icons:
# "Recycle Bin" in the first, the computer in the second below it. The row is
# the icon's middle, in device pixels.
DESK_ICON = {"cell": (74, 91), "trash": 0, "computer": 1}


def desk_icon_point(scr, which):
    cell_w, cell_h = DESK_ICON["cell"]
    row = DESK_ICON[which]
    return cell_w // 2, cell_h // 2 + row * cell_h


def empty_trash(name):
    """An empty Recycle Bin, the state its icon and its menu start from."""
    ssh(name, 'mkdir -p "$HOME/.local/share/Trash/files" "$HOME/.local/share/Trash/info"; '
              'find "$HOME/.local/share/Trash/files" -mindepth 1 -maxdepth 1 -exec rm -rf {} +; '
              'find "$HOME/.local/share/Trash/info" -mindepth 1 -maxdepth 1 -delete')
    time.sleep(1.5)


def fill_trash(name):
    """One file in the bin: the full icon and "Empty Recycle Bin" enabled."""
    ssh(name, 'mkdir -p "$HOME/.local/share/Trash/files"; '
              'echo T52 > "$HOME/.local/share/Trash/files/desktop-icons-t52.txt"')
    time.sleep(1.5)


def set_desktop_icon(name, key, on):
    """One of the two icons on the desktop, as the settings window's switch
    does it (T52): the containment's own key in the shell's appletsrc, which it
    reads at a start - `pingwin-style apply` writes the same key, so the next
    style's apply puts the style's own default back."""
    ssh(name, "kwriteconfig6 --file plasma-io.gitgud.wackyideas.desktop-appletsrc "
              "--group Containments --group 1 --group General "
              f"--key {key} {'true' if on else 'false'}")
    restart_shell(name)


def desk_icon_menu(q, scr, which):
    """The menu of one of the desktop's own icons (MENU-TRASH, T52): the right
    click opens it and the pointer goes off it, as with the desktop's menu."""
    x, y = desk_icon_point(scr, which)
    q.click(x, y, scr, button="right")
    time.sleep(0.8)
    q.move(scr[0] * 2 // 3, scr[1] // 2, scr)
    time.sleep(0.4)


def desktop_trash_menu(q, scr):
    empty_trash(VM["name"])
    desk_icon_menu(q, scr, "trash")


def desktop_trash_menu_full(q, scr):
    fill_trash(VM["name"])
    desk_icon_menu(q, scr, "trash")


def desktop_trash_question(q, scr):
    """The question Windows asks before the bin is emptied (T52 round 2): the
    right click, then the menu's second row ("Empty Recycle Bin") - the rows of
    the menu are not the same height in every style. Escape answers "No", so
    the bin keeps its file and the next scene starts as this one did."""
    fill_trash(VM["name"])
    x, y = desk_icon_point(scr, "trash")
    q.click(x, y, scr, button="right")
    time.sleep(0.9)
    row = {"xp": 26, "7": 26, "10": 32, "11": 32}.get(PANEL["family"], 28)
    q.click(x + 60, y + 10 + row + row // 2, scr)
    time.sleep(2.0)
    AFTER["esc"] = True


def desktop_computer_menu(q, scr):
    # 10 and 11 have the computer switched off on a clean desktop (DESK-001,
    # T52 round 2): the scene switches it on first, as the settings window's
    # "This PC" box does. The next style's apply writes the style's own default
    # back, and the desktop scene of 10/11 is shot before this one.
    if PANEL["family"] in ("10", "11"):
        set_desktop_icon(VM["name"], "showComputerIcon", True)
        time.sleep(1.5)
    desk_icon_menu(q, scr, "computer")


def start_layout(q, scr, layout):
    set_start_layout(VM["name"], layout)
    start(q, scr)
    time.sleep(1.4)


def start_xp(q, scr):
    """Start in its XP layout (two columns), whatever the style's own is."""
    start_layout(q, scr, "xp")


def start_seven(q, scr):
    """Start in its 7 layout (the dash), whatever the style's own is."""
    start_layout(q, scr, "seven")


def start_ten(q, scr):
    """Start in its 10 layout (strip, list, tiles), whatever the style's own is."""
    start_layout(q, scr, "ten")


def start_eleven(q, scr):
    """Start in its 11 layout (pinned grid, recent), whatever the style's own is."""
    start_layout(q, scr, "eleven")


def start_classic(q, scr):
    """Start in the classic single column (ST-016, T29), whatever the style's own is."""
    start_layout(q, scr, "classic")


def start_classic_programs(q, scr):
    """The classic menu with "Programs" open as a cascade of its own window (T29).

    The rows are walked by the keyboard rather than clicked: how many pinned
    programs the stand has decides where the column's items start, while the
    eight items below them are fixed - Up from nothing selects the last one
    ("Shut Down...") and seven more land on "Programs", wherever it begins.
    Right opens its cascade.
    """
    set_start_layout(VM["name"], "classic")
    q.move(scr[0] // 2, scr[1] // 3, scr)
    q.key("meta_l")
    time.sleep(1.4)
    for _ in range(8):
        q.key("up")
        time.sleep(0.15)
    q.key("right")
    time.sleep(1.2)


# The search of each layout (ST-002): the same typing as start-search, in the
# layout the scene names. The results replace the list of every one of the four
# menus (T28).

def start_search_layout(q, scr, layout):
    set_start_layout(VM["name"], layout)
    start_search(q, scr)


def start_search_xp(q, scr):
    start_search_layout(q, scr, "xp")


def start_search_seven(q, scr):
    start_search_layout(q, scr, "seven")


def start_search_ten(q, scr):
    start_search_layout(q, scr, "ten")


def start_search_eleven(q, scr):
    start_search_layout(q, scr, "eleven")


def start_search_classic(q, scr):
    start_search_layout(q, scr, "classic")


def start_hover(q, scr):
    q.move(*widget_xy(START, scr), scr)


# ---------- the power menu with updates ready (T23, UPD-002) ----------
# PackageKit's prepared offline update is the state the two extra items hang
# on: with /var/lib/PackageKit/prepared-update there, UpdatePrepared is true
# at once (the daemon watches the file), and the power menu offers "Обновить
# и завершить работу" / "Обновить и перезагрузить". Without it the menu is
# the one every other scene shows. Both scenes read PackageKit's own file
# rather than a stand-only switch; the scene removes it again after the shot.

def set_updates(name, on):
    """Put PackageKit into "updates prepared for the next boot" (T23)."""
    ssh(name, ("sudo -n touch /var/lib/PackageKit/prepared-update" if on
               else "sudo -n rm -f /var/lib/PackageKit/prepared-update"), check=False)
    time.sleep(1.2)


def open_power_menu(q, scr, updates=False):
    """Open the style's own power list, wherever that style keeps it.

    XP has no separate list: with updates prepared its "Выключение" opens
    Windows XP's own "Выключить компьютер" window, whose Turn Off button then
    carries "Установка обновлений и выключение"; without them the button shuts
    the computer down at once, so the shot is the menu itself. 7 opens the list
    from the arrow beside its power button (on hover), 10 from the arrow beside
    the power row of the strip, 11 from the arrow beside the power button at the
    foot of the window.
    """
    family = PANEL.get("family")
    start(q, scr)
    time.sleep(1.6)
    if family == "xp" and updates:
        # The footer's Turn Off button, the second of its two.
        q.click(330, 718, scr)
        time.sleep(1.6)
    elif family == "7":
        q.move(408, 691, scr)
        time.sleep(2.0)
    elif family == "10":
        q.click(39, 701, scr)
        time.sleep(1.2)
    elif family == "11":
        q.click(927, 674, scr)
        time.sleep(1.2)
    # Off the row again: a tool tip of the row under the pointer would be in
    # the shot.
    q.move(scr[0] * 3 // 4, scr[1] // 4, scr)


def power_menu(q, scr):
    """The power menu while PackageKit has updates prepared for the next boot:
    "Обновить и завершить работу" and "Обновить и перезагрузить" (T23); in XP
    the "Выключить компьютер" window with its update caption."""
    set_updates(VM["name"], True)
    open_power_menu(q, scr, updates=True)


def power_menu_plain(q, scr):
    """The same menu without prepared updates: as it was before T23 (QUIET)."""
    set_updates(VM["name"], False)
    open_power_menu(q, scr)


# ---------- the windows T15 added ----------

def run_dialog(q, scr):
    """Win+R: Windows' Run window in the bottom left corner (KEY-007)."""
    q.key("meta_l", "r")
    time.sleep(1.6)


def shutdown_dialog(q, scr):
    """Alt+F4 on the clean desktop: the shutdown window (KEY-036)."""
    q.key("alt", "f4")
    time.sleep(2.0)


def start(q, scr):
    q.click(*widget_xy(START, scr), scr)


# Where the last row of the desktop menu sits under the click that opened it,
# in each style's own menu (measured on the stand, 1366x768): XP's menu is
# shorter than the others, and 7's icon rows are a little taller than 10's.
COLOUR_ROW = {"xp": 161, "7": 209, "10": 213, "11": 213}


def colour_window(q, scr):
    """The colour window of T32 (COL-007): the desktop menu's last row,
    "Personalize" (7, 10, 11) or "Properties" (XP), opens Windows' own colour
    window of the style."""
    x = scr[0] * 2 // 3
    y = scr[1] // 3
    q.click(x, y, scr, button="right")
    time.sleep(0.9)
    # The menu is ours (T06) and answers no key: the row is clicked, the way a
    # person clicks it. The menu opens with its top at the click's y, and the
    # last row - "Personalize", "Properties" in XP - sits COLOUR_ROW down.
    q.click(x + 30, y + COLOUR_ROW.get(PANEL.get("family"), 210), scr)
    time.sleep(4.0)


def colour_red(q, scr):
    """The accent red, as the colour window writes it, seen on the Start menu
    (T32, COL-004): the tiles of 10 and 11 and the glass of 7 are Windows'
    own places of the accent. The loop puts the style's accent back after the
    shot."""
    # The style's own Start menu, not a layout a scene left behind: the accent
    # shows on 10's tiles and 11's buttons, which the other layouts do not
    # draw.
    set_start_layout(VM["name"], "auto")
    set_accent(VM["name"], RED)
    time.sleep(1.2)
    start(q, scr)
    time.sleep(1.6)


# ---------- the taskbar on its other edges (TB-012) ----------
# Each of these puts the panel on one edge first (as the taskbar settings do)
# and leaves it there; the loop puts it back at the bottom after the shot.

def desktop_top(q, scr):
    """The desktop with the taskbar at the top."""
    set_panel_edge(VM["name"], "top")
    desktop(q, scr)


def desktop_left(q, scr):
    """The desktop with the taskbar on the left."""
    set_panel_edge(VM["name"], "left")
    desktop(q, scr)


def desktop_right(q, scr):
    """The desktop with the taskbar on the right."""
    set_panel_edge(VM["name"], "right")
    desktop(q, scr)


def start_top(q, scr):
    """Start out of a taskbar at the top: directly below the panel."""
    set_panel_edge(VM["name"], "top")
    start(q, scr)
    time.sleep(1.2)


def start_left(q, scr):
    """Start out of a taskbar on the left: to the right of it, at the top."""
    set_panel_edge(VM["name"], "left")
    start(q, scr)
    time.sleep(1.2)


def start_right(q, scr):
    """Start out of a taskbar on the right: to the left of it, at the top."""
    set_panel_edge(VM["name"], "right")
    start(q, scr)
    time.sleep(1.2)


def taskbar_small(q, scr):
    """Windows' small taskbar buttons (TB-015): a lower bar with a window on it.

    The switch itself is in the taskbar settings window; the scene writes the
    panel's key, which the panel follows the same way the window's Apply does.
    """
    set_small_buttons(VM["name"], True)
    open_dolphin()
    q.move(scr[0] // 2, scr[1] // 3, scr)


def start_menu_rclick(q, scr):
    """Right click on the Start button: Windows' menu of system tools (MENU-START)."""
    q.click(*widget_xy(START, scr), scr, button="right")
    time.sleep(1.0)


def start_properties(q, scr):
    """The Start menu's last item: the taskbar properties window on its "Start
    Menu" tab (ST-015, T27).

    The window is the panel's; the right click on Start asks it to open there.
    The menu sits above the button's top edge (StartMenu.qml), and its rows are
    1.6 grid units high (Kirigami's 18 px), so the last one is a row's height
    above the panel.
    """
    q.click(*widget_xy(START, scr), scr, button="right")
    time.sleep(0.9)
    x = (WIDGETS[START][0] + 40) * PANEL["scale"]
    y = scr[1] - PANEL["height"] - 16
    q.click(x, y, scr)
    time.sleep(1.5)


# ---------- the right click on a program of Start (ST-008, T54) ----------
# The scenes of T54 right click a program of the menu's own list. XP's and 11's
# menus list what the person pinned to Start, and this stand has nothing pinned
# (the favourites live in KActivities, not in the applet's key: a config write
# does not reach them), so those two open the whole list first - Windows' "Все
# программы" - and the click is on its first row.
ALL_APPS = {"xp": [(60, 668)], "11": [(893, 110)]}

# Where a program's row of each style's own Start menu is (1366x768): XP and the
# classic column list their programs at the top of their list, 7's dash in its
# frequently used list, 10's list under the strip, and 11's pinned programs in
# the first cell of its grid.
PROGRAM_ROW = {
    "xp": [(84, 371)],
    "7": [(80, 628)],
    "10": [(84, 165)],
    "11": [(630, 195)],
    "classic": [(70, 300)],
}

# 7's dash is a window of its own that is made once and comes back empty after a
# style change at run time ("trying to show an empty dialog", and no menu shows);
# a restarted shell draws it. One restart per 7 style is enough.
DASH = {"restarted": False}


def ensure_start_menu_window(name, family):
    if family != "7":
        DASH["restarted"] = False
        return
    if not DASH["restarted"]:
        restart_shell(name)
        DASH["restarted"] = True
        # The panel's applets come back a while after plasmashell answers; a
        # click on the orb before that lands on nothing.
        time.sleep(10.0)


def open_program_menu(q, scr):
    """Start, then Windows' right click on a program of the menu (ST-008, T54):
    the menu of that program opens at the pointer."""
    ensure_start_menu_window(VM["name"], PANEL.get("family"))
    # An Esc first: the dash of 7 is a window of its own and a click on the
    # Start button toggles it, so a menu left "open" by the scene before this
    # one would make this click close it instead of opening it.
    q.key("esc")
    time.sleep(0.4)
    start(q, scr)
    time.sleep(2.0)
    for x, y in ALL_APPS.get(PANEL.get("family"), []):
        q.click(x, y, scr)
        time.sleep(1.0)
    # A menu of a style whose Start menu is a window of its own (7's dash) needs
    # a moment before it is on screen; a right click earlier lands on the
    # desktop and opens its menu instead.
    time.sleep(3.0)
    for x, y in PROGRAM_ROW.get(PANEL.get("family"), []):
        q.click(x, y, scr, button="right")
    time.sleep(1.5)


def start_app_menu(q, scr):
    """The right click menu of a program in the Start menu, as the style has it:
    XP and 7 "Открыть"/pins/"Свойства", 10 and 11 "Закрепить на начальном
    экране"/"Дополнительно"/"Удалить" (T54)."""
    open_program_menu(q, scr)


def start_app_menu_more(q, scr):
    """The "Дополнительно" cascade of that menu (T54).

    Only 10's and 11's menus have that row; in XP, 7 and the classic column the
    shot is the menu itself, as the sheet says.

    The menu's top is the click's own y; its rows are 30 px high, so the second
    one - "Дополнительно" - is half a row further down.
    """
    open_program_menu(q, scr)
    if PANEL.get("family") in ("10", "11"):
        # The keys reach the menu (it takes the focus): Down to the second row,
        # "Дополнительно", and Right for its cascade. A click cannot: the menu
        # is a window of its own and its rows sit where the style puts them.
        q.key("down")
        time.sleep(0.3)
        q.key("down")
        time.sleep(0.3)
        q.key("right")
        time.sleep(1.2)
    else:
        q.move(scr[0] * 3 // 4, scr[1] // 4, scr)


# ---------- the places of the Start menu (ST-018, T30) ----------
# Where the first place of each style's own menu is, once the menu is open: XP's
# two-column menu and 7's dash have their columns there, 10's strip is opened
# with its "≡" row first, and 11's row of folders sits at the foot of the window
# to the left of the power button.
PLACE_ROW = {
    "xp": [(280, 348)],
    "7": [(320, 233)],
    "10": [(27, 147), (70, 559)],
    "11": [(851, 677)],
}


def open_place_row(q, scr):
    """A click on the "Документы" place of the style's own menu."""
    for x, y in PLACE_ROW.get(PANEL.get("family"), []):
        q.click(x, y, scr)
        time.sleep(1.2)
    # Off the row again: the menu shows a tool tip for the row under the
    # pointer, and in 7's dash it covered the cascade's own rows on the shot.
    q.move(scr[0] * 3 // 4, scr[1] // 4, scr)


def start_places_link(q, scr):
    """"Документы" as a link (ST-018, T30): the menu of the style, the places
    written down as the settings window writes them, every one of them a link."""
    set_start_places(VM["name"], ["documents=link", "pictures=link"])
    start(q, scr)
    time.sleep(1.4)


def start_places_menu(q, scr):
    """"Документы" as a menu: its folder's own contents, opened beside the row."""
    set_start_places(VM["name"], ["documents=menu", "pictures=link"])
    start(q, scr)
    time.sleep(1.6)
    open_place_row(q, scr)
    time.sleep(3.0)


def start_places_hidden(q, scr):
    """The same menu with every place of the setting not shown."""
    set_start_places(VM["name"], [place + "=hidden" for place in
                                  ("documents", "pictures", "music", "downloads", "computer",
                                   "controlpanel", "network", "run")])
    start(q, scr)
    time.sleep(1.4)


def start_places_classic(q, scr):
    """"Документы" as a menu in the classic column: the row is walked to with
    the keyboard (a click on a cascade's own row is not reliable on Wayland) and
    Right opens its folder beside it (T29, T30)."""
    set_start_places(VM["name"], ["documents=menu"])
    set_start_layout(VM["name"], "classic")
    q.move(scr[0] // 2, scr[1] // 3, scr)
    q.key("meta_l")
    time.sleep(1.4)
    # From nothing, the first Up selects the last row ("Shut Down..."), and six
    # more land on "Documents": Log Off, Run, Help, Find, Settings, Documents.
    # The gap matters: at 0.15 s Qt drops keys and the menu stopped one row
    # short, on "Settings" (checked row by row on the stand).
    for _ in range(7):
        q.key("up")
        time.sleep(0.25)
    q.key("right")
    time.sleep(2.0)


def start_flag_only(q, scr):
    """T45: the narrow XP button with only the flag on it, after a shell
    restart (the setting has to stick, not only redraw)."""
    if not FACE["written"]:
        set_start_face(VM["name"], "flag")
        restart_shell(VM["name"])
    time.sleep(1.5)


def start_button(q, scr):
    """ST-019: a picture of the user's own on the Start button. The key is
    written once per run and left in place: every style after this one applies
    its own (a full style change) and still shows the picture, which is what
    "a style change keeps it" means (STY-022)."""
    if not BUTTON["written"]:
        set_start_button(VM["name"], BUTTON["file"])
    desktop(q, scr)


def start_key(q, scr):
    """Press and release Win: the Start menu opens (KEY-001).

    With X-Plasma-Provides in our SevenStart metadata.json plasmashell's
    "activate application launcher" action finds our applet, so a single Meta
    press gets here. The pointer is parked off the panel first, so the shot is
    of the menu, not of a tooltip.
    """
    q.move(scr[0] // 2, scr[1] // 3, scr)
    q.key("meta_l")
    time.sleep(1.2)


def start_type(q, scr):
    """Win, then type: the letters go into the Start menu's search box (KEY-009).

    Typed one key at a time, as a person would: the menu has to be up and the
    search field focused before the first letter lands.
    """
    q.move(scr[0] // 2, scr[1] // 3, scr)
    q.key("meta_l")
    time.sleep(1.0)
    for ch in "konsole":
        q.key(ch)
        time.sleep(0.08)
    time.sleep(1.0)


def start_allapps(q, scr):
    """Windows 11's "All apps": Start, then the list's button (ST-006).

    The button sits at the window's right margin, under the search field. The
    window is 640 px wide and centred on the screen, its side margin 32 (T10),
    so the button's row is 88 px below the window's top and the button ends 32
    px from its right edge.
    """
    q.move(scr[0] // 2, scr[1] // 3, scr)
    q.key("meta_l")
    time.sleep(1.4)
    x0 = (scr[0] - 640) // 2
    y0 = scr[1] - PANEL["height"] - 12 - min(720, scr[1] - PANEL["height"] - 24)
    q.click(x0 + 640 - 32 - 50, y0 + 88 + 14, scr)
    time.sleep(1.0)


def start_search(q, scr):
    """Win, then "kon": the results in place of the menu, the first row selected (ST-002).

    The same typing as start_type, a shorter word: Windows 10 keeps the best
    matches of the query at the top of the menu itself (T09).
    """
    q.move(scr[0] // 2, scr[1] // 3, scr)
    q.key("meta_l")
    time.sleep(1.0)
    for ch in "kon":
        q.key(ch)
        time.sleep(0.1)
    time.sleep(1.0)


def desktop_menu(q, scr):
    """The desktop menu, shut but for itself: the right click, then the pointer
    off the menu, or the first row stays lit and its submenu opens (Windows
    lights a row only once the pointer moves onto it)."""
    x = scr[0] * 2 // 3
    y = scr[1] // 3
    q.click(x, y, scr, button="right")
    time.sleep(0.6)
    q.move(x - 60, y + 40, scr)
    time.sleep(0.4)


def desktop_menu_view(q, scr):
    """The desktop menu with its first submenu open ("Вид" in 7/10/11, the
    "Упорядочить значки" of XP).

    The menu is ours (T06) and opens its submenus under the pointer, as Windows
    does: the pointer comes to the first row from above the menu's edge - the
    way a hand enters it - and the scene waits for the submenu. The menu's top
    edge sits at the click's y (Qt lifts the popup ten pixels, and the menu asks
    for ten lower), so the first row's middle is some 20 px below the click: a
    pointer at y + 12 sat on the menu's border, lit no row, and no submenu
    opened in 7, 10 or 11 (T06 round 3)."""
    x = scr[0] * 2 // 3
    y = scr[1] // 3
    q.click(x, y, scr, button="right")
    time.sleep(0.8)
    q.move(x + 30, y + 6, scr)
    time.sleep(0.2)
    q.move(x + 30, y + 24, scr)
    time.sleep(1.2)


def panel_menu(q, scr):
    """Right click on the empty part of the panel: the taskbar settings."""
    x = scr[0] // 2
    y = scr[1] - PANEL["height"] // 2
    q.click(x, y, scr, button="right")
    time.sleep(0.8)


def taskbar_settings(q, scr):
    """The panel's menu, then "Taskbar settings…": the window with the options."""
    # Three quarters across: empty taskbar in every style, while the middle of
    # 11's bar is its centred group of icons (a right click there opened Start).
    x = scr[0] * 3 // 4
    y = scr[1] - PANEL["height"] // 2
    q.click(x, y, scr, button="right")
    time.sleep(0.9)
    # The mnemonic is no use - the menu is translated ("Свойства" in XP and 7,
    # "Параметры панели задач" in 10 and 11); Up from nothing selects the last
    # item, and with the taskbar locked (the styles' default) ours is the last
    # one: Plasma's "Open Panel Configuration" is hidden.
    q.key("up")
    time.sleep(0.2)
    q.key("ret")
    time.sleep(1.4)


def taskbar_settings_start(q, scr):
    """The property sheet's second tab (T13): Ctrl+Tab moves from "Taskbar" to
    "Start Menu" (XP and 7). 10's and 11's page answers no key for its two tabs
    (the second one came with T30, when the Start page got the places and the
    button's picture), so there the tab is clicked: the window is placed the
    same way in both styles, the tab at its top left."""
    taskbar_settings(q, scr)
    if PANEL.get("family") in ("10", "11"):
        q.click(566, 66, scr)
        time.sleep(1.0)
        return
    q.key("ctrl", "tab")
    time.sleep(0.8)


def window_geometry(name, caption_part):
    """(x, y, width, height) of the window whose caption holds caption_part.

    KWin's scripting API reads a window's frame geometry (writing it is not
    possible from its scripting engine, which has no Qt.rect), and the script's
    print() lands in the journal. A scene that has to click inside a window of
    our own uses this: the window's place on the screen depends on its size, so
    a click at a fixed spot of the screen would miss after any change of it.
    """
    script = ("const ws = workspace.windowList ? workspace.windowList() : workspace.clientList();"
              "for (let i = 0; i < ws.length; i++) { const w = ws[i];"
              f" if (String(w.caption).indexOf({json.dumps(caption_part, ensure_ascii=False)}) >= 0) {{"
              " const g = w.frameGeometry;"
              " print(\"ATP-GEO \" + g.x + \" \" + g.y + \" \" + g.width + \" \" + g.height); } }")
    ssh(name, "printf '%s\\n' " + shlex.quote(script) + " > /tmp/atp-geometry.js; "
              "qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript /tmp/atp-geometry.js >/dev/null; "
              "qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start")
    time.sleep(1.0)
    out = ssh(name, 'journalctl --user -o cat --since "-20s" 2>/dev/null | grep "ATP-GEO " | tail -1')
    # Wayland answers frame geometry in fractions (0, 368.453125, ...): take
    # the whole pixels.
    m = re.search(r"ATP-GEO (-?\d+(?:\.\d+)?) (-?\d+(?:\.\d+)?) (-?\d+(?:\.\d+)?) (-?\d+(?:\.\d+)?)", out)
    if not m:
        sys.exit(f"window_geometry: no window \"{caption_part}\" on {name}")
    return tuple(int(float(v)) for v in m.groups())


# Where "Customize…" (XP, 7) / the "Select which icons…" link (10, 11) sits
# inside the taskbar settings window, in pixels from its top left corner: the
# property sheet puts the button at the right end of the notification area's
# group, the settings page the link under its switch. Measured on the stand's
# shots (the window's own size and place come from window_geometry()).
CUSTOMIZE_LINK = {
    "xp": (484, 289),
    "7": (490, 363),
    "10": (120, 387),
    "11": (120, 381),
}


def notification_settings(q, scr):
    """The notification area's icons window (T13): Windows opens it from the
    "Customize…" button of the properties sheet / the "Select which icons…"
    link of the settings page, and so does this scene.

    The click goes by the window's own geometry, which KWin's scripting API
    reads: the sheet's place depends on its size, and its size on the style.
    """
    taskbar_settings(q, scr)
    x, y, w, h = window_geometry(VM["name"], "панели задач")
    dx, dy = CUSTOMIZE_LINK.get(PANEL.get("family"), CUSTOMIZE_LINK["7"])
    q.click(x + dx, y + dy, scr)
    time.sleep(1.6)


def open_dolphin():
    """Dolphin in the home folder: a Qt widgets window, drawn by our QStyle."""
    ssh(VM["name"], "pkill -x dolphin; (setsid dolphin --new-window ~ >/dev/null 2>&1 &)", check=False)
    time.sleep(4)
    # Dolphin remembers its geometry from one run to the next, so a scene that
    # maximized it in an earlier run (explorer-max) would leave the next run's
    # explorer scene with a maximized window - and panelcheck then compares the
    # window's bottom edge above the taskbar instead of the desktop.
    set_dolphin_maximized(VM["name"], False)
    # ... and a window that an earlier snap scene left in a half, so the shots
    # that expect the usual window above the taskbar get it (T57).
    untile(VM["name"], "Dolphin")
    time.sleep(1.0)


def explorer(q, scr):
    open_dolphin()
    q.move(scr[0] - 10, scr[1] // 3, scr)


def set_dolphin_maximized(name, maximized=True):
    """Maximize (or restore) every Dolphin window through KWin's scripting API.

    The Maximize shortcut (Meta+PgUp) is a toggle, and Dolphin remembers its
    geometry from one run to the next: after a run that left it maximized the
    next scene's key press *restored* it again, and the shot was a plain window.
    `setMaximize(vertical, horizontal)` says what is wanted instead of flipping.
    """
    state = "true" if maximized else "false"
    script = ("const w = workspace.activeWindow;"
              f" if (w && String(w.resourceClass).toLowerCase().includes('dolphin')) {{ w.setMaximize({state}, {state}); }}")
    ssh(name, "printf '%s\\n' " + shlex.quote(script) + " > /tmp/atp-maximize.js; "
              "qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript /tmp/atp-maximize.js >/dev/null; "
              "qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start")


def explorer_newfolder(q, scr):
    """Ctrl+Shift+N in the explorer: the new folder's dialog, its name field
    filled and selected (FKEY-006). Windows puts the field straight into the
    view; Dolphin asks in a small window - the same result, one Enter away."""
    open_dolphin()
    # a click into the view first: the scene may follow one that left the focus
    # in a panel or the address bar
    q.click(scr[0] // 2, scr[1] // 3, scr)
    time.sleep(0.4)
    q.key("ctrl", "shift", "n")
    time.sleep(1.0)


def explorer_max(q, scr):
    """Dolphin maximized: the title bar of a maximized window (T33).

    The window is maximized with KWin's scripting API, not with the toggle
    shortcut: a scene has to end in the same state however the last run left
    Dolphin.
    """
    open_dolphin()
    set_dolphin_maximized(VM["name"])
    time.sleep(1.2)
    q.move(scr[0] // 2, scr[1] // 3, scr)


def explorer_menu(q, scr):
    """The context menu of Dolphin's view: menu items, mnemonics, shortcuts."""
    open_dolphin()
    # Dolphin opens in the middle; the lower part of its view is empty space.
    q.click(scr[0] // 2, scr[1] * 2 // 3, scr, button="right")
    time.sleep(0.8)


def explorer_close(q, scr):
    """The pointer on the frame's Close button: it reddens, as in Windows.

    Dolphin opens in the middle at the stand's size; its top right corner is
    216 px left of the screen's edge and 112 px down, the Close button's centre
    19 px in from that corner (measured on the reference Windows 10 and 11).
    """
    open_dolphin()
    q.move(scr[0] - 235, 133, scr)
    time.sleep(1.0)


def clock(q, scr):
    q.click(*widget_xy(CLOCK, scr), scr)
    time.sleep(0.4)
    q.move(scr[0] // 2, scr[1] // 3, scr)  # keep the pointer off the popup


def task_button(q, scr, shift=False):
    """Right click on the task button of a running Dolphin (MENU-TB-B, MENU-WIN).

    The tasks applet fills the rest of the panel and its buttons start at the
    applet's left edge - not at its right one; Dolphin is the only window reset()
    leaves open, so its button is the first (and only) one there. Clicking 20 px
    into the applet lands on that button whatever its width (an icon only button
    is as wide as the panel is high, one with a label much wider).
    """
    open_dolphin()
    read_panel(VM["name"])  # the applet's width follows its buttons
    x, y, w, h = widget_box("io.gitgud.wackyideas.seventasks")
    q.click(round(x + 20), round(scr[1] - PANEL["height"] + y + h / 2), scr,
            button="right", modifiers=["shift"] if shift else ())
    time.sleep(1.0)


def window_menu(q, scr):
    """Alt+Space: Windows' window menu at the window's top-left corner, wholly
    on the screen (KEY-037).

    The menu is the system's: a program that binds Alt+Space itself would take
    the key first (Kate's quick open does), so the explorer is the window here.
    """
    open_dolphin()
    q.click(scr[0] // 2, scr[1] // 3, scr)
    time.sleep(0.6)
    q.key("alt", "spc")
    time.sleep(1.2)


def untile(name, caption_part):
    """Put a window back to its restored size if an earlier run left it tiled.

    KWin remembers a window's geometry from one run to the next - a snapped
    half among them - and setMaximize(false, false) is the way back to the
    geometry it had before the tile (the same call open_dolphin() makes for a
    window that was left maximized).
    """
    script = ("const ws = workspace.windowList();"
              "for (let i = 0; i < ws.length; i++) { const w = ws[i];"
              f" if (String(w.caption).indexOf({json.dumps(caption_part, ensure_ascii=False)}) >= 0) {{"
              " w.setMaximize(false, false); } }")
    ssh(name, "printf '%s\n' " + shlex.quote(script) + " > /tmp/atp-untile.js; "
              "qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript /tmp/atp-untile.js >/dev/null; "
              "qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start")
    time.sleep(0.8)


def drag_to_edge(q, scr, x, y, w, h, edge_x, edge_y):
    """Drag the window by its caption to the edge and keep the button down."""
    # Just right of the icon: pressing the icon itself opens the window menu
    # instead of moving the window. The pointer stops 20 px from the edge -
    # the border KWin takes the window as wanting the half - and the window's
    # left edge then lands on the screen's.
    q.move(x + 26, y + 16, scr)
    time.sleep(0.4)
    q.button(True)
    time.sleep(0.4)
    steps = 10
    for i in range(steps):
        q.move(round(x + 26 - (x + 26 - edge_x) * (i + 1) / steps),
               round(y + 16 + (edge_y - y - 16) * (i + 1) / steps), scr)
        time.sleep(0.1)
    q.move(edge_x, edge_y, scr)
    time.sleep(1.2)


def snap_hint(q, scr):
    """A window dragged to the left edge, the button still down (SNAP-001).

    Windows shows the half it will take as a translucent veil with a thin line
    (KWin's outline window, drawn from the Plasma theme's
    widgets/translucentbackground); in XP nothing appears at all, because
    Windows XP has no snapping and styles/xp.json turns KWin's off.

    KWin remembers KCalc's geometry from one run to the next (a snapped half
    among them), and a window's geometry cannot be set from its scripting API:
    the scene drags the window's right edge in to a third of a half first, so
    the veil is not hidden behind the window whatever size it opened with.
    """
    ssh(VM["name"], "pkill -x kcalc; sleep 1; (setsid kcalc >/dev/null 2>&1 &); sleep 3")
    x, y, w, h = window_geometry(VM["name"], "KCalc")
    if w > 500:
        # The right edge in, at mid-height: the window keeps its own height,
        # and a tile it may have opened in is left at once.
        q.move(x + w - 3, y + h // 2, scr)
        time.sleep(0.3)
        q.button(True)
        time.sleep(0.2)
        for i in range(8):
            q.move(round(x + w - 3 + (x + 360 - (x + w - 3)) * (i + 1) / 8), y + h // 2, scr)
            time.sleep(0.1)
        time.sleep(0.4)
        q.button(False)
        time.sleep(0.8)
        x, y, w, h = window_geometry(VM["name"], "KCalc")
    drag_to_edge(q, scr, x, y, w, h, 20, scr[1] // 2)
    # The shot is taken here, with the button still down; AFTER["button"] lets
    # it go once the picture is saved, as the press scenes do.
    AFTER["button"] = True


def snap_assist(q, scr):
    """A window snapped to the left half; the other half offers the rest (SNAP-002).

    Konsole and KCalc are opened first as the windows the offer lists and Kate
    last, so Kate is the active one: Meta+Left snaps it and the style's Snap
    Assist (10 and 11 only) fills the right half with the other two windows'
    thumbnails - the reviewer asked for at least two in the picture. None of
    them is used by another scene, so a half left in their own remembered size
    cannot reach the explorer shots - Dolphin is for that scene. Escape closes
    the offer so the next scene starts with the keyboard free again.
    """
    ssh(VM["name"], "pkill -x kate; pkill -x konsole; pkill -x kcalc; sleep 1; "
                   "(setsid konsole >/dev/null 2>&1 &); sleep 4; "
                   "(setsid kcalc >/dev/null 2>&1 &); sleep 3; "
                   "(setsid kate -n >/dev/null 2>&1 &); sleep 4")
    untile(VM["name"], "Kate")
    q.hold("meta_l", down=True)
    time.sleep(0.2)
    q.key("left")
    time.sleep(0.2)
    q.hold("meta_l", down=False)
    time.sleep(1.4)
    q.move(scr[0] // 3, scr[1] // 2, scr)
    time.sleep(0.6)
    AFTER["esc"] = True  # the offer takes the keyboard: Escape closes it


# notify-send is not installed on the stand, so the call goes through dbus
# directly: the same org.freedesktop.Notifications.Notify a program makes.
NOTIFY_SCRIPT = """import dbus, sys
bus = dbus.SessionBus()
i = dbus.Interface(bus.get_object("org.freedesktop.Notifications",
                                  "/org/freedesktop/Notifications"),
                   "org.freedesktop.Notifications")
i.Notify(sys.argv[1], 0, "", sys.argv[2], "", [], {}, -1, timeout=10)
"""


# T56: the notification centre's own list needs notifications of more than one
# program - Windows groups them by it, and Plasma's model does the same. The
# ids the server hands back are kept, so the scene can take its notifications
# out again and the next style's scene starts with an empty centre.
NOTIFY_MANY = """import dbus, json, sys
bus = dbus.SessionBus()
server = dbus.Interface(bus.get_object("org.freedesktop.Notifications",
                                       "/org/freedesktop/Notifications"),
                        "org.freedesktop.Notifications")
ids = []
with open("/tmp/atp-notify-ids", "w") as out:
    for app, icon, summary, body in json.loads(sys.stdin.read()):
        ids.append(int(server.Notify(app, 0, icon, summary, body,
                                     ["default", "Открыть"], {"urgency": dbus.Byte(1)},
                                     -1, timeout=60000)))
    out.write(" ".join(str(i) for i in ids))
"""


def send_notifications(messages):
    """A few notifications of different programs, as Windows' centre lists them."""
    import json
    ssh(VM["name"], "cat > /tmp/atp-notify-many.py <<'ATPPY'\n" + NOTIFY_MANY
        + "ATPPY\npython3 /tmp/atp-notify-many.py <<'ATPJSON'\n"
        + json.dumps(messages, ensure_ascii=False) + "\nATPJSON")
    time.sleep(0.6)


NOTIFY_CLOSE = """import dbus
bus = dbus.SessionBus()
server = dbus.Interface(bus.get_object("org.freedesktop.Notifications",
                                       "/org/freedesktop/Notifications"),
                        "org.freedesktop.Notifications")
try:
    ids = open("/tmp/atp-notify-ids").read().split()
except OSError:
    ids = []
for i in ids:
    server.CloseNotification(int(i))
"""


def close_notifications():
    """Take the scene's notifications out of the centre again (the ids are the
    ones the server answered the Notify calls with)."""
    ssh(VM["name"], "cat > /tmp/atp-notify-close.py <<'ATPPY'\n" + NOTIFY_CLOSE
        + "ATPPY\npython3 /tmp/atp-notify-close.py", check=False)
    time.sleep(0.4)


# The notifications of the two T56 scenes: three programs, one of them with two
# notifications, so a group has something to fold.
CENTRE_NOTIFICATIONS = [
    ["Проводник", "system-file-manager", "Копирование завершено",
     "12 файлов скопированы в папку «Документы»."],
    ["Проводник", "system-file-manager", "USB-накопитель подключён",
     "«KINGSTON» готов к работе: 14,5 ГБ свободно."],
    ["Почта", "mail-message-new", "Новое письмо",
     "Отчёт за декабрь готов к проверке."],
    ["Браузер", "applications-internet", "Загрузка завершена",
     "atp-1.2.iso — 1,4 ГБ, в папке «Загрузки»."],
]


def quick_settings(q, scr):
    """Win+A (QS-001, KEY-011): 11's quick settings, and 10's action centre -
    Windows 10 opens the same centre with this key. The tiles read the
    session's own services, so the shot waits until they have answered."""
    send_notifications(CENTRE_NOTIFICATIONS)
    q.key("meta_l", "a")
    time.sleep(3.5)
    q.move(scr[0] // 2, scr[1] // 3, scr)


def notification_center(q, scr):
    """Win+N (NOTIF-003, KEY-012): 11's calendar with the notifications under
    it; in 10 the same action centre Win+A opens, as in Windows 10."""
    send_notifications(CENTRE_NOTIFICATIONS)
    q.key("meta_l", "n")
    time.sleep(3.5)
    q.move(scr[0] // 2, scr[1] // 3, scr)


def notification_popup(q, scr):
    """A notification in the screen's bottom right corner (NOTIF-001)."""
    ssh(VM["name"], "cat > /tmp/atp-notify.py <<'ATPPY'\n" + NOTIFY_SCRIPT
        + "ATPPY\npython3 /tmp/atp-notify.py 'Проверка' 'Текст'")
    time.sleep(1.2)


def save_dialog(q, scr):
    """A program's "Save as" dialog, wholly on the screen (DLG-FILE-001).

    Kate, because it is installed on the stand and its dialog is the KDE
    frameworks' one every program gets.
    """
    ssh(VM["name"], "pkill -x kate; (setsid kate >/dev/null 2>&1 &)", check=False)
    time.sleep(6)
    q.move(scr[0] // 2, scr[1] // 3, scr)
    q.key("ctrl", "n")
    time.sleep(1.2)
    q.key("ctrl", "shift", "s")
    time.sleep(2.5)


def start_press(q, scr):
    """Start held down (T43): in 11 the four squares shrink under the press and
    spring back when it comes up, 7's orb shows its pressed frame, XP and 10 do
    not move. The button is let go after the shot (AFTER["button"])."""
    x, y = widget_xy(START, scr)
    q.move(x, y, scr)
    time.sleep(0.12)
    q.move(x, y, scr)
    time.sleep(0.15)
    q.button(True)
    AFTER["button"] = True
    time.sleep(0.5)


def task_press(q, scr):
    """The task button of a running Dolphin held down (T43): 11's icon presses
    in, 10 and 7 show their own pressed frame. Let go after the shot."""
    open_dolphin()
    read_panel(VM["name"])
    x, y, w, h = widget_box("io.gitgud.wackyideas.seventasks")
    px, py = round(x + 20), round(scr[1] - PANEL["height"] + y + h / 2)
    q.move(px, py, scr)
    time.sleep(0.12)
    q.move(px, py, scr)
    time.sleep(0.15)
    q.button(True)
    AFTER["button"] = True
    time.sleep(0.5)


def task_menu(q, scr):
    task_button(q, scr)


def task_window_menu(q, scr):
    task_button(q, scr, shift=True)


# ---------- quiet scenes (T22) ----------
# What a person sees when nothing was asked for: a new login, a restart of the
# shell, a USB stick. Each shot is taken 30 s after the session is up, long
# enough for every notifier to have had its say.

VM_ROOT = os.environ.get("VM_ROOT", os.path.expanduser("~/VMs"))
USB_IMAGE = "usb.img"


def wait_for_shell(name, timeout=240):
    """Until plasmashell is up again and its panel answers (reboot or restart)."""
    for _ in range(timeout // 2):
        time.sleep(2)
        out = ssh(name, "pgrep -x plasmashell >/dev/null && "
                        "qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript 'print(panels().length)'",
                  check=False)
        if out.strip().endswith("1"):
            return
    sys.exit(f"{name}: the shell did not come up")


def boot_id(name):
    return ssh(name, "cat /proc/sys/kernel/random/boot_id", check=False).strip()


def login(q, scr):
    """A new login: reboot, wait for the session, shoot 30 s after it is up."""
    before = boot_id(VM["name"])
    ssh(VM["name"], "sudo systemctl reboot", check=False)
    for _ in range(150):
        time.sleep(2)
        current = boot_id(VM["name"])
        if current and current != before:
            break
    wait_for_shell(VM["name"])
    time.sleep(30)


def shell_restart(q, scr):
    """A restart of plasmashell, then 30 s: no windows or notifications of its own."""
    ssh(VM["name"], "systemctl --user restart plasma-plasmashell.service", check=False)
    wait_for_shell(VM["name"])
    time.sleep(30)


def usb_stick(q):
    """A FAT image as a USB stick, plugged in under a running session."""
    path = os.path.join(VM_ROOT, VM["name"], USB_IMAGE)
    if not os.path.exists(path):
        with open(path, "wb") as f:
            f.truncate(64 * 1024 * 1024)
        subprocess.run(["mkfs.vfat", "-n", "USBSTICK", path], check=True, capture_output=True)
    for unplug in (lambda: q.cmd("device_del", id="usbstick"),
                   lambda: q.cmd("human-monitor-command", **{"command-line": "drive_del usbstick"})):
        try:
            unplug()
        except RuntimeError:
            pass  # nothing was plugged in
    q.cmd("human-monitor-command", **{"command-line": f"drive_add 0 if=none,id=usbstick,file={path},format=raw"})
    q.cmd("device_add", driver="usb-storage", drive="usbstick", id="usbstick")


def usb(q, scr):
    """A USB stick plugged in: no window over the taskbar with actions to choose."""
    usb_stick(q)
    time.sleep(6)


# What the scene must undo right after its shot, when only then is it over
# (T47's effects): `keys` are held keys main releases (released before the
# shot, the Alt+Tab switcher closes and commits the choice; never released,
# the modifier eats the next scene's keys), and `esc` closes an effect left
# open - the next scene's reset() sends its Alt+F4s into it, and once they
# land on the desktop, T15's "Выключить компьютер" ends up in that shot.
AFTER = {"keys": [], "esc": False, "button": False}


def open_effect(name):
    """Bring a QML effect of KWin up. On a GL display (run.sh, T47) they work
    as they do on a real desktop; without GL KWin cannot create their textures
    and they stay shut."""
    ssh(VM["name"], "qdbus6 org.kde.kglobalaccel /component/kwin "
                    "org.kde.kglobalaccel.Component.invokeShortcut " + shlex.quote(name), check=False)


def close_shutdown_dialog(q):
    """reset()'s Alt+F4s land on the desktop once the windows are gone, and
    T15 answers them with "Выключить компьютер": the dialog is mapped after
    reset()'s own Escs, so it is still on the desktop when the shot is taken.
    A mapped one closes on Esc (checked in style 10, T47)."""
    time.sleep(0.6)
    for _ in range(3):
        q.key("esc")
        time.sleep(0.3)


def task_view(q, scr):
    """KWin's Overview (Win+W): the desktop's thumbnail and its windows."""
    close_shutdown_dialog(q)
    open_dolphin()
    q.key("meta_l", "w")
    AFTER["esc"] = True
    time.sleep(1.5)


def grid_view(q, scr):
    """KWin's Grid View (Win+G): the desktops side by side."""
    close_shutdown_dialog(q)
    open_dolphin()
    q.key("meta_l", "g")
    AFTER["esc"] = True
    time.sleep(1.5)


def alt_tab(q, scr):
    """Alt+Tab: the style's own switcher, with the open windows while Alt is
    held (T58). Three windows of different sizes, so the list has something to
    choose between and the thumbnails differ (Konsole opens at once; a second
    Dolphin is there in case a terminal is slow to draw), and the Alt is let go
    after the shot (`AFTER["keys"]`)."""
    close_shutdown_dialog(q)
    open_dolphin()
    ssh(VM["name"], "(setsid dolphin --new-window /usr/share >/dev/null 2>&1 &)", check=False)
    ssh(VM["name"], "(setsid konsole >/dev/null 2>&1 &)", check=False)
    time.sleep(6)
    q.hold("alt", down=True)
    time.sleep(0.2)
    q.key("tab")
    AFTER["keys"] = ["alt"]
    time.sleep(1.5)


def style_welcome(q, scr):
    """The style choice of a new user (T26): four cards, Windows 10 proposed.

    The choice is the first page of the first-login wizard, so the first login
    is one window (atpootb); the cards are the ones of
    /usr/share/pingwin/chooser/StyleCards.qml. Forgetting both keys is what a
    fresh account looks like. The wizard writes them when it is closed, so the
    next scene (and the next login) does not show it again.
    """
    ssh(VM["name"], "kwriteconfig6 --file pingwinrc --group Welcome --key StyleChosen --delete; "
                    "kwriteconfig6 --file aerothemeplasmarc --group OOTB --key wizardRun --delete", check=False)
    ssh(VM["name"], "pkill -x atpootb; (PLASMA_DEFAULT_SHELL=io.gitgud.wackyideas.desktop "
                    "setsid atpootb >/dev/null 2>&1 &)", check=False)
    time.sleep(7)

SCENES = {
    "desktop": desktop,
    "desktop-trash-menu": desktop_trash_menu,
    "desktop-trash-menu-full": desktop_trash_menu_full,
    "desktop-computer-menu": desktop_computer_menu,
    "desktop-trash-question": desktop_trash_question,
    "desktop-top": desktop_top,
    "desktop-left": desktop_left,
    "desktop-right": desktop_right,
    "start-top": start_top,
    "start-left": start_left,
    "start-right": start_right,
    "taskbar-small": taskbar_small,
    "panel-menu": panel_menu,
    "taskbar-settings": taskbar_settings,
    "taskbar-settings-start": taskbar_settings_start,
    "notification-settings": notification_settings,
    "start-hover": start_hover,
    "start": start,
    "start-xp": start_xp,
    "start-seven": start_seven,
    "start-ten": start_ten,
    "start-eleven": start_eleven,
    "start-classic": start_classic,
    "start-classic-programs": start_classic_programs,
    "start-search-xp": start_search_xp,
    "start-search-seven": start_search_seven,
    "start-search-ten": start_search_ten,
    "start-search-eleven": start_search_eleven,
    "start-search-classic": start_search_classic,
    "start-menu-rclick": start_menu_rclick,
    "start-app-menu": start_app_menu,
    "start-app-menu-more": start_app_menu_more,
    "start-properties": start_properties,
    "start-places-link": start_places_link,
    "start-places-menu": start_places_menu,
    "start-places-hidden": start_places_hidden,
    "start-places-classic": start_places_classic,
    "start-button": start_button,
    "start-flag-only": start_flag_only,
    "start-key": start_key,
    "start-type": start_type,
    "start-search": start_search,
    "start-allapps": start_allapps,
    "desktop-menu": desktop_menu,
    "desktop-menu-view": desktop_menu_view,
    "clock": clock,
    "task-view": task_view,
    "grid-view": grid_view,
    "window-switcher": alt_tab,
    "alt-tab": alt_tab,
    "explorer": explorer,
    "explorer-max": explorer_max,
    "explorer-menu": explorer_menu,
    "explorer-newfolder": explorer_newfolder,
    "explorer-close": explorer_close,
    "start-press": start_press,
    "task-press": task_press,
    "task-menu": task_menu,
    "task-window-menu": task_window_menu,
    "window-menu": window_menu,
    "snap-hint": snap_hint,
    "snap-assist": snap_assist,
    "notification-popup": notification_popup,
    "quick-settings": quick_settings,
    "notification-center": notification_center,
    "save-dialog": save_dialog,
    "login": login,
    "shell-restart": shell_restart,
    "usb": usb,
    "style-welcome": style_welcome,
    "colour": colour_window,
    "colour-red": colour_red,
    "power-menu": power_menu,
    "power-menu-plain": power_menu_plain,
    "run-dialog": run_dialog,
    "shutdown-dialog": shutdown_dialog,
}
# The VM the scenes run in, for the ones that start a program over ssh.
VM = {"name": None}
# Scenes a style cannot play on this Plasma, with the reason recorded in the
# manifest: the 7 face of Start needs the 6.8 workspace (its menu is a
# PlasmaCore.Dialog built with 6.8-only properties and does not come up on 6.6).
SKIP = {
    "7": {"start", "start-hover", "start-key", "start-type"},
}

# The rest of PLASMA_SCENES need windows placed like the stand's (explorer,
# two-windows, thumbnail, jumplist, dialog, settings, style-picker): not yet.
NOT_YET = ["explorer-hover", "two-windows", "thumbnail",
           "jumplist", "dialog", "settings", "style-picker"]


def close_windows(q, count=5):
    """Close every open window, newest first, so a scene starts on the desktop.

    Without this a leftover window (Dolphin from an earlier check, say) is what
    a right-click lands on, and the scene shoots that window's menu instead of
    the desktop's.
    """
    for _ in range(count):
        q.key("alt", "f4")
        time.sleep(0.4)
    time.sleep(0.6)


def reset(q, scr):
    close_windows(q)
    for _ in range(2):
        q.key("esc")
        time.sleep(0.15)
    # A click on the empty desktop closes whatever Esc did not. Two thirds to
    # the right and a third down: away from the icons in the corner.
    q.click(scr[0] * 2 // 3, scr[1] // 3, scr)
    time.sleep(0.6)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("name")
    ap.add_argument("--style", action="append", help="FAMILY/VARIANT/MODE, e.g. 7/aero/light; repeatable")
    ap.add_argument("--scene", action="append", choices=list(SCENES), help="repeatable; default: all")
    ap.add_argument("--settle", type=float, default=1.2, help="seconds to wait before each shot")
    a = ap.parse_args()
    VM["name"] = a.name

    installed, active = styles_installed(a.name)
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
    scenes = a.scene or list(SCENES)

    root = os.path.join(REPO, "research", "vm", a.name)
    manifest_path = os.path.join(root, "scenes.json")
    try:
        with open(manifest_path) as f:
            manifest = json.load(f)
    except (OSError, ValueError):
        manifest = {"vm": a.name, "styles": {}}

    try:
        for s in want:
            sid = f"{s['family']}-{s['variant']}-{s['mode']}"
            apply(a.name, s)
            out = os.path.join(root, "scenes", sid)
            os.makedirs(out, exist_ok=True)
            entry = manifest["styles"].setdefault(sid, {})
            entry.update({k: s[k] for k in ("family", "variant", "mode", "label")})
            shots = entry.setdefault("scenes", {})
            skipped = SKIP.get(s["family"], set()) if plasma_version(a.name) < (6, 8) else set()
            for scene in scenes:
                if scene in skipped:
                    shots.pop(scene, None)
                    print(f"   {scene} (skipped: this Plasma cannot play it)", flush=True)
                    continue
                if scene not in LAYOUT_SCENES and LAYOUT["layout"] != "auto":
                    set_start_layout(a.name, "auto")
                    time.sleep(0.6)
                with QMP(a.name) as q:
                    scr = q_screen(q, out)
                    reset(q, scr)
                    SCENES[scene](q, scr)
                time.sleep(a.settle)
                path = os.path.join(out, scene + ".png")
                with QMP(a.name) as q:
                    q.screendump(path + ".tmp")
                    if AFTER["button"]:
                        q.button(False)
                        time.sleep(0.2)
                    if AFTER["keys"]:
                        q.hold(*AFTER["keys"], down=False)
                    if AFTER["esc"]:
                        q.key("esc")
                        time.sleep(0.6)
                    AFTER.update(keys=[], esc=False, button=False)
                # Keep the shot it replaces: tools/vm/sheet.py puts the two side
                # by side, which is how a change is reviewed.
                if os.path.exists(path):
                    os.replace(path, path[:-4] + ".prev.png")
                os.replace(path + ".tmp", path)
                shots[scene] = {"file": os.path.relpath(path, os.path.join(REPO, "research")),
                                "time": time.time(), "size": list(png_size(path))}
                print(f"   {scene}", flush=True)
                # The edge scenes leave the panel where they put it, and
                # taskbar-small leaves the small buttons on; every other scene
                # (and the next style) wants the panel as the style gives it.
                if PANEL["edge"] != "bottom":
                    set_panel_edge(a.name, "bottom")
                    time.sleep(1.0)
                # The computer's menu is shot with the icon switched on in 10
                # and 11 (DESK-001, T52 round 2): the style's own default goes
                # back for the scenes after it.
                if scene == "desktop-computer-menu" and PANEL["family"] in ("10", "11"):
                    set_desktop_icon(a.name, "showComputerIcon", False)
                    time.sleep(1.0)
                if PANEL.get("small"):
                    set_small_buttons(a.name, False)
                    time.sleep(0.8)
                # The places belong to the scenes that set them: the next style
                # (and every other scene) starts from the style's own set.
                # The notifications of the T56 scenes belong to them: the
                # next style's centre starts empty.
                if scene in ("quick-settings", "notification-center"):
                    close_notifications()
                if PLACES["written"]:
                    set_start_places(a.name, [])
                if FACE["written"]:
                    set_start_face(a.name, "label")
                    restart_shell(a.name)
                    FACE["written"] = False
                # And so does the colour: the accent of the next scene (and the
                # next style) is the style's own again (T32, STY-022).
                if COLOUR["written"]:
                    clear_accent(a.name)
                # The prepared updates belong to the T23 scene that set them.
                if scene in ("power-menu", "power-menu-plain"):
                    set_updates(a.name, False)
                    # Discover's notifier reads the prepared update as "updates
                    # are ready" and keeps its tray icon after the file is gone,
                    # until it looks again (hours later). A restarted notifier
                    # has a clean tray, so panelcheck still sees the taskbar's
                    # own look rather than this scene's leftovers.
                    ssh(a.name, "systemctl --user restart "
                                "app-org.kde.discover.notifier@autostart.service", check=False)
                    time.sleep(6)

            if LAYOUT["layout"] != "auto":
                set_start_layout(a.name, "auto")
            entry["missing"] = NOT_YET + sorted(skipped)
            manifest["screen"] = list(scr)
            with open(manifest_path + ".tmp", "w") as f:
                json.dump(manifest, f, ensure_ascii=False, indent=1)
            os.replace(manifest_path + ".tmp", manifest_path)
        with QMP(a.name) as q:
            reset(q, q_screen(q, root))
    finally:
        if BUTTON["written"]:
            clear_start_button(a.name)
        if active and (len(want) > 1 or want[0] != active):
            apply(a.name, active)
    print(f"== {manifest_path}")


def q_screen(q, tmpdir):
    """The screen size, from a throwaway screenshot."""
    path = os.path.join(tmpdir, ".size.png")
    q.screendump(path)
    size = png_size(path)
    os.remove(path)
    return size


if __name__ == "__main__":
    main()
