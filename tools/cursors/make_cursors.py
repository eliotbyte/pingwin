#!/usr/bin/env python3
"""Build the XPLuna cursor theme from the Windows XP cursor files.

Windows XP ships its cursors as .cur files (in the install CD they are
cab-compressed as *.CU_). This script turns a folder of extracted .cur files
into an Xcursor theme: PNG at 32 and 64 px, then `xcursorgen` for every name
KDE and GTK ask for, plus the usual aliases.

    tools/cursors/make_cursors.py --cur-dir /tmp/xp-cur --out plasma/cursors/XPLuna

Needs ImageMagick (`convert`, for the AND mask, which Pillow drops) and
`xcursorgen` (from x11-apps). The generated cursors are committed, so building
ATP needs neither.
"""

from __future__ import annotations

import argparse
import shutil
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image

XCURSORGEN = shutil.which("xcursorgen")

# Xcursor name -> (source .cur without extension, aliases)
CURSORS = {
    "left_ptr": ("larrow", ["arrow", "default", "top_left_arrow", "left_arrow"]),
    "left_ptr_watch": ("lappstrt", ["progress", "half-busy"]),
    "watch": ("lwait", ["wait"]),
    "xterm": ("libeam", ["text", "ibeam"]),
    "cross": ("lcross", ["crosshair", "cross_reverse", "tcross", "diamond_cross"]),
    "move": ("lmove", ["fleur", "all-scroll", "size_all", "grabbing", "closedhand"]),
    "not-allowed": ("lnodrop", ["forbidden", "no-drop", "dnd-none", "dnd-no-drop", "crossed_circle"]),
    "size_ver": ("lns", ["size_v", "ns-resize", "sb_v_double_arrow", "v_double_arrow", "row-resize"]),
    "size_hor": ("lwe", ["size_h", "ew-resize", "sb_h_double_arrow", "h_double_arrow", "col-resize"]),
    "size_fdiag": ("lnwse", ["nwse-resize", "size_nwse", "top_left_corner"]),
    "size_bdiag": ("lnesw", ["nesw-resize", "size_nesw", "top_right_corner"]),
    "hand2": ("harrow", ["hand1", "pointing_hand", "pointer", "link"]),
    "pencil": ("pen_m", ["handwriting"]),
    "up_arrow": ("up_m", ["center_ptr", "sb_up_arrow"]),
    "help": ("help_m", ["question_arrow", "whats_this"]),
}
SIZES = (32, 64)


def hotspot(cur: Path) -> tuple[int, int]:
    """Read the hotspot of the first image in a .cur file."""
    with cur.open("rb") as f:
        head = f.read(6 + 16)
    reserved, kind, count = struct.unpack("<HHH", head[:6])
    if kind != 2 or count < 1:
        raise ValueError(f"{cur}: not a cursor file")
    xhot, yhot = struct.unpack("<HH", head[6 + 4 : 6 + 8])
    return xhot, yhot


def to_png(cur: Path, size: int, out: Path) -> None:
    """Render one .cur as RGBA PNG at `size`, keeping the XP pixel look at 2x."""
    subprocess.run(
        ["convert", str(cur), "-resize", f"{size}x{size}", "-filter", "point",
         f"PNG32:{out}"],
        check=True,
    )


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--cur-dir", type=Path, required=True, help="folder with the extracted .cur files")
    p.add_argument("--out", type=Path, required=True, help="cursor theme folder")
    args = p.parse_args()

    if XCURSORGEN is None:
        print("xcursorgen not found (package x11-apps)", file=sys.stderr)
        return 1

    missing = [src for src, _ in CURSORS.values() if not (args.cur_dir / f"{src}.cur").is_file()]
    if missing:
        print("missing .cur files: " + ", ".join(missing), file=sys.stderr)
        return 1

    # Xcursor themes keep their files in a "cursors" subfolder of the theme.
    curdir = args.out / "cursors"
    curdir.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        for name, (src, aliases) in CURSORS.items():
            cur = args.cur_dir / f"{src}.cur"
            xhot, yhot = hotspot(cur)
            config = []
            for size in SIZES:
                png = tmp / f"{name}-{size}.png"
                to_png(cur, size, png)
                x, y = round(xhot * size / 32), round(yhot * size / 32)
                config.append(f"{size} {x} {y} {png}")
            cfg = tmp / f"{name}.cfg"
            cfg.write_text("\n".join(config) + "\n", encoding="utf-8")
            subprocess.run([XCURSORGEN, str(cfg), str(curdir / name)], check=True)
            for alias in aliases:
                link = curdir / alias
                link.unlink(missing_ok=True)
                link.symlink_to(name)

    (args.out / "index.theme").write_text(
        "[Icon Theme]\n"
        "Name=XPLuna Cursors\n"
        "Comment=Windows XP (Luna) cursors for AeroThemePlasma\n"
        "Inherits=Adwaita\n"
        "Example=left_ptr\n",
        encoding="utf-8",
    )
    print(f"{len(CURSORS)} cursors and {sum(len(a) for _, a in CURSORS.values())} aliases -> {args.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
