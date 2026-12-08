#!/usr/bin/env python3
"""Draw the Windows 10 Recycle Bin of the Win10 icon theme (T68).

The B00merang pack's picture is a see-through waste basket without a lid; at
48 px it reads as a mug, not as a bin (the owner's note). This draws the bin
Windows 10 itself shows: a pale blue plastic can with a lid and a handle, the
blue recycling mark on the front, and, for the full one, crumpled paper above
the rim. Our own artwork, so it can be committed; `build_win10_theme.py` puts
it over the pack's pictures for `user-trash` and `user-trash-full`.

    tools/icons/draw_win10_trash.py [--out tools/icons/win10-own]

Pillow only; every size is drawn at 8x and reduced, so the edges stay clean.
"""

from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image, ImageDraw

SIZES = (16, 22, 32, 48, 64, 128, 256)
SS = 8  # supersampling factor

PAPER = (250, 250, 252, 255)
GLASS_TOP = (247, 251, 254, 235)
GLASS_BOTTOM = (188, 214, 235, 235)
RIM = (127, 167, 198, 255)
BLUE = (27, 118, 210, 255)
BLUE_DARK = (20, 96, 174, 255)


def gradient(size: int, top, bottom) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for y in range(size):
        t = y / max(1, size - 1)
        d.line([(0, y), (size, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(top, bottom)))
    return img


def mask_polygon(w: int, points, radius: int = 0) -> Image.Image:
    mask = Image.new("L", (w, w), 0)
    ImageDraw.Draw(mask).polygon(points, fill=255)
    return mask


def arrow(d: ImageDraw.ImageDraw, start, end, width, colour):
    """One side of the recycling mark: a thick line with a head at its end."""
    import math

    x0, y0 = start
    x1, y1 = end
    angle = math.atan2(y1 - y0, x1 - x0)
    # stop the line short so the head sits on its end
    stop = (x1 - math.cos(angle) * width * 1.1, y1 - math.sin(angle) * width * 1.1)
    d.line([start, stop], fill=colour, width=width)
    tip = width * 1.5
    head = [
        (x1 + math.cos(angle) * tip, y1 + math.sin(angle) * tip),
        (x1 + math.cos(angle + 2.3) * tip, y1 + math.sin(angle + 2.3) * tip),
        (x1 + math.cos(angle - 2.3) * tip, y1 + math.sin(angle - 2.3) * tip),
    ]
    d.polygon(head, fill=colour)


def recycle(d: ImageDraw.ImageDraw, cx: float, cy: float, radius: float, width: int, colour):
    """The three arrows of the recycling mark, around a triangle."""
    import math

    points = []
    for k in range(3):
        a = math.radians(-90 + 120 * k)
        points.append((cx + radius * math.cos(a), cy + radius * math.sin(a)))
    for k in range(3):
        start = points[k]
        end = points[(k + 1) % 3]
        # start a little way along the side, so the arrows read separately
        dx, dy = end[0] - start[0], end[1] - start[1]
        start = (start[0] + dx * 0.18, start[1] + dy * 0.18)
        end = (end[0] - dx * 0.06, end[1] - dy * 0.06)
        arrow(d, start, end, width, colour)


def draw(size: int, full: bool) -> Image.Image:
    w = size * SS
    img = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    s = w / 256.0  # the design is drawn on a 256 grid

    # the can
    body = [(52 * s, 78 * s), (204 * s, 78 * s), (190 * s, 226 * s), (181 * s, 234 * s),
            (75 * s, 234 * s), (66 * s, 226 * s)]
    glass = gradient(w, GLASS_TOP, GLASS_BOTTOM)
    img.paste(glass, (0, 0), mask_polygon(w, body))
    d = ImageDraw.Draw(img)
    width = max(1, round(5 * s))
    d.line(body + [body[0]], fill=RIM, width=width, joint="curve")
    # the far inner edge seen through the plastic
    d.line([(66 * s, 92 * s), (190 * s, 92 * s)], fill=(255, 255, 255, 170), width=max(1, round(4 * s)))
    # a soft shading down the right side, so it does not look flat
    shade = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    ds = ImageDraw.Draw(shade)
    ds.polygon([(150 * s, 82 * s), (204 * s, 82 * s), (190 * s, 226 * s), (170 * s, 226 * s)],
               fill=(120, 150, 175, 40))
    img.alpha_composite(shade)

    # the recycling mark: three arrows around a triangle
    recycle(d, 128 * s, 158 * s, 46 * s, max(1, round(16 * s)), BLUE)

    # the lid, above the can
    lid = [44 * s, 56 * s, 212 * s, 82 * s]
    d.rounded_rectangle(lid, radius=8 * s, fill=GLASS_TOP, outline=RIM, width=width)
    handle = [104 * s, 38 * s, 152 * s, 60 * s]
    d.rounded_rectangle(handle, radius=9 * s, fill=GLASS_TOP, outline=RIM, width=width)

    if full:
        # crumpled paper over the rim
        d.polygon([(78 * s, 84 * s), (96 * s, 52 * s), (118 * s, 62 * s), (128 * s, 34 * s),
                   (152 * s, 58 * s), (176 * s, 46 * s), (184 * s, 86 * s)], fill=PAPER, outline=(196, 202, 208, 255))
        d.ellipse([112 * s, 40 * s, 146 * s, 74 * s], fill=PAPER, outline=(196, 202, 208, 255))
        d.line([(120 * s, 48 * s), (138 * s, 66 * s)], fill=(214, 219, 224, 255), width=max(1, round(3 * s)))
        d.line([(96 * s, 60 * s), (108 * s, 80 * s)], fill=(214, 219, 224, 255), width=max(1, round(3 * s)))

    return img.resize((size, size), Image.LANCZOS)


def main() -> int:
    repo = Path(__file__).resolve().parents[2]
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out", type=Path, default=repo / "tools/icons/win10-own")
    args = parser.parse_args()
    written = 0
    for name, full in (("user-trash", False), ("user-trash-full", True)):
        for size in SIZES:
            folder = args.out / "places" / str(size) if not full else args.out / "status" / str(size)
            folder.mkdir(parents=True, exist_ok=True)
            draw(size, full).save(folder / f"{name}.png", optimize=True)
            written += 1
    print(f"{written} pictures -> {args.out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
