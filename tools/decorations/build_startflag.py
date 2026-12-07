#!/usr/bin/env python3
"""Write the XP Start button's flag for each screen ratio (T45).

    tools/decorations/build_startflag.py [FLAG_PNG]

Writes into plasma/plasmoids/io.gitgud.wackyideas.SevenStart/contents/ui/images/:

    flag.png        25x20  the original, pixel for pixel: XP's explorer.exe
                           BITMAP 143, the flag Windows draws on its Start
                           button (32-bit, the alpha in the fourth byte, not
                           premultiplied)
    flag@1.25x.png  31x25  the same flag at 125 %
    flag@1.5x.png   38x30  150 %
    flag@2x.png     50x40  200 %

XP has this flag at one size only: BITMAP 143 of explorer.exe is the largest
copy of the flat drawing in the system files (shell32.dll's icons and
msgina.dll/logonui have no bigger one; winbrand.dll's 275x174 logo is the
glossy 3D flag, a different drawing). The larger rasters are therefore the
bitmap's own outline, drawn again at each size - the panes' corners and the
edges' points below are read off the 25x20 bitmap (see the picture of it in
research/xp/real/10.png and tools/win-research/stand/scenes/xp.js, which draws
it at x 10, y 5 of the 30 px taskbar: 10 px from the button's left edge,
vertically centred, its own 20 px height).

Each pane keeps the pixel art's shading: its colour per row of the original
(median of the row's own pixels), stretched to the size. The dark bevel of the
panes' right and bottom edges and the grey shadow behind them are the
bitmap's too.
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

REPO = Path(__file__).resolve().parents[2]
SRC = REPO / "research" / "xp" / "assets" / "explorer" / "143.png"
OUT = (REPO / "plasma" / "plasmoids" / "io.gitgud.wackyideas.SevenStart"
       / "contents" / "ui" / "images")

# The bitmap's own size and the rasters beside it, per ratio.
SOURCE_SIZE = (25, 20)
FILES = (
    ("flag.png", 1.0),
    ("flag@1.25x.png", 1.25),
    ("flag@1.5x.png", 1.5),
    ("flag@2x.png", 2.0),
)
SUPERSAMPLE = 16

# The four panes as they lie in the 25x20 bitmap, clockwise from the top-left
# corner of each. The right column sits half a step lower and further right:
# that is the wave of the drawing.
PANES = {
    "orange": ((5.4, 0.9), (10.1, 1.3), (9.8, 8.1), (1.4, 8.3), (2.6, 3.6)),
    "blue": ((1.4, 8.3), (9.6, 8.1), (9.1, 16.4), (0.4, 15.3)),
    "green": ((12.4, 2.7), (18.5, 3.6), (17.5, 9.4), (11.7, 8.8)),
    "yellow": ((10.8, 10.7), (16.7, 11.4), (16.3, 17.0), (10.2, 17.3)),
}
# Left column first, then the right one, as the panes overlap along the wave.
ORDER = ("orange", "blue", "green", "yellow")
# Which rows of the bitmap a pane's colour comes from.
ROWS = {
    "orange": (1, 7),
    "blue": (9, 15),
    "green": (4, 9),
    "yellow": (11, 16),
}
# The dark bevel of a pane's right and bottom edge, and the drop shadow of the
# whole flag: the bitmap's own colours (its `k` pixels).
BEVEL = (0.9, 0.9)
BEVEL_COLOUR = (46, 46, 34)
SHADOW_OFFSET = (1.3, 1.3)
SHADOW_COLOUR = (60, 60, 60, 150)


def pane_colours(image: Image.Image):
    """The colour of every row of the original, per pane: the median of the
    row's own opaque pixels (the pane's top and bottom rows are all
    antialiasing, so those take the nearest row that has any)."""
    w, h = image.size
    px = image.load()

    def which(r, g, b):
        if r > 200 and 90 < g < 190 and b < 120:
            return "orange"
        if g > 150 and r < 200 and b < 100:
            return "green"
        if b > 140 and r < 140:
            return "blue"
        if r > 200 and g > 170 and b < 100:
            return "yellow"
        return None

    rows = {name: [[] for _ in range(h)] for name in PANES}
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 200:
                continue
            name = which(r, g, b)
            if name is not None:
                rows[name][y].append((r, g, b))
    colours = {}
    for name in PANES:
        first, last = ROWS[name]
        series = {}
        for y in range(h):
            samples = rows[name][y]
            if not samples:
                continue
            samples.sort(key=lambda c: c[0] + c[1] + c[2])
            series[y] = samples[len(samples) // 2]
        keep = sorted(y for y in series if first <= y <= last)
        if not keep:
            keep = sorted(series)
        picked = [series[y] for y in keep]
        colours[name] = (keep[0], keep[-1], picked)
    return colours


def sample_colour(series, y: float):
    """A pane's colour at a row of a larger raster, from its 1x rows."""
    first, last, picked = series
    if len(picked) == 1:
        return picked[0]
    t = (y - first) / max(1, last - first)
    t = min(max(t, 0.0), 1.0)
    at = t * (len(picked) - 1)
    i = int(at)
    j = min(i + 1, len(picked) - 1)
    f = at - i
    a = picked[i]
    b = picked[j]
    return (round(a[0] + (b[0] - a[0]) * f),
            round(a[1] + (b[1] - a[1]) * f),
            round(a[2] + (b[2] - a[2]) * f))


