"""Export bitmaps and icons from a Windows binary as PNG files.

Usage:
    python3 assets.py BINARY OUT_DIR [--icons all|ID,ID,...] [--sizes 16,32,48,256]

Bitmaps go to OUT_DIR/<id>.png, icons to OUT_DIR/icon_<id>_<size>.png.
Output is local reference data and must not be committed.
"""
import io
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from peres import PE, type_name  # noqa: E402
from uifile import dib_to_png  # noqa: E402


def icon_to_png(data):
    """Convert one RT_ICON entry (PNG or DIB with AND mask) to PNG bytes."""
    if data[:8] == b'\x89PNG\r\n\x1a\n':
        return data
    from PIL import Image
    hsize, w, h2, planes, bpp = struct.unpack_from('<IiiHH', data)
    h = h2 // 2
    if bpp == 32:
        px = data[hsize:hsize + w * h * 4]
        img = Image.frombytes('RGBA', (w, h), px, 'raw', 'BGRA', 0, -1)
        if all(a == 0 for a in img.getchannel('A').getdata()):
            img.putalpha(255)
    else:
        # Rebuild a DIB with the real height; apply the AND mask as alpha.
        dib = bytearray(data)
        struct.pack_into('<i', dib, 8, h)
        png = dib_to_png(bytes(dib))
        if not png:
            return None
        img = Image.open(io.BytesIO(png)).convert('RGBA')
        ncolors = (1 << bpp) if bpp <= 8 else 0
        stride = ((w * bpp + 31) // 32) * 4
        mask_off = hsize + ncolors * 4 + stride * h
        mstride = ((w + 31) // 32) * 4
        alpha = Image.new('L', (w, h), 255)
        for y in range(h):
            row = data[mask_off + (h - 1 - y) * mstride:][:mstride]
            for x in range(w):
                if row and (row[x // 8] >> (7 - x % 8)) & 1:
                    alpha.putpixel((x, y), 0)
        img.putalpha(alpha)
    out = io.BytesIO()
    img.save(out, 'PNG')
    return out.getvalue()


def main():
    binary, outdir = sys.argv[1], sys.argv[2]
    args = sys.argv[3:]
    want_icons = None
    sizes = {16, 32, 48, 256}
    for i, a in enumerate(args):
        if a == '--icons':
            v = args[i + 1]
            want_icons = 'all' if v == 'all' else {int(x) if x.isdigit() else x for x in v.split(',')}
        if a == '--sizes':
            sizes = {int(x) for x in args[i + 1].split(',')}
    os.makedirs(outdir, exist_ok=True)
    icons, groups, nb = {}, {}, 0
    for t, n, lang, b in PE(binary).resources():
        tn = type_name(t)
        if tn == 'BITMAP':
            png = dib_to_png(b)
            if png:
                open(os.path.join(outdir, '%s.png' % n), 'wb').write(png)
                nb += 1
        elif tn == 'ICON':
            icons[n] = b
        elif tn == 'GROUP_ICON':
            groups[n] = b
    ni = 0
    if want_icons is not None:
        for gid, g in groups.items():
            if want_icons != 'all' and gid not in want_icons:
                continue
            count, = struct.unpack_from('<H', g, 4)
            best = {}
            for i in range(count):
                w, h, _, _, _, bpp, _, iid = struct.unpack_from('<BBBBHHIH', g, 6 + 14 * i)
                size = w or 256
                if size in sizes and bpp >= best.get(size, (0,))[0]:
                    best[size] = (bpp, iid)
            for size, (bpp, iid) in best.items():
                png = icon_to_png(icons.get(iid, b''))
                if png:
                    open(os.path.join(outdir, 'icon_%s_%d.png' % (gid, size)), 'wb').write(png)
                    ni += 1
    print('%d bitmaps, %d icon images' % (nb, ni))


if __name__ == '__main__':
    main()
