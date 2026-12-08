#!/usr/bin/env python3
"""Build the `Win10` KDE icon theme from the B00merang Windows 10 pack.

The pack (github.com/B00merang-Artwork/Windows-10) is Microsoft-derived
artwork and is **not** in the repository: it lives outside the tree, in
`research/icon-packs/b00merang-windows-10`. This script turns it into a KDE
icon theme - the names Plasma 6 and Dolphin ask for, at the sizes they ask
them at - and writes the result into a folder that is git-ignored
(`icons-build/Win10` by default); `tools/vm/setup-atp.sh ours` installs that
folder as /usr/share/icons/Win10 when it is there, and the styles fall back
to Breeze when it is not.

`tools/icons/win10-mapping.json` says which pack picture becomes which
freedesktop name; every entry is a real source file, checked while building.
The pack's own `-symbolic` SVGs are copied as well (their names are the ones
Plasma's tray and toolbars look up).

    tools/icons/build_win10_theme.py \
        --pack research/icon-packs/b00merang-windows-10 \
        --out icons-build/Win10

Standard Python and Pillow only; no rsvg, no ImageMagick: a mapping entry
that only has an SVG source gets the SVG in `scalable/` and is rasterised by
Qt at the size it is asked for.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
from pathlib import Path

from PIL import Image

THEME_NAME = "Win10"
THEME_COMMENT = "Windows 10 icons for Pingwin"

CONTEXTS = {
    "actions": "Actions",
    "animations": "Animations",
    "apps": "Applications",
    "categories": "Categories",
    "devices": "Devices",
    "emblems": "Emblems",
    "emotes": "Emotions",
    "mimetypes": "MimeTypes",
    "places": "Places",
    "preferences": "Preferences",
    "status": "Status",
}

# Raster sizes the pack ships, used to pick a source for each target size.
SOURCE_SIZES = ("8x8", "16x16", "22x22", "24x24", "32x32", "48x48", "128x128", "256x256", "512x512")

# The symbolic names Plasma's tray, toolbars and message boxes look up are the
# pack's own; copying them all keeps the tray from falling back to Breeze in
# the middle of a Windows 10 desktop.
SYMBOLIC_CONTEXTS = ("actions", "apps", "devices", "emblems", "mimetypes", "places", "status")


def source_map(pack: Path) -> dict[tuple[str, str], dict[str, Path]]:
    """(context, name) -> {size directory: file} for every picture in the pack."""
    sources: dict[tuple[str, str], dict[str, Path]] = {}
    for size in SOURCE_SIZES + ("scalable",):
        base = pack / size
        if not base.is_dir():
            continue
        for ctx in sorted(os.listdir(base)):
            folder = base / ctx
            if not folder.is_dir():
                continue
            for name in sorted(os.listdir(folder)):
                path = folder / name
                if path.suffix.lower() not in (".png", ".svg"):
                    continue
                # The pack carries many names as relative symlinks; link them
                # through to the file, so the theme gets real files only.
                sources.setdefault((ctx, path.stem), {})[size] = path.resolve()
    return sources


def pick(available: dict[str, Path], size: int) -> Path | None:
    """The pack file closest to a target size: exact, else the next bigger,
    else the biggest there is. SVGs are used for the scalable output only."""
    order = [(int(s.split("x")[0]), p) for s, p in available.items()
             if s != "scalable" and p.suffix.lower() == ".png"]
    if not order:
        return None
    order.sort()
    for s, p in order:
        if s >= size:
            return p
    return order[-1][1]


def write_theme(pack: Path, out: Path, mapping: dict, verbose: bool, own: Path | None = None) -> int:
    sources = source_map(pack)
    sizes = [int(s) for s in mapping["sizes"]]
    icons: dict[str, dict[str, str]] = mapping["icons"]

    raster_dirs: list[tuple[str, int]] = []
    scalable_dirs: set[str] = set()
    written = 0
    problems: list[str] = []

    for ctx, entries in icons.items():
        if ctx not in CONTEXTS:
            raise SystemExit(f"unknown context {ctx!r} in the mapping")
        for name, spec in entries.items():
            sctx, _, sname = spec.rpartition("/")
            key = (sctx, sname)
            if key not in sources:
                problems.append(f"{ctx}/{name}: the pack has no {spec}")
                continue
            available = sources[key]
            # The SVG, when the pack has one: drawn by Qt at any size.
            svg = available.get("scalable")
            if svg is None:
                svg = next((p for p in available.values() if p.suffix.lower() == ".svg"), None)
            if svg is not None:
                target = out / "scalable" / ctx / f"{name}.svg"
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(svg.read_bytes())
                scalable_dirs.add(ctx)
                written += 1
            for size in sizes:
                # Our own picture wins over the pack's (T68: the pack's Recycle
                # Bin reads as a mug; tools/icons/draw_win10_trash.py draws one).
                own_file = own / ctx / str(size) / f"{name}.png" if own is not None else None
                if own_file is not None and own_file.is_file():
                    target = out / ctx / str(size) / f"{name}.png"
                    target.parent.mkdir(parents=True, exist_ok=True)
                    target.write_bytes(own_file.read_bytes())
                    written += 1
                    continue
                src = pick(available, size)
                if src is None:
                    continue
                target = out / ctx / str(size) / f"{name}.png"
                target.parent.mkdir(parents=True, exist_ok=True)
                with Image.open(src) as img:
                    img = img.convert("RGBA")
                    if img.size != (size, size):
                        img = img.resize((size, size), Image.LANCZOS)
                    img.save(target, optimize=True)
                written += 1

    # The pack's symbolic set, under its own names.
    for size in ("scalable",):
        for ctx in SYMBOLIC_CONTEXTS:
            folder = pack / size / ctx
            if not folder.is_dir():
                continue
            for path in sorted(folder.glob("*-symbolic.svg")):
                target = out / "scalable" / ctx / path.name
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(path.resolve().read_bytes())
                scalable_dirs.add(ctx)
                written += 1

    for ctx in sorted({c for c in CONTEXTS if (out / c).is_dir()}):
        for size in sizes:
            if (out / ctx / str(size)).is_dir():
                raster_dirs.append((ctx, size))

    index = index_theme(raster_dirs, sorted(scalable_dirs), sizes)
    (out / "index.theme").write_text(index, encoding="utf-8")

    if problems:
        print("these mapping entries have no source file in the pack:", file=sys.stderr)
        for p in problems:
            print("  " + p, file=sys.stderr)
        return 1
    if verbose:
        print(f"{sum(len(v) for v in icons.values())} names, {written} files -> {out}")
    return 0


def index_theme(raster_dirs: list[tuple[str, int]], scalable_dirs: list[str], sizes: list[int]) -> str:
    small = ",".join(str(s) for s in sizes if s <= 32)
    toolbar = ",".join(str(s) for s in sizes if s <= 48)
    all_sizes = ",".join(str(s) for s in sizes)
    lines = [
        "[Icon Theme]",
        f"Name={THEME_NAME}",
        f"Comment={THEME_COMMENT}",
        "DisplayDepth=32",
        # Breeze is what a name the pack does not have falls back to; hicolor
        # behind it, as every freedesktop theme expects.
        "Inherits=breeze,hicolor",
        "Example=folder",
        "FollowsColorScheme=true",
        "",
        "DesktopDefault=48",
        f"DesktopSizes={all_sizes}",
        "ToolbarDefault=22",
        f"ToolbarSizes={toolbar}",
        "MainToolbarDefault=22",
        f"MainToolbarSizes={toolbar}",
        "SmallDefault=16",
        f"SmallSizes={small}",
        "PanelDefault=48",
        f"PanelSizes={all_sizes}",
        "DialogDefault=32",
        f"DialogSizes={all_sizes}",
        "",
    ]
    dirs = [f"{ctx}/{size}" for ctx, size in raster_dirs]
    dirs += [f"scalable/{ctx}" for ctx in scalable_dirs]
    lines.append("Directories=" + ",".join(dirs))
    lines.append("")
    for ctx, size in raster_dirs:
        lines += [f"[{ctx}/{size}]", f"Size={size}", f"Context={CONTEXTS[ctx]}", "Type=Fixed", ""]
    for ctx in scalable_dirs:
        lines += [
            f"[scalable/{ctx}]",
            f"Size={sizes[-1]}",
            "MinSize=8",
            f"MaxSize={sizes[-1] * 2}",
            f"Context={CONTEXTS[ctx]}",
            "Type=Scalable",
            "",
        ]
    return "\n".join(lines)


def check_theme(theme: Path) -> int:
    """Every name in the theme is a real file, and index.theme lists only
    directories that are there. Nothing is a symlink, so nothing can dangle."""
    index = theme / "index.theme"
    if not index.is_file():
        print(f"{theme}: no index.theme", file=sys.stderr)
        return 1
    problems = []
    dirs = []
    for line in index.read_text(encoding="utf-8").splitlines():
        if line.startswith("Directories="):
            dirs = line.split("=", 1)[1].split(",")
    for d in dirs:
        if not (theme / d).is_dir():
            problems.append(f"index.theme lists {d}, which is not a directory")
    files = 0
    for root, folders, names in os.walk(theme):
        for name in folders + names:
            p = Path(root) / name
            if p.is_symlink():
                problems.append(f"{p.relative_to(theme)} is a symlink")
            elif p.is_file():
                files += 1
                if p.stat().st_size == 0:
                    problems.append(f"{p.relative_to(theme)} is empty")
    if problems:
        for p in problems:
            print("  " + p, file=sys.stderr)
        return 1
    print(f"{theme}: {files} real files, {len(dirs)} directories, no symlinks")
    return 0


def main() -> int:
    repo = Path(__file__).resolve().parents[2]
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--pack", type=Path, default=repo / "research/icon-packs/b00merang-windows-10",
                   help="the B00merang Windows 10 pack")
    p.add_argument("--out", type=Path, default=repo / "icons-build" / THEME_NAME,
                   help="theme folder (git-ignored by default)")
    p.add_argument("--mapping", type=Path, default=repo / "tools/icons/win10-mapping.json")
    p.add_argument("--own", type=Path, default=repo / "tools/icons/win10-own",
                   help="pictures of our own that stand over the pack's, <context>/<size>/<name>.png")
    p.add_argument("--clean", action="store_true", help="remove the old output first")
    p.add_argument("--check", type=Path, nargs="?", const=Path("__default__"),
                   help="check a built theme instead of building one")
    p.add_argument("-q", "--quiet", action="store_true")
    args = p.parse_args()

    if args.check is not None:
        theme = args.out if args.check == Path("__default__") else args.check
        return check_theme(theme)

    if not (args.pack / "index.theme").is_file():
        print(f"the pack is not there: {args.pack}", file=sys.stderr)
        return 1
    mapping = json.loads(args.mapping.read_text(encoding="utf-8"))
    if args.clean:
        import shutil
        shutil.rmtree(args.out, ignore_errors=True)
    args.out.mkdir(parents=True, exist_ok=True)
    rc = write_theme(args.pack, args.out, mapping, not args.quiet, args.own)
    if rc != 0:
        return rc
    return check_theme(args.out) if not args.quiet else 0


if __name__ == "__main__":
    sys.exit(main())
