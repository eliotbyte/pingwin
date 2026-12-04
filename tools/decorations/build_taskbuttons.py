#!/usr/bin/env python3
"""Build the XP task button frames of the task manager from Luna's bitmaps.

    tools/decorations/build_taskbuttons.py [LUNA_IMAGES_DIR]

Writes plasma/plasmoids/io.gitgud.wackyideas.seventasks/contents/ui/svgs/
tasks-xp.svg and tasks-xp-dark.svg (and the tray's chevron PNGs, see
chevrons()): Plasma frame SVGs (nine pieces per
prefix) the task button draws with KSvg.FrameSvgItem, the same prefixes as
tasks.svg (Windows 7): normal, normal-hover, active, active-hover, attention.

The source is TaskBand::Toolbar TP_BUTTON of luna.msstyles
(BLUE_TASKBANDBUTTON_BMP, 26x168, six states of 28 px: normal, hot, pressed,
disabled, checked, hot+checked) and TaskBand TDP_FLASHBUTTON (the orange
button of a window that wants attention). The dark theme recolours them like
the dark window frame (build_decoration.darken).
"""
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_decoration import LUNA, REPO, darken, image  # noqa: E402

OUT = REPO / "plasma" / "plasmoids" / "io.gitgud.wackyideas.seventasks" / "contents" / "ui" / "svgs"
STATE_HEIGHT = 28
# 9-slice margins: the rounded 2 px corner plus the bevel. The bitmap is 26
# wide; the middle column and row are stretched.
LEFT, RIGHT, TOP, BOTTOM = 4, 4, 4, 4
# Task manager prefix -> state row of the TaskBand button strip.
ROWS = {"normal": 0, "normal-hover": 1, "active": 4, "active-hover": 5}


def pieces(img: Image.Image) -> dict[str, Image.Image]:
    w, h = img.size
    xs = [(0, LEFT), (LEFT, w - RIGHT), (w - RIGHT, w)]
    ys = [(0, TOP), (TOP, h - BOTTOM), (h - BOTTOM, h)]
    names = [["topleft", "top", "topright"], ["left", "center", "right"], ["bottomleft", "bottom", "bottomright"]]
    out = {}
    for j, (y0, y1) in enumerate(ys):
        for i, (x0, x1) in enumerate(xs):
            out[names[j][i]] = img.crop((x0, y0, x1, y1))
    return out


def svg(dark: bool) -> str:
    strip = Image.open(LUNA / "BLUE_TASKBANDBUTTON_BMP.png").convert("RGBA")
    flash = Image.open(LUNA / "BLUE_TASKBANDFLASHBUTTON_BMP.png").convert("RGBA")
    states = {name: strip.crop((0, row * STATE_HEIGHT, strip.width, (row + 1) * STATE_HEIGHT))
              for name, row in ROWS.items()}
    states["attention"] = flash
    body, y = [], 0
    for name, img in states.items():
        if dark:
            img = darken(img)
        x = 0
        for part, piece in pieces(img).items():
            body.append(image(f"{name}-{part}", piece, x, y))
            x += piece.width + 2
        y += img.height + 2
    # The label and the icon keep clear of the bevel.
    for side, value in (("left", 6), ("right", 6), ("top", 3), ("bottom", 3)):
        body.append(f'<rect id="normal-hint-{side}-margin" x="0" y="{y}" width="{value}" height="{value}" fill="none"/>')
    return ('<?xml version="1.0" encoding="UTF-8" standalone="no"?>\n'
            f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
            f'width="200" height="{y + 10}">\n' + "\n".join(body) + "\n</svg>\n")


TRAY = REPO / "plasma" / "plasmoids" / "src" / "systemtray_src" / "systemtray" / "package" / "contents" / "ui" / "images"


def chevrons() -> None:
    """The notification area's chevron (TrayNotifyHoriz::Button, three states
    of 19x20: normal, hot, pressed; the Open one points the other way), for
    the tray's ExpanderArrow in XP. Plain PNG strips, light and dark."""
    TRAY.mkdir(parents=True, exist_ok=True)
    for name, src in (("xp-chevron", "TRAYCHEVRONHORIZONTAL"), ("xp-chevron-open", "TRAYCHEVRONHORIZONTALOPEN")):
        img = Image.open(LUNA / f"BLUE_{src}_BMP.png").convert("RGBA")
        img.save(TRAY / f"{name}.png", optimize=True)
        darken(img).save(TRAY / f"{name}-dark.png", optimize=True)


def main() -> int:
    chevrons()
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "tasks-xp.svg").write_text(svg(False))
    (OUT / "tasks-xp-dark.svg").write_text(svg(True))
    print(f"wrote {OUT}/tasks-xp.svg, tasks-xp-dark.svg")
    return 0


if __name__ == "__main__":
    sys.exit(main())
