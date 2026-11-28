"""Pre-render a font the way Windows XP draws it, as a glyph atlas.

Usage:
    python3 bitmapfont.py FONT.ttf PX mono|gray OUT_PREFIX

Browsers cannot draw text like GDI: they antialias, skip TrueType hinting
in x and place glyphs at fractional positions, so 1px stems turn into 2px
smudges. XP draws Tahoma 8pt monochrome with the font's full TrueType
hinting and whole-pixel advances. FreeType's classic interpreter (v35) in
monochrome mode reproduces that pixel for pixel (checked against a real XP
screenshot); "gray" keeps the same hinting with antialiasing, for the fonts
XP smooths (the Trebuchet MS caption, Franklin Gothic in the Start menu).

Writes OUT_PREFIX.png (white glyphs, coverage in alpha) and OUT_PREFIX.json:
{"px", "ascent", "descent", "glyphs": {code: [x, y, w, h, dx, dy, advance]}}
where dx, dy put the glyph box relative to the pen on the baseline.
Output is derived from Microsoft's fonts and must not be committed.
"""
import json
import os
import sys

# Must be set before FreeType is loaded.
os.environ['FREETYPE_PROPERTIES'] = 'truetype:interpreter-version=35'
from PIL import Image, ImageFont  # noqa: E402

CHARS = [*range(0x20, 0x7f), *range(0xa0, 0x100), *range(0x400, 0x460),
         0x2013, 0x2014, 0x2018, 0x2019, 0x201c, 0x201d, 0x2026, 0x2022, 0x2116, 0x2192, 0x2190, 0x2191, 0x2193, 0x25b8]


def main(path, px, mode, out):
    px = int(px)
    font = ImageFont.truetype(path, px, layout_engine=ImageFont.Layout.BASIC)
    ascent, descent = font.getmetrics()
    glyphs, cells = {}, []
    for code in CHARS:
        ch = chr(code)
        if code != 0x20 and font.getmask(ch).getbbox() is None and font.getlength(ch) == 0:
            continue
        mask, (dx, dy) = font.getmask2(ch, mode='1' if mode == 'mono' else 'L', anchor='ls')
        im = Image.frombytes('L', mask.size, bytes(mask)) if mask.size[0] and mask.size[1] else None
        if im is not None and mode == 'mono':
            im = im.point(lambda v: 255 if v else 0)
        cells.append((code, im, dx, dy, round(font.getlength(ch))))
    # Pack in rows of at most 512px.
    x = y = rowh = 0
    placed = []
    for code, im, dx, dy, adv in cells:
        w, h = im.size if im else (0, 0)
        if x + w > 512:
            x, y, rowh = 0, y + rowh + 1, 0
        placed.append((code, im, x, y, w, h, dx, dy, adv))
        x += w + 1
        rowh = max(rowh, h)
    atlas = Image.new('RGBA', (512, y + rowh + 1), (255, 255, 255, 0))
    for code, im, gx, gy, w, h, dx, dy, adv in placed:
        if im:
            atlas.paste(Image.merge('RGBA', (*[Image.new('L', im.size, 255)] * 3, im)), (gx, gy))
        glyphs[code] = [gx, gy, w, h, dx, dy, adv]
    atlas.save(out + '.png')
    with open(out + '.json', 'w') as f:
        json.dump({'px': px, 'ascent': ascent, 'descent': descent, 'glyphs': glyphs}, f)
    print(f'{out}: {len(glyphs)} glyphs, ascent {ascent}, descent {descent}')


if __name__ == '__main__':
    main(*sys.argv[1:])
