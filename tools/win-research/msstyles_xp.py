"""Parse a Windows XP .msstyles theme (INI-based, e.g. Luna) into the same
readable format that msstyles.py produces for Vista/7 themes.

Usage:
    python3 msstyles_xp.py THEME.msstyles VSSYM32.H,VSSTYLE.H OUT_DIR [COLOR_INI]

COLOR_INI is the TEXTFILE resource to read, e.g. NORMALBLUE_INI (default),
NORMALHOMESTEAD_INI or NORMALMETALLIC_INI. Writes OUT_DIR/properties.json,
OUT_DIR/statenames.json and OUT_DIR/images/<name>.png.
The output is local reference data and must not be committed.
"""
import io
import json
import os
import re
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from peres import PE, type_name  # noqa: E402
from msstyles import load_header, part_state_names  # noqa: E402
from uifile import dib_to_png  # noqa: E402

ENUMS = {
    'SIZINGTYPE': {'truesize': 0, 'stretch': 1, 'tile': 2},
    'IMAGELAYOUT': {'vertical': 0, 'horizontal': 1},
    'BGTYPE': {'imagefile': 0, 'borderfill': 1, 'none': 2},
}


# INI section names are case-insensitive; use the usual spelling.
CANON = {'button': 'Button', 'edit': 'Edit', 'spin': 'Spin', 'scrollbar': 'ScrollBar',
         'combobox': 'ComboBox', 'listbox': 'ListBox', 'globals': 'globals',
         'sysmetrics': 'SysMetrics'}


def canon_class(cls):
    parts = cls.split('::')
    parts[-1] = CANON.get(parts[-1].lower(), parts[-1])
    return '::'.join(parts)


def find_member(enums, cls, kind, name, part_member=None):
    """Map 'PushButton' in class 'Button' to (1, 'BP_PUSHBUTTON')."""
    base = cls.split('::')[-1].upper()
    want = name.upper()
    tables = [enums.get(base + kind, {})]
    if kind == 'STATES':
        if part_member:
            tables.insert(0, enums.get(part_member.split('_', 1)[-1] + 'STATES', {}))
        tables += [v for k, v in enums.items() if k.endswith('STATES')]
    for table in tables:
        for val, member in table.items():
            if member.split('_', 1)[-1] == want:
                return val, member
    return None, name


def parse_value(key, raw):
    v = raw.split(';')[0].strip()
    k = key.upper()
    if k in ENUMS:
        return ENUMS[k].get(v.lower(), v), 'ENUM'
    if v.lower() in ('true', 'false'):
        return v.lower() == 'true', 'BOOL'
    if re.fullmatch(r'-?\d+', v):
        return int(v), 'INT'
    if re.fullmatch(r'\d+\s+\d+\s+\d+', v):
        r, g, b = (int(x) for x in v.split())
        return '#%02x%02x%02x' % (r, g, b), 'COLOR'
    if re.fullmatch(r'-?\d+(\s*,\s*-?\d+)+', v):
        return [int(x) for x in v.split(',')], 'MARGINS'
    if k.startswith('IMAGEFILE') or k == 'GLYPHIMAGEFILE':
        return {'image': re.sub(r'[\\/.]', '_', v).upper()}, 'FILENAME'
    if k.endswith('FONT') or k == 'FONT':
        return {'font': v}, 'FONT'
    return v, 'STRING'


def bitmap_png(dib, transparent):
    """Convert a BITMAP resource; magenta (or the given colour) becomes clear."""
    png = dib_to_png(dib, premultiplied=False)  # XP: straight alpha
    if not png or transparent is None:
        return png
    from PIL import Image
    img = Image.open(io.BytesIO(png)).convert('RGBA')
    px = img.load()
    tr = tuple(int(transparent[i:i + 2], 16) for i in (1, 3, 5))
    for y in range(img.height):
        for x in range(img.width):
            if px[x, y][:3] == tr:
                px[x, y] = (0, 0, 0, 0)
    out = io.BytesIO()
    img.save(out, 'PNG')
    return out.getvalue()


def main():
    theme, header, outdir = sys.argv[1:4]
    color = sys.argv[4] if len(sys.argv) > 4 else 'NORMALBLUE_INI'
    props_names, enums = load_header(header)
    res, bitmaps = {}, {}
    for t, n, lang, b in PE(theme).resources():
        tn = type_name(t)
        if tn == 'TEXTFILE':
            res[n] = b.decode('utf-16-le', 'replace') if b[1:2] == b'\0' else b.decode('latin1')
        elif tn == 'BITMAP':
            bitmaps[n] = b
    text = res[color]
    ids = {v: k for k, v in props_names.items()}
    out, transparent_for = [], {}
    section = None
    for line in text.splitlines():
        line = line.strip()
        if not line or line.startswith(';'):
            continue
        m = re.fullmatch(r'\[(.+?)\]\s*(?:;.*)?', line)
        if m:
            section = m.group(1)
            continue
        if '=' not in line or section is None:
            continue
        key, raw = (x.strip() for x in line.split('=', 1))
        sm = re.fullmatch(r'([\w:]+)(?:\.(\w+))?(?:\((\w+)\))?', section)
        if not sm:
            continue
        cls, part_name, state_name = canon_class(sm.group(1)), sm.group(2), sm.group(3)
        part, pname = find_member(enums, cls, 'PARTS', part_name) if part_name else (0, '')
        state, sname = (find_member(enums, cls, 'STATES', state_name, pname) if state_name else (0, ''))
        value, vtype = parse_value(key, raw)
        prop = key.upper()
        out.append({'class': cls, 'part': part if part is not None else part_name,
                    'partName': pname, 'state': state if state is not None else state_name,
                    'stateName': sname, 'prop': prop, 'propId': ids.get(prop, 0),
                    'type': vtype, 'value': value})
    # Transparent colour applies per section; collect it with the images.
    by_key = {}
    for p in out:
        by_key.setdefault((p['class'], p['part'], p['state']), {})[p['prop']] = p['value']
    for k, ps in by_key.items():
        tr = ps.get('TRANSPARENTCOLOR') if ps.get('TRANSPARENT') else None
        for pk, pv in ps.items():
            if pk.startswith('IMAGEFILE') or pk == 'GLYPHIMAGEFILE':
                transparent_for.setdefault(pv['image'], tr)
    os.makedirs(os.path.join(outdir, 'images'), exist_ok=True)
    n = 0
    for name, dib in bitmaps.items():
        # Magenta is the transparency key across Luna; the Transparent flag is
        # often inherited from the class section, so apply it everywhere.
        png = bitmap_png(dib, transparent_for.get(name) or '#ff00ff')
        if png:
            open(os.path.join(outdir, 'images', '%s.png' % name), 'wb').write(png)
            n += 1
    json.dump(out, open(os.path.join(outdir, 'properties.json'), 'w'), ensure_ascii=False, indent=1)
    names = {}
    for p in out:
        if isinstance(p['part'], int) and p['part']:
            key = '%s|%d' % (p['class'], p['part'])
            if key not in names:
                names[key] = {st: part_state_names(p['class'], p['part'], st, enums)[1]
                              for st in range(1, 21)}
    json.dump(names, open(os.path.join(outdir, 'statenames.json'), 'w'))
    classes = {p['class'] for p in out}
    unnamed = sum(1 for p in out if not isinstance(p['part'], int))
    print('%s: %d properties, %d classes, %d images, %d parts without a known id'
          % (color, len(out), len(classes), n, unnamed))


if __name__ == '__main__':
    main()