def scaled(points, ratio, scale):
    return [(x * ratio * scale, y * ratio * scale) for x, y in points]


def shifted(points, dx, dy):
    return [(x + dx, y + dy) for x, y in points]


def pane_mask(size, points, scale):
    mask = Image.new("L", (size[0] * scale, size[1] * scale), 0)
    ImageDraw.Draw(mask).polygon(points, fill=255)
    return mask


def draw_ratio(size, colours):
    """One raster, its panes filled with the original's row colours."""
    scale = SUPERSAMPLE
    big = (size[0] * scale, size[1] * scale)
    ratio = size[0] / SOURCE_SIZE[0]
    canvas = Image.new("RGBA", big, (0, 0, 0, 0))

    # The shadow: every pane's outline, moved down and right, as one shape.
    shadow_mask = Image.new("L", big, 0)
    shadow_draw = ImageDraw.Draw(shadow_mask)
    for name in ORDER:
        points = scaled(shifted(PANES[name], *SHADOW_OFFSET), ratio, scale)
        shadow_draw.polygon(points, fill=255)
    shadow = Image.new("RGBA", big, SHADOW_COLOUR)
    shadow.putalpha(shadow_mask.point(lambda v: v * SHADOW_COLOUR[3] // 255))
    canvas = Image.alpha_composite(canvas, shadow)

    for name in ORDER:
        points = scaled(PANES[name], ratio, scale)
        # The bevel: the pane's outline, drawn just outside its right and
        # bottom edges, dark, then the pane over it.
        bevel = Image.new("L", big, 0)
        ImageDraw.Draw(bevel).line(points + [points[0]], fill=255,
                                   width=max(1, round(BEVEL[0] * ratio * scale)),
                                   joint="curve")
        bevel_image = Image.new("RGBA", big, BEVEL_COLOUR + (255,))
        bevel_image.putalpha(bevel)
        canvas = Image.alpha_composite(canvas, bevel_image)
        # The pane itself: its colour per output row.
        flat = Image.new("RGBA", big, (0, 0, 0, 255))
        fpx = flat.load()
        series = colours[name]
        for y in range(big[1]):
            colour = sample_colour(series, (y + 0.5) * SOURCE_SIZE[1] / big[1])
            for x in range(big[0]):
                fpx[x, y] = colour + (255,)
        flat.putalpha(pane_mask(size, points, scale))
        canvas = Image.alpha_composite(canvas, flat)

    return canvas.resize(size, Image.Resampling.LANCZOS)


def main() -> None:
    source = Path(sys.argv[1]) if len(sys.argv) > 1 else SRC
    original = Image.open(source).convert("RGBA")
    if original.size != SOURCE_SIZE:
        sys.exit(f"{source}: {original.size}, expected {SOURCE_SIZE[0]}x{SOURCE_SIZE[1]}")
    colours = pane_colours(original)
    OUT.mkdir(parents=True, exist_ok=True)
    for name, ratio in FILES:
        path = OUT / name
        if ratio == 1.0:
            # The original itself: the flag Windows draws, pixel for pixel.
            original.save(path, optimize=True)
        else:
            size = (round(SOURCE_SIZE[0] * ratio), round(SOURCE_SIZE[1] * ratio))
            draw_ratio(size, colours).save(path, optimize=True)
        print(path.relative_to(REPO))


if __name__ == "__main__":
    main()
