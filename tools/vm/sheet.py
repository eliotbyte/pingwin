#!/usr/bin/env python3
"""Contact sheets of the stand's screenshots, for reviewing a change.

    tools/vm/sheet.py [VM] [--scene ID ...] [--style ID ...] [--scale 0.5]

For every scene: one row per style, the previous shot on the left and the
current one in the middle (scenes.py keeps the shot it replaces as
<scene>.prev.png), and on the right real Windows of that style when a
reference VM has the scene (tools/vm/reference.py: win10 for style 10, win11
for style 11; a dark style is compared with the VM's dark shots, shot with
`reference.py --dark` into scenes/reference-dark).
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
# Style folder prefix -> reference VM shot by tools/vm/reference.py.
REFERENCE = {"10-": "win10", "11-": "win11"}
LABEL = 28


def font(size):
    for path in ("/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf",
                 "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("name", nargs="?", default="neon-6.8")
    ap.add_argument("--scene", action="append", help="repeatable; default: every scene shot")
    ap.add_argument("--style", action="append", help="style folder, e.g. xp-blue-light; repeatable")
    ap.add_argument("--scale", type=float, default=0.5)
    ap.add_argument("--crop", metavar="X,Y,W,H",
                    help="cut every shot to this part of it before it goes on the sheet "
                         "(screenshot pixels); put the part that changed under the eye")
    ap.add_argument("--zoom", type=float, default=1.0, help="enlarge what the sheet shows")
    a = ap.parse_args()

    crop = None
    if a.crop:
        try:
            x, y, w, h = (int(v) for v in a.crop.split(","))
        except ValueError:
            sys.exit("--crop wants X,Y,W,H in pixels, e.g. 0,0,420,400")
        crop = (x, y, x + w, y + h)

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
            ref = next((os.path.join(REPO, "research", "vm", vm, "scenes",
                                     "reference-dark" if s.endswith("-dark") else "reference",
                                     scene + ".png")
                        for prefix, vm in REFERENCE.items() if s.startswith(prefix)), None)
            cells = [prev if os.path.exists(prev) else None, now, ref if ref and os.path.exists(ref) else None]
            cells = [Image.open(p).convert("RGB") if p else None for p in cells]
            if crop:
                cells = [im.crop(crop) if im else None for im in cells]
            factor = a.scale * a.zoom
            cells = [im.resize((round(im.width * factor), round(im.height * factor))) if im else None for im in cells]
            rows.append((s, cells))
        if not rows:
            print(f"{scene}: no shots", file=sys.stderr)
            continue
        cell_w = max(im.width for _, cells in rows for im in cells if im)
        cell_h = max(im.height for _, cells in rows for im in cells if im)
        width = GAP + 3 * (cell_w + GAP)
        height = LABEL + sum(LABEL + cell_h + GAP for _ in rows)
        sheet = Image.new("RGB", (width, height), (40, 40, 44))
        draw = ImageDraw.Draw(sheet)
        draw.text((GAP, 4), f"{scene}: before | after | real Windows"
                            + (f"  ({a.zoom:g}x, {a.crop})" if crop else ""), font=big, fill=(255, 255, 255))
        y = LABEL
        for s, cells in rows:
            draw.text((GAP, y + 4), s, font=small, fill=(220, 220, 220))
            y += LABEL
            for i, im in enumerate(cells):
                x = GAP + i * (cell_w + GAP)
                if im:
                    sheet.paste(im, (x, y))
                else:
                    draw.text((x + 8, y + 8), ("no previous shot", "", "no reference")[i], font=small, fill=(140, 140, 140))
            y += cell_h + GAP
        # A cropped sheet is the corner of the screen at a larger size: it
        # keeps its own name, so the full-screen sheet of the scene stays (T52
        # round 2).
        path = os.path.join(out_dir, scene + ("-corner" if crop else "") + ".png")
        sheet.save(path)
        print(path)


if __name__ == "__main__":
    main()
