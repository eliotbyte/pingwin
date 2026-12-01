#!/usr/bin/env python3
"""Build the XPLuna sound theme from the Windows XP sound files.

The XP scheme plays 35 files (`C:\\WINDOWS\\Media`); a Plasma sound theme is
one WAV per event name in `stereo/`, listed by `index.theme`. This script maps
the XP files onto the event names KDE uses and writes the theme.

    tools/sounds/make_sound_theme.py --src ~/xp-sounds --out plasma/sounds/XPLuna

The WAVs are committed, so building ATP needs no external source.
"""

from __future__ import annotations

import argparse
import shutil
import sys
from pathlib import Path

# KDE event name -> Windows XP file (without .wav)
EVENTS = {
    "system-startup": "Windows XP Startup",
    "desktop-login": "Windows XP Logon Sound",
    "desktop-logout": "Windows XP Logoff Sound",
    "desktop-unlock": "Windows XP Logon Sound",
    "system-shutdown": "Windows XP Shutdown",
    "dialog-error-critical": "Windows XP Critical Stop",
    "dialog-error-serious": "Windows XP Error",
    "dialog-error": "Windows XP Hardware Fail",
    "dialog-warning": "Windows XP Exclamation",
    "dialog-warning-auth": "chord",
    "dialog-information": "Windows XP Notify",
    "dialog-question": "Windows XP Ding",
    "dialog-calendar": "chimes",
    "bell": "Windows XP Default",
    "bell-window-system": "ding",
    "message-new-email": "notify",
    "message-new-instant": "Windows XP Balloon",
    "message-highlight": "tada",
    "device-added": "Windows XP Hardware Insert",
    "device-removed": "Windows XP Hardware Remove",
    "device-error": "Windows XP Hardware Fail",
    "battery-low": "Windows XP Battery Low",
    "battery-caution": "Windows XP Battery Critical",
    "battery-full": "Windows XP Start",
    "audio-volume-change": "notify",
    "power-plug": "Windows XP Hardware Insert",
    "power-unplug": "Windows XP Hardware Remove",
    "trash-empty": "Windows XP Recycle",
    "phone-incoming-call": "Windows XP Ringin",
    "phone-outgoing-call": "Windows XP Ringout",
    "theme-demo": "Windows XP Startup",
    "window-inactive-click": "Windows XP Menu Command",
    # not in KDE's own list, but the spec allows any event name
    "window-minimize": "Windows XP Minimize",
    "window-maximize": "Windows XP Restore",
}

INDEX = """[Sound Theme]
Name=XPLuna
Comment=Windows XP (Luna) sound scheme
Directories=stereo
Example=theme-demo

[stereo]
OutputProfile=stereo
"""


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--src", type=Path, required=True, help="folder with the XP .wav files")
    p.add_argument("--out", type=Path, required=True, help="theme folder, e.g. plasma/sounds/XPLuna")
    args = p.parse_args()

    missing = sorted({src for src in EVENTS.values() if not (args.src / f"{src}.wav").is_file()})
    if missing:
        print("missing WAV files: " + ", ".join(missing), file=sys.stderr)
        return 1

    stereo = args.out / "stereo"
    stereo.mkdir(parents=True, exist_ok=True)
    for event, src in EVENTS.items():
        shutil.copyfile(args.src / f"{src}.wav", stereo / f"{event}.wav")
    (args.out / "index.theme").write_text(INDEX, encoding="utf-8")
    print(f"{len(EVENTS)} events -> {args.out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
