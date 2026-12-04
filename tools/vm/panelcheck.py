#!/usr/bin/env python3
"""Compare the taskbar of every style with its accepted look.

    tools/vm/panelcheck.py VM [--shoot] [--update] [--style FAMILY/VARIANT/MODE]

The taskbar of each style was tuned by hand against the reference Windows and
accepted by the project owner (04.12.2026). Its accepted look is kept in
tools/vm/golden/panel-<style>.png: the bottom strip of the stand's `explorer`
scene (Dolphin open and active, so Start, one active task button, the tray,
the clock and the Show Desktop strip are all in it).

The check crops the same strip out of research/vm/VM/scenes/<style>/explorer.png
and counts the pixels that differ by more than a small tolerance; the clock's
own text (time and date change) is left out. A style whose strip differs in
more than LIMIT of its pixels fails, and a picture of the difference is saved
to research/vm/VM/panelcheck/<style>.png.

    --shoot    shoot the explorer scene first (tools/vm/scenes.py)
    --update   take the current strips as the new accepted look - only when the
               owner has accepted a change of the taskbar (see AGENTS.md,
               "The taskbar is fixed")

Exit status: 0 when every style matches, 1 otherwise.
"""
import argparse
import json
import os
import subprocess
import sys

from PIL import Image, ImageChops

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
GOLDEN = os.path.join(HERE, "golden")
STRIP = 50          # px from the bottom: the tallest taskbar (11) is 48
CLOCK = (100, 6)    # the clock's box: from 100 px to 6 px before the right edge
TOLERANCE = 24      # per channel: blur and font hinting jitter a little
LIMIT = 0.001       # share of pixels allowed to differ (a label turning from white
                    # to black was 0.27 %; a normal reshoot is 0.00 %)


def strip(path):
    im = Image.open(path).convert("RGB")
    w, h = im.size
    s = im.crop((0, h - STRIP, w, h))
    # Blank the clock: its text changes every minute.
    s.paste((0, 0, 0), (w - CLOCK[0], 0, w - CLOCK[1], STRIP))
    return s


def styles(vm):
    with open(os.path.join(REPO, "research", "vm", vm, "scenes.json")) as f:
        return sorted(json.load(f)["styles"])


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("vm")
    ap.add_argument("--shoot", action="store_true")
    ap.add_argument("--update", action="store_true")
    ap.add_argument("--style", action="append")
    a = ap.parse_args()

    if a.shoot:
        cmd = [sys.executable, os.path.join(HERE, "scenes.py"), a.vm, "--scene", "explorer"]
        for s in a.style or []:
            cmd += ["--style", s]
        subprocess.run(cmd, check=True)

    wanted = [s.replace("/", "-") for s in a.style] if a.style else styles(a.vm)
    os.makedirs(GOLDEN, exist_ok=True)
    outdir = os.path.join(REPO, "research", "vm", a.vm, "panelcheck")
    os.makedirs(outdir, exist_ok=True)
    failed = 0
    for sid in wanted:
        shot = os.path.join(REPO, "research", "vm", a.vm, "scenes", sid, "explorer.png")
        golden = os.path.join(GOLDEN, f"panel-{sid}.png")
        if not os.path.exists(shot):
            print(f"{sid}: no explorer shot - run with --shoot")
            failed += 1
            continue
        cur = strip(shot)
        if a.update:
            cur.save(golden, optimize=True)
            print(f"{sid}: accepted look updated")
            continue
        if not os.path.exists(golden):
            print(f"{sid}: no accepted look in {os.path.relpath(golden, REPO)}")
            failed += 1
            continue
        ref = Image.open(golden).convert("RGB")
        if ref.size != cur.size:
            print(f"{sid}: DIFFERENT SIZE {cur.size} (accepted {ref.size})")
            failed += 1
            continue
        diff = ImageChops.difference(ref, cur)
        mask = diff.point(lambda v: 255 if v > TOLERANCE else 0).convert("L")
        bad = cur.width * cur.height - mask.histogram()[0]
        share = bad / (cur.width * cur.height)
        if share > LIMIT:
            failed += 1
            pic = Image.new("RGB", (cur.width, STRIP * 3 + 4), "white")
            pic.paste(ref, (0, 0))
            pic.paste(cur, (0, STRIP + 2))
            red = Image.new("RGB", cur.size, (255, 0, 0))
            pic.paste(Image.composite(red, cur, mask), (0, 2 * STRIP + 4))
            out = os.path.join(outdir, f"{sid}.png")
            pic.save(out)
            print(f"{sid}: CHANGED, {share:.1%} of the taskbar differs - accepted | now | difference: "
                  f"{os.path.relpath(out, REPO)}")
        else:
            print(f"{sid}: ok ({share:.2%})")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
