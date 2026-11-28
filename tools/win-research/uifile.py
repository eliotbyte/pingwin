"""Convert Windows DirectUI markup (UIFILE resources) into readable JSON.

Usage:
    python3 uifile.py OUT_DIR THEME_PROPERTIES.json BINARY[:MUI] [BINARY[:MUI] ...]

For every UIFILE resource in the given binaries this writes
OUT_DIR/<binary>_<id>.json with the element tree, and resolves:
  gtc(Class, part, state, prop)  -> colour from the parsed .msstyles data
  gtf(Class, part, state)        -> font from the parsed .msstyles data
  dtb(Class, part, state)        -> reference to a themed background
  resstr(id, library(x.dll))     -> text from the binary's string table
  graphic(id, ...)/resbmp(id...) -> bitmap exported as OUT_DIR/bitmaps/*.png
The output is local reference data and must not be committed.
"""
import io
import json
import os
import re
import struct
import sys
import xml.etree.ElementTree as ET

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from peres import PE, type_name  # noqa: E402
from msstyles import string_table  # noqa: E402


def theme_index(path):
    idx = {}
    for p in json.load(open(path)):
        idx[(p['class'].lower(), p['part'], p['state'], p['propId'])] = p['value']
        idx.setdefault((p['class'].lower(), p['part'], p['state'], p['prop']), p['value'])
    return idx


def theme_lookup(idx, cls, part, state, prop):
    """Find a value, falling back to state 0 and part 0 like uxtheme does."""
    cls = cls.lower()
    candidates = [cls]
    if '::' in cls:
        candidates.append(cls.split('::')[-1])
    for c in candidates:
        for p, s in ((part, state), (part, 0), (0, 0)):
            if (c, p, s, prop) in idx:
                return idx[(c, p, s, prop)]
    return None


def dib_to_png(dib, premultiplied=True):
    """Wrap a DIB from a BITMAP resource into a BMP and convert to PNG.

    Windows 7 shell bitmaps use premultiplied alpha; Windows XP theme
    bitmaps use straight alpha (pass premultiplied=False).
    """
    try:
        from PIL import Image
    except ImportError:
        return None
    try:
        return _dib_to_png(dib, Image, premultiplied)
    except Exception:
        return None


