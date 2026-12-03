"""Talk to a test VM's QEMU monitor (QMP): screenshots, mouse and keyboard.

QEMU serves one QMP client at a time, so every call here connects, does its
work and disconnects; live.sh and scenes.py can then take turns.
"""
import json
import os
import socket
import struct
import time
import zlib

VM_ROOT = os.environ.get("VM_ROOT", os.path.expanduser("~/VMs"))


class QMP:
    def __init__(self, name, retries=50):
        path = os.path.join(VM_ROOT, name, "qmp.sock")
        for attempt in range(retries):
            try:
                self.sock = socket.socket(socket.AF_UNIX)
                self.sock.settimeout(10)
                self.sock.connect(path)
                self.f = self.sock.makefile("rw")
                line = self.f.readline()  # greeting; empty when another client holds the monitor
                if line:
                    break
            except OSError:
                pass
            self.close()
            time.sleep(0.1)
        else:
            raise RuntimeError(f"cannot connect to {path}")
        self.cmd("qmp_capabilities")

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        self.close()

    def close(self):
        # The file object holds its own reference to the socket: close both,
        # or QEMU keeps serving this client and the next one waits forever.
        if getattr(self, "f", None):
            self.f.close()
            self.f = None
        self.sock.close()

    def cmd(self, name, **args):
        self.f.write(json.dumps({"execute": name, "arguments": args} if args else {"execute": name}) + "\n")
        self.f.flush()
        while True:
            r = json.loads(self.f.readline())
            if "error" in r:
                raise RuntimeError(f"{name}: {r['error']['desc']}")
            if "return" in r:
                return r["return"]

    def screendump(self, path):
        self.cmd("screendump", filename=os.path.abspath(path), format="png")

    # The usb-tablet takes absolute positions in 0..32767 over the whole screen.
    def move(self, x, y, screen):
        w, h = screen
        self.cmd("input-send-event", events=[
            {"type": "abs", "data": {"axis": "x", "value": round(x * 32767 / (w - 1))}},
            {"type": "abs", "data": {"axis": "y", "value": round(y * 32767 / (h - 1))}}])

    def button(self, down, button="left"):
        self.cmd("input-send-event", events=[{"type": "btn", "data": {"down": down, "button": button}}])

    def hold(self, *names, down=True):
        """Press (down=True) or release keys on their own: a modifier a click
        is made with, e.g. Shift for a window menu."""
        self.cmd("input-send-event", events=[
            {"type": "key", "data": {"down": down, "key": {"type": "qcode", "data": n}}} for n in names])

    def click(self, x, y, screen, button="left", modifiers=()):
        """Click; `modifiers` (qcode names) are held around it, as Shift is
        for the window menu of a task button."""
        self.move(x, y, screen)
        time.sleep(0.15)
        if modifiers:
            self.hold(*modifiers, down=True)
            time.sleep(0.15)
        self.button(True, button)
        time.sleep(0.05)
        self.button(False, button)
        if modifiers:
            time.sleep(0.15)
            self.hold(*modifiers, down=False)

    def key(self, *names):
        """Press keys together, e.g. key('esc') or key('ctrl', 'alt', 't')."""
        self.cmd("send-key", keys=[{"type": "qcode", "data": n} for n in names])


def png_size(path):
    with open(path, "rb") as p:
        head = p.read(24)
    return struct.unpack(">II", head[16:24])


def output_off(path):
    """True for QEMU's black "Display output is not active" frame."""
    with open(path, "rb") as p:
        data = p.read()
    i, idat = 8, b""
    while i < len(data):
        n, kind = struct.unpack(">I4s", data[i:i + 8])
        if kind == b"IDAT":
            idat += data[i + 8:i + 8 + n]
        i += 12 + n
    raw = zlib.decompress(idat)
    return raw.count(0) > len(raw) * 0.99
