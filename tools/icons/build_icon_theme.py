#!/usr/bin/env python3
"""Build a KDE icon theme from the Windows XP high-resolution icon packs.

The theme is generated from two source packs that are not in the repository:

  * the 1024x1024 PNG pack ("Windows XP High Resolution Icon Pack 2") for the
    icons a user actually looks at: My Computer, folders, Recycle Bin, the
    Control Panel applets, the bundled programs;
  * the ICO pack ("WinXP High Resolution Icon and Resource Pack", 0.9.0.6) for
    file types, drives and devices it has and the PNG pack does not.

`plasma/icons/XPLuna/mapping.json` says which source file becomes which
freedesktop icon name; this script resizes it to every size the theme ships and
writes `index.theme`. The PNGs it makes are committed, so building ATP does not
need the packs - only re-generating the theme does.

    tools/icons/build_icon_theme.py \
        --png-pack ~/Downloads/xp-png/ \
        --ico-pack ~/Downloads/xp-ico/Icons \
        --out plasma/icons/XPLuna

`--png-pack` is the directory holding "Windows XP Icons/"; `--ico-pack` is the
directory holding "Applications/", "Folders/" and the rest.
"""

from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image

# Directory name -> Context= value in index.theme.
CONTEXTS = {
    "actions": "Actions",
    "apps": "Applications",
    "categories": "Categories",
    "devices": "Devices",
    "emblems": "Emblems",
    "mimetypes": "MimeTypes",
    "places": "Places",
    "preferences": "Preferences",
    "status": "Status",
}

THEME_NAME = "XPLuna"
THEME_COMMENT = "Windows XP (Luna) icons for AeroThemePlasma"


def load_master(spec: str, png_pack: Path, ico_pack: Path, extra_dir: Path) -> Image.Image:
    """Return the source picture for a mapping entry.

    "png:Name" and "ico:Ctx/Name" come from the two icon packs; "file:path" is a
    picture of our own next to mapping.json (an SVG is rasterised with
    rsvg-convert, so an icon drawn once scales to every size).
    """
    kind, _, name = spec.partition(":")
    if kind == "png":
        path = png_pack / "Windows XP Icons" / f"{name}.png"
        if not path.is_file():
            raise FileNotFoundError(f"PNG icon not found: {path}")
        img = Image.open(path)
    elif kind == "ico":
        path = ico_pack / f"{name}.ico"
        if not path.is_file():
            raise FileNotFoundError(f"ICO icon not found: {path}")
        img = Image.open(path)
        # Pick the largest frame; PIL gives the biggest one for size=-1 but not
        # every writer honours it, so fall back to the largest available.
        sizes = sorted(img.info.get("sizes", []) or [img.size], reverse=True)
        if sizes:
            img.size = sizes[0]
    elif kind == "file":
        path = extra_dir / name
        if not path.is_file():
            raise FileNotFoundError(f"icon not found: {path}")
        if path.suffix.lower() == ".svg":
            rsvg = shutil.which("rsvg-convert")
            if rsvg is None:
                raise SystemExit("rsvg-convert is needed to build icons from SVG (package librsvg2-bin)")
            with tempfile.TemporaryDirectory() as tmp:
                png = Path(tmp) / "icon.png"
                subprocess.run([rsvg, "-w", "1024", "-h", "1024", str(path), "-o", str(png)], check=True)
                img = Image.open(png)
        else:
            img = Image.open(path)
    else:
        raise ValueError(f"unknown source kind in {spec!r}")
    return img.convert("RGBA")


def fit(img: Image.Image, size: int) -> Image.Image:
    """Resize to size x size, keeping the whole picture and its transparency."""
    if img.size == (size, size):
        return img.copy()
    return img.resize((size, size), Image.LANCZOS)


def index_theme(theme_dir: Path, sizes: list[int], contexts: dict[str, list[str]]) -> str:
    lines = [
        "[Icon Theme]",
        f"Name={THEME_NAME}",
        f"Comment={THEME_COMMENT}",
        "",
        "DisplayDepth=32",
        "Inherits=hicolor,oxygen,breeze",
        "Example=folder",
        "FollowsColorScheme=true",
        "",
        "DesktopDefault=48",
        "DesktopSizes=" + ",".join(str(s) for s in sizes),
        "ToolbarDefault=22",
        "ToolbarSizes=" + ",".join(str(s) for s in sizes if s <= 48),
        "SmallDefault=16",
        "SmallSizes=" + ",".join(str(s) for s in sizes if s <= 32),
        "PanelDefault=48",
        "PanelSizes=" + ",".join(str(s) for s in sizes),
        "DialogDefault=32",
        "DialogSizes=" + ",".join(str(s) for s in sizes),
        "",
    ]
    dirs = [
        f"{ctx}/{size}"
        for ctx in contexts
        for size in sizes
        if (theme_dir / ctx / str(size)).is_dir()
    ]
    lines.append("Directories=" + ",".join(dirs))
    lines.append("")
    for d in dirs:
        ctx, size = d.split("/")
        lines += [f"[{d}]", f"Size={size}", f"Context={CONTEXTS[ctx]}", "Type=Fixed", ""]
    return "\n".join(lines)


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--png-pack", type=Path, required=True, help="folder holding 'Windows XP Icons/'")
    p.add_argument("--ico-pack", type=Path, required=True, help="folder holding 'Folders/', 'File Types/' …")
    p.add_argument("--out", type=Path, required=True, help="theme folder, e.g. plasma/icons/XPLuna")
    p.add_argument("--mapping", type=Path, default=None, help="default: <out>/mapping.json")
    p.add_argument("--sizes", default="16,22,32,48,64,256")
    p.add_argument("--clean", action="store_true", help="remove generated sizes and index.theme first")
    args = p.parse_args()

    mapping_path = args.mapping or args.out / "mapping.json"
    mapping = json.loads(mapping_path.read_text(encoding="utf-8"))
    sizes = sorted({int(s) for s in args.sizes.split(",")})
    icons: dict[str, dict[str, str]] = mapping["icons"]

    if args.clean:
        for ctx in icons:
            shutil.rmtree(args.out / ctx, ignore_errors=True)
        (args.out / "index.theme").unlink(missing_ok=True)

    missing: list[str] = []
    written = 0
    for ctx, entries in icons.items():
        if ctx not in CONTEXTS:
            raise SystemExit(f"unknown context {ctx!r} in {mapping_path}")
        for name, spec in entries.items():
            try:
                master = load_master(spec, args.png_pack, args.ico_pack, mapping_path.parent)
            except FileNotFoundError as e:
                missing.append(str(e))
                continue
            for size in sizes:
                target = args.out / ctx / str(size) / f"{name}.png"
                target.parent.mkdir(parents=True, exist_ok=True)
                fit(master, size).save(target, optimize=True)
                written += 1

    if missing:
        print("these mapping entries have no source file:", file=sys.stderr)
        for m in missing:
            print("  " + m, file=sys.stderr)
        return 1

    (args.out / "index.theme").write_text(index_theme(args.out, sizes, icons), encoding="utf-8")
    count = sum(len(v) for v in icons.values())
    print(f"{count} icons, {written} files, sizes {sizes} -> {args.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
