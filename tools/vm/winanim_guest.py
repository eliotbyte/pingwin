#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Guest side of tools/vm/winanim.py: frames of a window animation from KWin.

Runs INSIDE a test VM, in the Plasma session (DBUS_SESSION_BUS_ADDRESS,
XDG_RUNTIME_DIR and WAYLAND_DISPLAY of the session must be set).

    python3 winanim_guest.py frame OUT.png [--at ABS]
    python3 winanim_guest.py film --outdir DIR --trigger FILE.js --times 0,30,60
    python3 winanim_guest.py film --outdir DIR --run "kdialog --msgbox hi" --times 0,30

`frame` asks KWin for the composited screen once, through
org.kde.KWin.ScreenShot2.CaptureActiveScreen, and writes it as a PNG. KWin
answers a second request **from the same process** with the picture it took
first (AGENTS.md, "Frames of an animation come from KWin"), so one frame is one
process: `film` starts one `frame` per moment, each sleeps until its moment and
then asks - that is how a 250 ms animation gets its frames.

The trigger is a KWin script: `film` writes nothing itself, the caller hands it
a file with JavaScript, which is loaded and started over D-Bus at the first
moment. The time of every frame is CLOCK_MONOTONIC, printed as JSON on stdout.
"""

import argparse
import json
import os
import subprocess
import sys
import time

import dbus
import dbus.mainloop.glib

SIZE = {}

BUS_NAME = "org.kde.KWin"
BUS_PATH = "/org/kde/KWin/ScreenShot2"
IFACE = "org.kde.KWin.ScreenShot2"
SCRIPTING_IFACE = "org.kde.kwin.Scripting"


def capture(path, at=None):
    """One frame, written to `path`. Returns (request time, done time, size)."""
    if at is not None:
        delay = at - time.monotonic()
        if delay > 0:
            time.sleep(delay)
    dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()
    shot = dbus.Interface(bus.get_object(BUS_NAME, BUS_PATH), IFACE)

    read_fd, write_fd = os.pipe()
    started = time.monotonic()
    # Options {} is "everything on": the frame as it is composited, cursor
    # included. The reply describes raw RGBA - read it as RGBA, not BGRA.
    try:
        reply = shot.CaptureActiveScreen({}, dbus.types.UnixFd(write_fd),
                                         signature="a{sv}h")
    finally:
        os.close(write_fd)
    width = int(reply["width"])
    height = int(reply["height"])
    stride = int(reply["stride"])
    fmt = int(reply["format"])

    chunks = []
    while True:
        chunk = os.read(read_fd, 1 << 20)
        if not chunk:
            break
        chunks.append(chunk)
    os.close(read_fd)
    data = b"".join(chunks)
    finished = time.monotonic()

    # The raw RGBA goes out as it comes and the caller makes the picture: a
    # frame is taken by a process of its own (KWin answers a second request
    # from one process with the first picture), and a heavy child would be
    # slow to start and starve the others when a dozen are planned at once.
    with open(path, "wb") as f:
        f.write(data)
    SIZE.update(width=width, height=height, stride=stride)
    return started, finished


def frame(args):
    started, finished = capture(args.out, args.at)
    print(json.dumps({"file": os.path.abspath(args.out),
                      "width": SIZE["width"], "height": SIZE["height"], "stride": SIZE["stride"],
                      "start": started, "end": finished}))
    return 0


def trigger(script="", command=""):
    """The moment 0: a KWin script loaded and started over D-Bus, or a program
    started (a window that opens has no window to write a script about yet).
    Returns the time the trigger went out."""
    sent = time.monotonic()
    if command:
        subprocess.Popen(["setsid", "-f", "/bin/sh", "-c", command],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return sent
    dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()
    scripting = dbus.Interface(bus.get_object(BUS_NAME, "/Scripting"), SCRIPTING_IFACE)
    scripting.loadScript(script)
    scripting.start()
    return sent


def film(args):
    os.makedirs(args.outdir, exist_ok=True)
    times = [float(t) for t in args.times.split(",") if t != ""]
    here = os.path.abspath(__file__)
    # Everything is planned against one start moment: the children are spawned
    # first (their own start-up is absorbed by the sleep), then the trigger
    # goes out at moment 0.
    start = time.monotonic() + args.lead / 1000.0
    children = []
    for index, offset in enumerate(times):
        out = os.path.join(args.outdir, "%03d.rgba" % (index + 1))
        child = subprocess.Popen(
            [sys.executable, here, "frame", out,
             "--at", repr(start + offset / 1000.0)],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        children.append((offset, out, child))

    # Wait until the first moment is close, then pull the trigger once.
    delay = start - time.monotonic()
    if delay > 0:
        time.sleep(delay)
    sent = trigger(args.trigger, args.run)

    frames = []
    for offset, out, child in children:
        stdout, stderr = child.communicate()
        if child.returncode != 0:
            sys.stderr.write(stderr.decode("utf-8", "replace"))
            return 1
        info = json.loads(stdout.decode())
        info["offset"] = offset
        info["ms"] = round((info["start"] - sent) * 1000.0, 1)
        frames.append(info)
    print(json.dumps({"trigger": sent, "frames": frames}, indent=1))
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)

    shot = sub.add_parser("frame")
    shot.add_argument("out")
    shot.add_argument("--at", type=float, default=None,
                      help="CLOCK_MONOTONIC moment to take the frame at")
    shot.set_defaults(func=frame)

    movie = sub.add_parser("film")
    movie.add_argument("--outdir", required=True)
    movie.add_argument("--trigger", default="")
    movie.add_argument("--run", default="", help="a command to start at the trigger instead")
    movie.add_argument("--times", default="0,30,60,90")
    movie.add_argument("--lead", type=float, default=800,
                       help="ms between spawning the frames and the trigger")
    movie.set_defaults(func=film)

    args = parser.parse_args()
    sys.exit(args.func(args))


if __name__ == "__main__":
    main()
