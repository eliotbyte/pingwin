#!/usr/bin/env python3
"""Check the XP Start button's flag against XP's own bitmap 143 (T45).

    tools/vm/flagcheck.py NAME [--shot FILE] [--expect RATIO]

Takes the screen of the test VM (or reads FILE), looks for the 25x20 flag of
explorer.exe BITMAP 143 in the left end of the panel and compares every pixel
the bitmap draws fully opaque with what the screen shows. At 100 % the flag has
to be there pixel for pixel: 0 pixels may differ. At 125 / 150 / 200 % XP has
no larger copy of the drawing, so the button uses the traced raster of
tools/decorations/build_startflag.py; the check then reports how far the screen
is from that raster drawn 1:1 on the device's pixels.

Prints the place it found, the number of pixels that differ and the largest
difference, and exits 1 when the flag is missing or does not match.
"""
import argparse
import os
import subprocess
import sys

from PIL import Image

HERE = os.path.dirname(os.path.realpath(__file__))
REPO = os.path.realpath(os.path.join(HERE, "..", ".."))
IMAGES = os.path.join(REPO, "plasma", "plasmoids", "io.gitgud.wackyideas.SevenStart",
                      "contents", "ui", "images")
RATIOS = ((1.0, "flag.png"), (1.25, "flag@1.25x.png"),
          (1.5, "flag@1.5x.png"), (2.0, "flag@2x.png"))


def shot(name: str) -> Image.Image:
    out = os.path.join("/tmp", f"flagcheck-{name}.png")
    subprocess.run([os.path.join(HERE, "vmctl.py"), name, "shot", out], check=True,
                   stdout=subprocess.DEVNULL)
    return Image.open(out).convert("RGB")


def raster(ratio: float):
    for value, name in RATIOS:
        if abs(value - ratio) < 0.01:
            return Image.open(os.path.join(IMAGES, name)).convert("RGBA")
    raise SystemExit(f"no raster for {ratio}")


def best_place(screen: Image.Image, flag: Image.Image, panel: int):
    """The place in the panel's left end where the flag is: the fewest
    differing opaque pixels, then the smallest sum of differences."""
    w, h = flag.size
    fp = flag.load()
    sp = screen.load()
    width, height = screen.size
    best = None
    for y0 in range(height - panel - 2, height - h + 1):
        for x0 in range(0, 40):
            bad = 0
            worst = 0
            total = 0
            for y in range(h):
                for x in range(w):
                    r, g, b, a = fp[x, y]
                    if a < 255:
                        continue
                    sr, sg, sb = sp[x0 + x, y0 + y]
                    delta = max(abs(sr - r), abs(sg - g), abs(sb - b))
                    if delta:
                        bad += 1
                        total += delta
                        worst = max(worst, delta)
            key = (bad, total)
            if best is None or key < best[0]:
                best = (key, x0, y0, worst)
    return best


def wrong_pixels(screen: Image.Image, flag: Image.Image, x0: int, y0: int):
    """Every differing pixel of the flag's opaque area, for the report."""
    w, h = flag.size
    fp = flag.load()
    sp = screen.load()
    bad = []
    for y in range(h):
        for x in range(w):
            r, g, b, a = fp[x, y]
            if a < 255:
                continue
            sr, sg, sb = sp[x0 + x, y0 + y]
            if max(abs(sr - r), abs(sg - g), abs(sb - b)):
                bad.append(((x, y), (r, g, b), (sr, sg, sb)))
    return bad


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("name", nargs="?")
    parser.add_argument("--shot")
    parser.add_argument("--ratio", type=float, default=1.0,
                        help="the screen's device ratio (100%% is 1.0)")
    parser.add_argument("--panel", type=int, default=40, help="the panel's height in pixels")
    args = parser.parse_args()
    screen = Image.open(args.shot).convert("RGB") if args.shot else shot(args.name)
    flag = raster(args.ratio)
    (bad, total), x0, y0, worst = best_place(screen, flag, args.panel)
    print(f"{args.name or args.shot}: {flag.size[0]}x{flag.size[1]} flag at ({x0}, {y0}), "
          f"{bad} of {flag.getchannel('A').histogram()[255]} opaque pixels differ, "
          f"largest difference {worst}, sum {total}")
    if bad:
        for (x, y), want, got in wrong_pixels(screen, flag, x0, y0)[:10]:
            print(f"  ({x},{y}) {want} != {got}")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
