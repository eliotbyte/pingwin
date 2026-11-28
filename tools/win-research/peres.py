"""Minimal reader for resources in Windows PE files (DLL/EXE/MSSTYLES).

Used only to inspect Windows UI data (theme properties, images, layout
markup) as reference. Nothing extracted with it is committed to the repo.
"""
import struct


class PE:
    def __init__(self, path):
        self.data = open(path, 'rb').read()
        d = self.data
        e_lfanew = struct.unpack_from('<I', d, 0x3C)[0]
        assert d[e_lfanew:e_lfanew + 4] == b'PE\0\0', 'not a PE file'
        coff = e_lfanew + 4
        nsec, = struct.unpack_from('<H', d, coff + 2)
        opt_size, = struct.unpack_from('<H', d, coff + 16)
        opt = coff + 20
        magic, = struct.unpack_from('<H', d, opt)
        dd = opt + (96 if magic == 0x10B else 112)
        self.rsrc_rva, self.rsrc_size = struct.unpack_from('<II', d, dd + 2 * 8)
        self.sections = []
        sec = opt + opt_size
        for i in range(nsec):
            name = d[sec:sec + 8].rstrip(b'\0').decode(errors='replace')
            vsize, va, rsize, rptr = struct.unpack_from('<IIII', d, sec + 8)
            self.sections.append((name, va, max(vsize, rsize), rptr))
            sec += 40

    def rva2off(self, rva):
        for _, va, size, ptr in self.sections:
            if va <= rva < va + size:
                return rva - va + ptr
        raise ValueError(hex(rva))

    def _name(self, base, val):
        if val & 0x80000000:
            off = base + (val & 0x7FFFFFFF)
            n, = struct.unpack_from('<H', self.data, off)
            return self.data[off + 2:off + 2 + 2 * n].decode('utf-16-le')
        return val

    def _dir(self, base, off):
        d = self.data
        nnamed, nid = struct.unpack_from('<HH', d, off + 12)
        for i in range(nnamed + nid):
            name, child = struct.unpack_from('<II', d, off + 16 + 8 * i)
            yield self._name(base, name), child

    def resources(self):
        """Yield (type, name, lang, bytes) for every resource."""
        if not self.rsrc_rva:
            return
        base = self.rva2off(self.rsrc_rva)
        d = self.data
        for t, c1 in self._dir(base, base):
            for n, c2 in self._dir(base, base + (c1 & 0x7FFFFFFF)):
                for lang, c3 in self._dir(base, base + (c2 & 0x7FFFFFFF)):
                    rva, size = struct.unpack_from('<II', d, base + c3)
                    o = self.rva2off(rva)
                    yield t, n, lang, d[o:o + size]


RT = {1: 'CURSOR', 2: 'BITMAP', 3: 'ICON', 4: 'MENU', 5: 'DIALOG', 6: 'STRING',
      10: 'RCDATA', 12: 'GROUP_CURSOR', 14: 'GROUP_ICON', 16: 'VERSION', 24: 'MANIFEST'}


def type_name(t):
    return RT.get(t, t) if isinstance(t, int) else t


if __name__ == '__main__':
    import sys, collections
    for path in sys.argv[1:]:
        c = collections.Counter()
        names = collections.defaultdict(list)
        for t, n, l, b in PE(path).resources():
            c[type_name(t)] += 1
            if len(names[type_name(t)]) < 6:
                names[type_name(t)].append(n)
        print(path)
        for k, v in c.items():
            print(f'  {k}: {v}  e.g. {names[k]}')
