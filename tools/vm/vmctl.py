#!/usr/bin/env python3
"""Poke a VM by hand through QMP: screenshot, click, keys. For steps a script
cannot foresee (Windows Setup's product key page, a one-off dialog).

    tools/vm/vmctl.py VM shot OUT.png
    tools/vm/vmctl.py VM click X Y [right]      (screen pixels of the last shot)
    tools/vm/vmctl.py VM key ctrl alt delete    (QEMU qcodes, pressed together)
    tools/vm/vmctl.py VM type 'text'            (US layout: letters, digits, space . - / \\ :)
"""
import os
import sys
import tempfile
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qmp import QMP, png_size  # noqa: E402


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    vm, cmd, args = sys.argv[1], sys.argv[2], sys.argv[3:]
    with QMP(vm) as q:
        if cmd == "shot":
            q.screendump(args[0])
            print(args[0], png_size(args[0]))
        elif cmd == "click":
            tmp = os.path.join(tempfile.gettempdir(), f".vmctl-{os.getpid()}.png")
            q.screendump(tmp)
            scr = png_size(tmp)
            os.remove(tmp)
            q.click(int(args[0]), int(args[1]), scr, button=args[2] if len(args) > 2 else "left")
        elif cmd == "key":
            q.key(*args)
        elif cmd == "type":
            names = {" ": ["spc"], ".": ["dot"], "-": ["minus"], "/": ["slash"],
                     "\\": ["backslash"], ":": ["shift", "semicolon"], "\n": ["ret"], "_": ["shift", "minus"]}
            for ch in args[0]:
                keys = names.get(ch) or (["shift", ch.lower()] if ch.isupper() else [ch])
                q.key(*keys)
                time.sleep(0.05)
        else:
            sys.exit(__doc__)


if __name__ == "__main__":
    main()
