#!/usr/bin/env python3
"""The Start menu's layouts against every style: one grid, styles by layouts.

    tools/vm/layoutsheet.py [VM] [--scale 0.34]

The scenes `start-xp`, `start-seven`, `start-ten` and `start-eleven`
(tools/vm/scenes.py) shoot the same menu in each of the four layouts, in every
installed style (T28, ST-016/017). This puts them in one picture: one row per
style, one column per layout, the layout's name over each column - the sheet
"start-layouts" of the task. Written to
research/vm/VM/sheets/start-layouts.png, its path printed.
"""

import argparse
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
GAP = 8
LABEL = 28
COLUMNS = [("start-xp", "XP"), ("start-seven", "7"),
           ("start-ten", "10"), ("start-eleven", "11")]


def font(size):
    for path in ("/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf",
                 "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("name", nargs="?", default="neon-6.8")
    ap.add_argument("--scale", type=float, default=0.34)
    ap.add_argument("--style", action="append", help="style folder, e.g. xp-blue-light; repeatable")
    a = ap.parse_args()

    root = os.path.join(REPO, "research", "vm", a.name, "scenes")
    styles = sorted(d for d in os.listdir(root) if os.path.isdir(os.path.join(root, d)))
    if a.style:
        styles = [s for s in styles if s in a.style]
    big, small = font(18), font(14)

    cells = {}
    for s in styles:
        for scene, _ in COLUMNS:
            path = os.path.join(root, s, scene + ".png")
            if os.path.exists(path):
                im = Image.open(path).convert("RGB")
                cells[(s, scene)] = im.resize((round(im.width * a.scale), round(im.height * a.scale)))
    if not cells:
        sys.exit(f"{a.name}: no start-<layout> shots; run scenes.py with those scenes")

    cell_w = max(im.width for im in cells.values())
    cell_h = max(im.height for im in cells.values())
    width = GAP + LABEL + len(COLUMNS) * (cell_w + GAP)
    height = LABEL + len(styles) * (cell_h + LABEL + GAP) + GAP
    sheet = Image.new("RGB", (width, height), (40, 40, 44))
    draw = ImageDraw.Draw(sheet)
    draw.text((GAP, 4), "Start menu layouts: one row per style, one column per layout",
              font=big, fill=(255, 255, 255))
    for column, (_, title) in enumerate(COLUMNS):
        draw.text((GAP + LABEL + column * (cell_w + GAP) + 4, LABEL - 22), title,
                  font=small, fill=(220, 220, 220))
    y = LABEL
    for s in styles:
        draw.text((GAP, y + 4), s, font=small, fill=(220, 220, 220))
        for column, (scene, _) in enumerate(COLUMNS):
            im = cells.get((s, scene))
            x = GAP + LABEL + column * (cell_w + GAP)
            if im:
                sheet.paste(im, (x, y))
            else:
                draw.text((x + 8, y + 8), "no shot", font=small, fill=(140, 140, 140))
        y += cell_h + LABEL + GAP
    out_dir = os.path.join(REPO, "research", "vm", a.name, "sheets")
    os.makedirs(out_dir, exist_ok=True)
    path = os.path.join(out_dir, "start-layouts.png")
    sheet.save(path)
    print(path)


if __name__ == "__main__":
    main()
