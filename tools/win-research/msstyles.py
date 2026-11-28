"""Parse a Windows .msstyles theme into readable data.

Usage:
    python3 msstyles.py THEME.msstyles VSSYM32.H,VSSTYLE.H OUT_DIR [THEME.msstyles.mui]

Writes OUT_DIR/properties.json and OUT_DIR/images/<id>.png.
The header (vssym32.h, e.g. from Wine) only provides names for the numeric
ids. The output is reference data for local study and must not be committed.
"""
import io
import json
import os
import re
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from peres import PE, type_name  # noqa: E402

TYPES = {200: 'ENUM', 201: 'STRING', 202: 'INT', 203: 'BOOL', 204: 'COLOR',
         205: 'MARGINS', 206: 'FILENAME', 207: 'SIZE', 208: 'POSITION',
         209: 'RECT', 210: 'FONT', 211: 'INTLIST', 212: 'HBITMAP',
         213: 'DISKSTREAM', 214: 'STREAM', 215: 'BITMAPREF', 216: 'FLOAT',
         217: 'FLOATLIST'}


def load_header(path):
    """Return (prop names by id, enum dict name -> {value: member})."""
    text = ''.join(open(x, encoding='utf-8', errors='replace').read()
                   for x in path.split(','))
    props = {}
    for name, val in re.findall(r'#define\s+TMT_(\w+)\s+(\d+)', text):
        props.setdefault(int(val), name)
    enums = {}
    for ename, body in re.findall(r'enum\s+(\w+)\s*\{(.*?)\}', text, re.S):
        members, cur = {}, 0
        for item in body.split(','):
            item = re.sub(r'/\*.*?\*/|//.*', '', item).strip()
            if not item:
                continue
            m = re.match(r'(\w+)\s*(?:=\s*(-?\w+))?', item)
            if not m:
                continue
            if m.group(2) is not None:
                try:
                    cur = int(m.group(2), 0)
                except ValueError:
                    continue
            members[cur] = m.group(1)
            cur += 1
        enums[ename.upper()] = members
    return props, enums


def string_table(path):
    """Read a STRINGTABLE from a PE/MUI file into {id: text}."""
    out = {}
    if not path:
        return out
    for t, n, lang, b in PE(path).resources():
        if t != 6:
            continue
        off = 0
        for i in range(16):
            ln, = struct.unpack_from('<H', b, off)
            off += 2
            if ln:
                out[(n - 1) * 16 + i] = b[off:off + 2 * ln].decode('utf-16-le')
            off += 2 * ln
    return out


def class_list(cmap):
    # Names are NUL-terminated and padded to 8 bytes, so padding shows up as
    # extra empty strings. Real class names are never empty.
    return [n for n in cmap.decode('utf-16-le').split('\0') if n]


def base_class(name):
    # "Explorer::TreeView" -> "TREEVIEW", "Start::Button" -> "BUTTON"
    return name.split('::')[-1].replace('Style', '').upper()


def part_state_names(cls, part, state, enums):
    b = base_class(cls)
    parts = enums.get(b + 'PARTS', {})
    pname = parts.get(part, str(part)) if part else ''
    sname = str(state) if state else ''
    if part and state:
        short = re.sub(r'^[A-Z]+_', '', pname)
        for key in (short + 'STATES', b + 'STATES'):
            if key in enums and state in enums[key]:
                sname = enums[key][state]
                break
    elif state and (b + 'STATES') in enums:
        sname = enums[b + 'STATES'].get(state, sname)
    return pname, sname


def decode_value(ptype, data, short):
    try:
        return _decode_value(ptype, data, short)
    except struct.error:
        return {'raw': data.hex(), 'short': short}


def _decode_value(ptype, data, short):
    t = TYPES.get(ptype, ptype)
    if not data:
        return short
    if t in ('INT', 'ENUM', 'BOOL', 'FILENAME', 'HBITMAP', 'BITMAPREF'):
        return struct.unpack_from('<i', data)[0]
    if t == 'COLOR':
        v = struct.unpack_from('<I', data)[0]
        return '#%02x%02x%02x' % (v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF)
    if t in ('MARGINS', 'RECT'):
        return list(struct.unpack_from('<4i', data))
    if t in ('SIZE', 'POSITION'):
        return list(struct.unpack_from('<2i', data))
    if t == 'INTLIST':
        n = struct.unpack_from('<i', data)[0]
        return list(struct.unpack_from('<%di' % n, data, 4))
    if t == 'FLOAT':
        return struct.unpack_from('<f', data)[0]
    if t == 'FLOATLIST':
        n = struct.unpack_from('<i', data)[0]
        return [round(x, 4) for x in struct.unpack_from('<%df' % n, data, 4)]
    if t == 'STRING':
        return data.decode('utf-16-le').rstrip('\0')
    if t == 'FONT':
        # LOGFONTW: height, width, escapement, orientation, weight,
        # 8 bytes of flags, then 32 UTF-16 face name chars.
        h, w, _, _, weight = struct.unpack_from('<5i', data)
        italic = data[20]
        face = data[28:28 + 64].decode('utf-16-le').split('\0')[0]
        return {'face': face, 'height': h, 'weight': weight, 'italic': bool(italic)}
    return data.hex()


out_names = [{}]


