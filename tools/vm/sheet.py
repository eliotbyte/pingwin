#!/usr/bin/env python3
"""Contact sheets of the stand's screenshots, for reviewing a change.

    tools/vm/sheet.py [VM] [--scene ID ...] [--style ID ...] [--scale 0.5]

For every scene: one row per style, the previous shot on the left and the
current one on the right (scenes.py keeps the shot it replaces as
<scene>.prev.png). Rows without a previous shot show the current one only.
Written to research/vm/VM/sheets/<scene>.png; the paths are printed.

The usual loop: shoot the scenes a task names (tools/vm/gallery.sh --scene ...),
then run this and look at the sheets, then put their paths in the task's report.
"""

import argparse
import glob
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
GAP = 12
LABEL = 28


def font(size):
    for path in ("/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf",
                 "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("name", nargs="?", default="kubuntu-26.04")
    ap.add_argument("--scene", action="append", help="repeatable; default: every scene shot")
    ap.add_argument("--style", action="append", help="style folder, e.g. xp-blue-light; repeatable")
    ap.add_argument("--scale", type=float, default=0.5)
    a = ap.parse_args()

    root = os.path.join(REPO, "research", "vm", a.name, "scenes")
    styles = sorted(d for d in os.listdir(root) if os.path.isdir(os.path.join(root, d)))
    if a.style:
        styles = [s for s in styles if s in a.style]
    scenes = a.scene or sorted({os.path.basename(p)[:-4] for s in styles
                                for p in glob.glob(os.path.join(root, s, "*.png"))
                                if not p.endswith(".prev.png")})
    out_dir = os.path.join(REPO, "research", "vm", a.name, "sheets")
    os.makedirs(out_dir, exist_ok=True)
    big, small = font(18), font(14)

    for scene in scenes:
        rows = []
        for s in styles:
            now = os.path.join(root, s, scene + ".png")
            if not os.path.exists(now):
                continue
            prev = os.path.join(root, s, scene + ".prev.png")
            pair = [Image.open(p).convert("RGB") for p in ((prev, now) if os.path.exists(prev) else (now,))]
            pair = [im.resize((round(im.width * a.scale), round(im.height * a.scale))) for im in pair]
            rows.append((s, pair, os.path.exists(prev)))
        if not rows:
            print(f"{scene}: no shots", file=sys.stderr)
            continue
        cell_w = max(im.width for _, pair, _ in rows for im in pair)
        cell_h = max(im.height for _, pair, _ in rows for im in pair)
        width = GAP + 2 * (cell_w + GAP)
        height = LABEL + sum(LABEL + cell_h + GAP for _ in rows)
        sheet = Image.new("RGB", (width, height), (40, 40, 44))
        draw = ImageDraw.Draw(sheet)
        draw.text((GAP, 4), f"{scene}: before | after", font=big, fill=(255, 255, 255))
        y = LABEL
        for s, pair, has_prev in rows:
            draw.text((GAP, y + 4), s + ("" if has_prev else "  (no previous shot)"), font=small, fill=(220, 220, 220))
            y += LABEL
            x = GAP if has_prev else GAP + cell_w + GAP
            for im in pair:
                sheet.paste(im, (x, y))
                x += cell_w + GAP
            y += cell_h + GAP
        path = os.path.join(out_dir, scene + ".png")
        sheet.save(path)
        print(path)


if __name__ == "__main__":
    main()
