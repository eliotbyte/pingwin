#!/usr/bin/env python3
"""Count raster images embedded in SVG theme files.

The scaling plan (docs/experience/scaling.md) starts with an inventory: how
much of each theme is a raster wrapped in SVG, and therefore blurs at
fractional scale factors.  This script reads .svg and .svgz files, finds
<image> elements whose href is a data: URI (or an external file), decodes
PNG headers for the pixel size and groups the results by the nearest
ancestor with an id (usually the theme element: button, scrollbar, panel).

Usage:
    tools/styles/rasters.py plasma/desktoptheme/XPLuna \
        plasma/desktoptheme/Seven-Black \
        misc/kvantum/Windows7Aero/Windows7Aero.svg

    tools/styles/rasters.py --json ...     # machine-readable
    tools/styles/rasters.py --extract /tmp/rasters ...  # dump the PNGs
"""

from __future__ import annotations

import argparse
import base64
import gzip
import io
import json
import re
import struct
import sys
import xml.etree.ElementTree as ET
from collections import Counter, defaultdict
from pathlib import Path

SVG = "{http://www.w3.org/2000/svg}"
XLINK = "{http://www.w3.org/1999/xlink}href"
DATA_URI = re.compile(r"^data:image/(png|jpeg|jpg);base64,(.*)$", re.S)


def png_size(data: bytes) -> tuple[int, int] | None:
    if len(data) < 24 or data[:8] != b"\x89PNG\r\n\x1a\n":
        return None
    width, height = struct.unpack(">II", data[16:24])
    return width, height


def read_svg(path: Path) -> bytes:
    raw = path.read_bytes()
    if raw[:2] == b"\x1f\x8b":  # a real gzip stream, whatever the suffix says
        return gzip.decompress(raw)
    return raw


def nearest_id(stack: list[str]) -> str:
    for name in reversed(stack):
        if name:
            return name
    return "(no id)"


def scan(path: Path, extract: Path | None) -> dict:
    root = ET.fromstring(read_svg(path))
    result = {
        "file": str(path),
        "bytes": path.stat().st_size,
        "rasters": [],
        "external": [],
        "images": 0,
    }
    stack: list[str] = []
    counters: Counter[str] = Counter()

    def walk(element: ET.Element):
        stack.append(element.get("id", ""))
        tag = element.tag
        if tag == SVG + "image":
            result["images"] += 1
            href = element.get("href") or element.get(XLINK) or ""
            match = DATA_URI.match(href)
            if match:
                payload = base64.b64decode(match.group(2) + "===")
                size = png_size(payload)
                parent = nearest_id(stack[:-1])
                item = {
                    "element": parent,
                    "format": match.group(1),
                    "bytes": len(payload),
                    "width": size[0] if size else None,
                    "height": size[1] if size else None,
                }
                result["rasters"].append(item)
                counters[parent] += 1
                if extract:
                    extract.mkdir(parents=True, exist_ok=True)
                    stem = re.sub(r"[^A-Za-z0-9_.-]+", "_", parent) or "image"
                    name = f"{path.stem}-{stem}-{counters[parent]:02d}.png"
                    (extract / name).write_bytes(payload)
            else:
                result["external"].append(nearest_id(stack[:-1]))
        for child in element:
            walk(child)
        stack.pop()

    walk(root)
    return result


def summary_line(item: dict) -> str:
    parts = [f"{item['images']:3d} image(s)", f"{item['bytes']:8d} B"]
    if item["rasters"]:
        sizes = Counter(
            f"{r['width']}x{r['height']}" for r in item["rasters"]
        )
        parts.append(", ".join(f"{n} × {s}" for s, n in sizes.most_common(4)))
        top = Counter(r["element"] for r in item["rasters"]).most_common(4)
        parts.append("; ".join(f"{e} ({n})" for e, n in top))
    return "  ".join(parts)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("paths", nargs="+", type=Path)
    ap.add_argument("--json", action="store_true", help="print JSON instead of a table")
    ap.add_argument("--extract", type=Path, help="write the embedded rasters here")
    ap.add_argument("--verbose", action="store_true", help="list every raster")
    args = ap.parse_args()

    files: list[Path] = []
    for path in args.paths:
        if path.is_dir():
            files += sorted(path.rglob("*.svg")) + sorted(path.rglob("*.svgz"))
        elif path.is_file():
            files.append(path)
        else:
            print(f"{path}: no such file or directory", file=sys.stderr)
            return 2

    results = [scan(path, args.extract) for path in files]
    if args.json:
        print(json.dumps(results, indent=2, ensure_ascii=False))
        return 0

    total_files = 0
    total_rasters = 0
    total_bytes = 0
    by_root: dict[str, dict] = defaultdict(lambda: {"files": 0, "rasters": 0, "bytes": 0})
    for item in results:
        total_files += 1
        total_rasters += len(item["rasters"])
        total_bytes += item["bytes"]
        try:
            root = item["file"].split("/")[0:3]
            root_name = "/".join(root)
        except IndexError:
            root_name = "(other)"
        bucket = by_root[root_name]
        bucket["files"] += 1
        bucket["rasters"] += len(item["rasters"])
        bucket["bytes"] += item["bytes"]

    print(f"{'rasters':>7}  {'size':>10}  file")
    for item in sorted(results, key=lambda r: (-len(r["rasters"]), r["file"])):
        if item["rasters"] or item["external"]:
            print(f"{len(item['rasters']):7d}  {item['bytes']:10d}  {item['file']}")
            print(f"{'':9}  {'':10}  {summary_line(item)}")
        if args.verbose:
            for r in item["rasters"]:
                print(f"          {r['element']}: {r['width']}x{r['height']}, {r['bytes']} B")
    print()
    print(f"{total_files} file(s), {total_rasters} embedded raster(s), {total_bytes} bytes")
    for name, bucket in sorted(by_root.items()):
        print(f"  {name}: {bucket['files']} file(s), {bucket['rasters']} raster(s)")

    external = sum(len(item["external"]) for item in results)
    if external:
        print(f"  {external} external image reference(s) (not counted as embedded)")
    if args.extract:
        print(f"  extracted to {args.extract}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