def parse(theme, header, mui=None):
    pe = PE(theme)
    res = {}
    images = {}
    for t, n, lang, b in pe.resources():
        t = type_name(t)
        if t == 'IMAGE':
            images[n] = b
        else:
            res[(t, n)] = b
    props, enums = load_header(header)
    strings = string_table(mui)
    classes = class_list(res[('CMAP', 'CMAP')])
    var = res[('VARIANT', 'NORMAL')]
    out, off, resyncs = [], 0, 0

    def plausible(o):
        if o + 32 > len(var):
            return False
        n, t, c, p, s, _, _, sz = struct.unpack_from('<8i', var, o)
        return (t in TYPES and 0 < n < 20000 and 0 <= c < len(classes)
                and 0 <= p < 1000 and 0 <= s < 1000 and 0 <= sz < 65536)

    while off + 32 <= len(var):
        if not plausible(off):
            # Some records carry extra padding; skip ahead to the next
            # header that looks valid.
            nxt = next((o for o in range(off + 4, min(off + 256, len(var)), 4)
                        if plausible(o)), None)
            if nxt is None:
                break
            off, resyncs = nxt, resyncs + 1
        name, ptype, cid, part, state, short, _, size = struct.unpack_from('<8i', var, off)
        if short:
            # "Short" record: the value is a reference (image id, string id
            # with font description, ...) stored in the header itself.
            data = b''
            off += 32
        else:
            data = var[off + 32:off + 32 + size]
            off += 32 + ((size + 7) // 8) * 8
        cls = classes[cid] if 0 <= cid < len(classes) else str(cid)
        pname, sname = part_state_names(cls, part, state, enums)
        out.append({
            'class': cls, 'part': part, 'partName': pname,
            'state': state, 'stateName': sname,
            'prop': props.get(name, str(name)), 'propId': name,
            'type': TYPES.get(ptype, str(ptype)),
            'value': decode_value(ptype, data, short),
        })
        if short and TYPES.get(ptype) == 'FONT' and short in strings:
            out[-1]['value'] = {'stringId': short, 'font': strings[short]}
        elif short and TYPES.get(ptype) == 'FILENAME':
            out[-1]['value'] = {'image': short}
    # Names for every state of every part, so viewers can label all frames
    # of an image strip, not only states that have their own properties.
    names = {}
    for x in out:
        if not x['part']:
            continue
        key = '%s|%d' % (x['class'], x['part'])
        if key in names:
            continue
        names[key] = {s: part_state_names(x['class'], x['part'], s, enums)[1]
                      for s in range(1, 21)}
    out_names[0] = names
    if resyncs:
        print('note: resynced %d times while reading properties' % resyncs, file=sys.stderr)
    return out, images


def unpremultiply(png):
    """Theme PNGs store premultiplied alpha (colour <= alpha in every pixel).

    Browsers and Qt expect straight alpha, so semi-transparent pixels would
    look too dark. Convert when the image is clearly premultiplied.
    """
    try:
        from PIL import Image
    except ImportError:
        return png, False
    img = Image.open(io.BytesIO(png))
    if img.mode != 'RGBA':
        return png, False
    px = img.tobytes()
    semi = False
    for i in range(0, len(px), 4):
        a = px[i + 3]
        if px[i] > a or px[i + 1] > a or px[i + 2] > a:
            return png, False
        if 0 < a < 255:
            semi = True
    if not semi:
        return png, False
    out = bytearray(px)
    for i in range(0, len(out), 4):
        a = out[i + 3]
        if 0 < a < 255:
            for c in range(3):
                out[i + c] = min(255, (out[i + c] * 255 + a // 2) // a)
    buf = io.BytesIO()
    Image.frombytes('RGBA', img.size, bytes(out)).save(buf, 'PNG')
    return buf.getvalue(), True


def main():
    theme, header, outdir = sys.argv[1:4]
    mui = sys.argv[4] if len(sys.argv) > 4 else None
    os.makedirs(os.path.join(outdir, 'images'), exist_ok=True)
    out, images = parse(theme, header, mui)
    fixed = 0
    for k, b in images.items():
        ext = 'png' if b[:8] == b'\x89PNG\r\n\x1a\n' else 'bin'
        if ext == 'png':
            b, changed = unpremultiply(b)
            fixed += changed
        open(os.path.join(outdir, 'images', '%s.%s' % (k, ext)), 'wb').write(b)
    if fixed:
        print('converted %d images from premultiplied alpha' % fixed)
    # The DWM frame atlas (STREAM resource, Windows 7) is stored the same way.
    for t, n, lang, b in PE(theme).resources():
        if type_name(t) == 'STREAM' and b[:8] == b'\x89PNG\r\n\x1a\n':
            open(os.path.join(outdir, 'atlas.png'), 'wb').write(unpremultiply(b)[0])
    json.dump(out, open(os.path.join(outdir, 'properties.json'), 'w'),
              ensure_ascii=False, indent=1)
    json.dump(out_names[0], open(os.path.join(outdir, 'statenames.json'), 'w'),
              ensure_ascii=False)
    classes = sorted({p['class'] for p in out})
    print('%d properties, %d classes, %d images' % (len(out), len(classes), len(images)))


if __name__ == '__main__':
    main()