def _dib_to_png(dib, Image, premultiplied=True):
    hsize, w, h, planes, bpp, comp = struct.unpack_from('<IiiHHI', dib)
    if bpp == 32 and comp in (0, 3):
        # 32-bit DIBs here carry premultiplied alpha that PIL would drop.
        stride = w * 4
        data = dib[hsize + (12 if comp == 3 and hsize == 40 else 0):]
        data = data[:stride * abs(h)]
        img = Image.frombytes('RGBA', (w, abs(h)), data, 'raw', 'BGRA', 0, -1 if h > 0 else 1)
        px = bytearray(img.tobytes())
        for i in (range(0, len(px), 4) if premultiplied else ()):
            a = px[i + 3]
            if 0 < a < 255:
                px[i] = min(255, px[i] * 255 // a)
                px[i + 1] = min(255, px[i + 1] * 255 // a)
                px[i + 2] = min(255, px[i + 2] * 255 // a)
        img = Image.frombytes('RGBA', img.size, bytes(px))
        out = io.BytesIO()
        img.save(out, 'PNG')
        return out.getvalue()
    ncolors = struct.unpack_from('<I', dib, 32)[0] if hsize >= 36 else 0
    if bpp <= 8:
        ncolors = ncolors or (1 << bpp)
    extra = 12 if comp == 3 and hsize == 40 else 0
    off = 14 + hsize + extra + ncolors * 4
    bmp = b'BM' + struct.pack('<IHHI', 14 + len(dib), 0, 0, off) + dib
    try:
        img = Image.open(io.BytesIO(bmp))
        img.load()
        out = io.BytesIO()
        img.save(out, 'PNG')
        return out.getvalue()
    except Exception:
        return None


class Resolver:
    def __init__(self, theme, outdir):
        self.theme = theme
        self.outdir = outdir
        self.strings = {}   # dll name (lower) -> {id: text}
        self.bitmaps = {}   # dll name (lower) -> {id: bytes}
        self.used = set()

    def add_binary(self, path, mui):
        name = os.path.basename(path).lower()
        st = string_table(mui) if mui else {}
        bm = {}
        for t, n, lang, b in PE(path).resources():
            tn = type_name(t)
            if tn == 'BITMAP' and isinstance(n, int):
                bm[n] = b
        self.strings[name] = st
        self.bitmaps[name] = bm

    def bitmap(self, lib, rid):
        b = self.bitmaps.get(lib, {}).get(rid)
        if b is None:
            return None
        fn = '%s_%d.png' % (lib, rid)
        if fn not in self.used:
            png = dib_to_png(b)
            if not png:
                return None
            os.makedirs(os.path.join(self.outdir, 'bitmaps'), exist_ok=True)
            open(os.path.join(self.outdir, 'bitmaps', fn), 'wb').write(png)
            self.used.add(fn)
        return 'bitmaps/' + fn

    def value(self, text, current_lib):
        """Return a structured description of an attribute value."""
        info = {'raw': text}
        refs = []
        for m in re.finditer(r'gtc\(\s*([\w:]+)\s*,\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)', text, re.I):
            v = theme_lookup(self.theme, m.group(1), int(m.group(2)), int(m.group(3)), int(m.group(4)))
            refs.append({'kind': 'color', 'class': m.group(1), 'part': int(m.group(2)),
                         'state': int(m.group(3)), 'prop': int(m.group(4)), 'value': v})
        for m in re.finditer(r'gtf\(\s*([\w:]+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)', text, re.I):
            v = theme_lookup(self.theme, m.group(1), int(m.group(2)), int(m.group(3)), 'FONT')
            refs.append({'kind': 'font', 'class': m.group(1), 'part': int(m.group(2)),
                         'state': int(m.group(3)), 'value': v})
        for m in re.finditer(r'dtb\(\s*([\w:]+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)', text, re.I):
            refs.append({'kind': 'themed', 'class': m.group(1), 'part': int(m.group(2)),
                         'state': int(m.group(3))})
        for m in re.finditer(r'argb\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)', text, re.I):
            a, r, g, b = (int(x) for x in m.groups())
            refs.append({'kind': 'color', 'value': 'rgba(%d,%d,%d,%.3f)' % (r, g, b, a / 255)})
        for m in re.finditer(r'resstr\(\s*(0x[0-9a-f]+|\d+)\s*(?:,\s*library\(\s*([\w.]+)\s*\))?\s*\)', text, re.I):
            lib = (m.group(2) or current_lib).lower()
            sid = int(m.group(1), 0)
            refs.append({'kind': 'string', 'id': sid, 'lib': lib,
                         'value': self.strings.get(lib, {}).get(sid)})
        for m in re.finditer(r'(?:graphic|resbmp)\(\s*(0x[0-9a-f]+|\d+)[^)]*?(?:library\(\s*([\w.]+)\s*\))?\s*\)', text, re.I):
            lib = (m.group(2) or current_lib).lower()
            rid = int(m.group(1), 0)
            refs.append({'kind': 'bitmap', 'id': rid, 'lib': lib, 'file': self.bitmap(lib, rid)})
        if refs:
            info['refs'] = refs
        return info


def convert(el, res, lib):
    node = {'tag': el.tag, 'attrs': {}, 'children': []}
    for k, v in el.attrib.items():
        node['attrs'][k] = res.value(v, lib)
    for ch in el:
        node['children'].append(convert(ch, res, lib))
    return node


def main():
    outdir, theme_json = sys.argv[1], sys.argv[2]
    os.makedirs(outdir, exist_ok=True)
    res = Resolver(theme_index(theme_json), outdir)
    bins = []
    for arg in sys.argv[3:]:
        path, _, mui = arg.partition(':')
        res.add_binary(path, mui or None)
        bins.append(path)
    index = []
    for path in bins:
        lib = os.path.basename(path).lower()
        for t, n, lang, b in PE(path).resources():
            if type_name(t) != 'UIFILE':
                continue
            text = b.decode('utf-8', 'replace').lstrip('﻿')
            try:
                root = ET.fromstring(text)
            except ET.ParseError as e:
                print('skip %s/%s: %s' % (lib, n, e), file=sys.stderr)
                continue
            tree = convert(root, res, lib)
            first = next(iter(root), None)
            resid = first.get('resid') if first is not None else None
            name = '%s_%s' % (lib, n)
            json.dump(tree, open(os.path.join(outdir, name + '.json'), 'w'), ensure_ascii=False)
            open(os.path.join(outdir, name + '.xml'), 'w').write(text.replace('\r', ''))
            index.append({'file': name, 'lib': lib, 'id': n, 'resid': resid, 'size': len(b)})
    json.dump(index, open(os.path.join(outdir, 'index.json'), 'w'), ensure_ascii=False, indent=1)
    print('%d markup files, %d bitmaps' % (len(index), len(res.used)))


if __name__ == '__main__':
    main()
