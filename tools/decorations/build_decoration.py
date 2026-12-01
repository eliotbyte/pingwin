#!/usr/bin/env python3
"""Write the XPLuna Aurorae window decoration from measured Luna values.

Every number and colour here comes from the Luna Blue bitmaps of Windows XP
(`Window::*` frames of `luna.msstyles`, measured in `research/xp/luna-blue`):

  caption 29 px, 21x21 buttons placed 5 px from the top and 4 px from the right
  edge, a 3 px gap between them, frame border 5 px; caption gradient
  #0058eb -> #3f97ff -> #0050e2 -> #026afe -> #0043cf, border #0019cf ->
  #166aee with an inner #0855dd line, inactive caption #688de0 -> #7993de ->
  #82a9e9; title text white with a 1 px #0a1883 shadow, inactive #d8e4f8.

Usage:
    tools/decorations/build_decoration.py --out plasma/aurorae/XPLuna

Aurorae (KWin's SVG decoration engine) is used instead of SMOD because XP's
frame is a flat bitmap that maps straight onto a 9-piece SVG, and because it
needs nothing beyond KWin itself.
"""

from __future__ import annotations

import argparse
from pathlib import Path

CAPTION = 29          # title bar height, measured
BORDER = 5            # frame width, measured
BUTTON = 21           # caption button size, measured
BUTTON_SPACING = 3    # gap between buttons, measured
BUTTON_TOP = 4        # from the top of the caption to the top of a button

ACTIVE = {
    "caption": ["#0058eb", "#3f97ff", "#278dff", "#0073fd", "#005ae7",
                "#0050e2", "#0050e2", "#026afe", "#0046e0", "#0043cf"],
    "border": ["#0019cf", "#0731d8", "#1255e7", "#166aee", "#0855dd"],
    "bottom": ["#0048f1", "#003dd2", "#002ebf", "#001ea0", "#00138c"],
}
INACTIVE = {
    "caption": ["#688de0", "#9bb7ea", "#95aee7", "#87a0e2", "#7d97df",
                "#7993de", "#7993de", "#82a9e9", "#7c96e1", "#7a93df"],
    "border": ["#5b68cd", "#7480dc", "#7589de", "#758cde", "#758cde"],
    "bottom": ["#7586dc", "#737ad2", "#6f74c9", "#6a6fbf", "#6569b6"],
}

# Dark XP: the same frame, with the colours of Aeroshell XP Blue Dark
# (window #2b2b30, buttons #3a3d45, text #f0efe8).
DARK_ACTIVE = {
    "caption": ["#3f5f96", "#6d92c8", "#5b80b8", "#4a6ea8", "#3a5a8e",
                "#2f4a78", "#2c456f", "#35507f", "#22304a", "#1b2740"],
    "border": ["#0e1420", "#16233a", "#1d2c46", "#243654", "#2a3a55"],
    "bottom": ["#1a2740", "#16223a", "#121d33", "#0e172a", "#0a1120"],
}
DARK_INACTIVE = {
    "caption": ["#2a3550", "#3d4a68", "#394663", "#354160", "#313d5c",
                "#2e3a58", "#2e3a58", "#33405f", "#2b3550", "#283249"],
    "border": ["#1a2131", "#222b3d", "#253046", "#283349", "#283349"],
    "bottom": ["#1e2740", "#1b2338", "#181f30", "#151b29", "#121722"],
}

BUTTON_COLORS = {
    # name: (normal, hover, pressed, disabled) backgrounds, top -> bottom
    "close": ("#e45f3e", "#ff6f5f", "#752511", "#7578bd"),
    "minimize": ("#3b77f5", "#4a95ff", "#0050b5", "#4f5aa0"),
    "maximize": ("#3b77f5", "#4a95ff", "#0050b5", "#4f5aa0"),
    "restore": ("#3b77f5", "#4a95ff", "#0050b5", "#4f5aa0"),
}

GLYPHS = {
    # x, y, w, h, fill : white glyph shapes inside the 21x21 button
    "close": [
        ("polygon", "6,6 8,6 15,13 13,15"),      # leg 1 (drawn as two bars below)
    ],
}


def stops(values: list[str], length: float) -> str:
    """Evenly place a colour list over a gradient of `length`."""
    step = 100 / (len(values) - 1)
    return "".join(
        f'<stop offset="{i * step:.1f}%" stop-color="{c}"/>' for i, c in enumerate(values)
    )


def caption_gradient(gid: str, values: list[str]) -> str:
    return (
        f'<linearGradient id="{gid}" gradientUnits="userSpaceOnUse" '
        f'x1="0" y1="0" x2="0" y2="{CAPTION}">{stops(values, CAPTION)}</linearGradient>'
    )


def border_gradient(gid: str, values: list[str], horizontal: bool) -> str:
    x2, y2 = (BORDER, 0) if horizontal else (0, BORDER)
    return (
        f'<linearGradient id="{gid}" gradientUnits="userSpaceOnUse" '
        f'x1="0" y1="0" x2="{x2}" y2="{y2}">{stops(values, BORDER)}</linearGradient>'
    )


def frame_block(x: float, y: float, palette: dict, tag: str, grad: str) -> str:
    """One 9-piece frame at (x, y) in the SVG, 100 + 2*BORDER wide.

    The margins are declared twice, as `hint-top-margin` and as
    `<tag>-hint-top-margin`; Plasma reads whichever name it looks for and both
    say the same (caption above, frame below and at the sides).
    """
    w = 100 + 2 * BORDER
    h = CAPTION + 60 + BORDER  # any height; the middle stretches
    cx0, cx1 = x + BORDER, x + BORDER + 100
    cy0, cy1 = y + CAPTION, y + h - BORDER
    r = 5  # corner radius, measured (~6 at the outer edge, 5 keeps it in the slice)
    cap = f"url(#{grad}-caption)"
    bd = f"url(#{grad}-border)"
    bt = f"url(#{grad}-bottom)"
    edge = palette["border"][0]
    return f"""  <g id="{tag}-topleft">
    <path d="M{x},{y + CAPTION} L{x},{y + r} Q{x},{y} {x + r},{y} L{x + BORDER},{y} L{x + BORDER},{y + CAPTION} Z" fill="{cap}"/>
    <path d="M{x},{y + CAPTION} L{x},{y + r} Q{x},{y} {x + r},{y} L{x + BORDER},{y}" fill="none" stroke="{edge}" stroke-width="1"/>
  </g>
  <g id="{tag}-top"><rect x="{cx0}" y="{y}" width="100" height="{CAPTION}" fill="{cap}"/></g>
  <g id="{tag}-topright">
    <path d="M{cx1},{y} L{x + w - r},{y} Q{x + w},{y} {x + w},{y + r} L{x + w},{y + CAPTION} L{cx1},{y + CAPTION} Z" fill="{cap}"/>
    <path d="M{cx1},{y} L{x + w - r},{y} Q{x + w},{y} {x + w},{y + r} L{x + w},{y + CAPTION}" fill="none" stroke="{edge}" stroke-width="1"/>
  </g>
  <g id="{tag}-left"><rect x="{x}" y="{cy0}" width="{BORDER}" height="{cy1 - cy0}" fill="{bd}"/></g>
  <g id="{tag}-center"><rect x="{cx0}" y="{cy0}" width="100" height="{cy1 - cy0}" fill="none"/></g>
  <g id="{tag}-right"><rect x="{cx1}" y="{cy0}" width="{BORDER}" height="{cy1 - cy0}" fill="{bd}"/></g>
  <g id="{tag}-bottomleft"><rect x="{x}" y="{cy1}" width="{BORDER}" height="{BORDER}" fill="{bt}"/></g>
  <g id="{tag}-bottom"><rect x="{cx0}" y="{cy1}" width="100" height="{BORDER}" fill="{bt}"/></g>
  <g id="{tag}-bottomright"><rect x="{cx1}" y="{cy1}" width="{BORDER}" height="{BORDER}" fill="{bt}"/></g>
"""


def decoration_svg(active: dict, inactive: dict) -> str:
    w = 100 + 2 * BORDER
    h = CAPTION + 60 + BORDER
    total_w = 4 * w + 30
    defs = [
        caption_gradient("act-caption", active["caption"]),
        border_gradient("act-border", active["border"], True),
        border_gradient("act-bottom", active["bottom"], False),
        caption_gradient("ina-caption", inactive["caption"]),
        border_gradient("ina-border", inactive["border"], True),
        border_gradient("ina-bottom", inactive["bottom"], False),
    ]
    body = [
        frame_block(0, 0, active, "decoration", "act"),
        frame_block(w + 10, 0, inactive, "decoration-inactive", "ina"),
    ]
    return (
        f'<?xml version="1.0" encoding="UTF-8" standalone="no"?>\n'
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{total_w}" height="{h}" '
        f'viewBox="0 0 {total_w} {h}">\n'
        f'  <defs>\n    ' + "\n    ".join(defs) + "\n  </defs>\n"
        f'  <rect id="hint-stretch-borders" x="0" y="0" width="{BORDER}" height="{BORDER}" fill="none"/>\n'
        f'  <rect id="hint-top-margin" x="0" y="0" width="1" height="{CAPTION}" fill="none"/>\n'
        f'  <rect id="hint-left-margin" x="0" y="0" width="{BORDER}" height="1" fill="none"/>\n'
        f'  <rect id="hint-right-margin" x="0" y="0" width="{BORDER}" height="1" fill="none"/>\n'
        f'  <rect id="hint-bottom-margin" x="0" y="0" width="1" height="{BORDER}" fill="none"/>\n'
        f'  <rect id="decoration-hint-top-margin" x="0" y="0" width="1" height="{CAPTION}" fill="none"/>\n'
        f'  <rect id="decoration-hint-left-margin" x="0" y="0" width="{BORDER}" height="1" fill="none"/>\n'
        f'  <rect id="decoration-hint-right-margin" x="0" y="0" width="{BORDER}" height="1" fill="none"/>\n'
        f'  <rect id="decoration-hint-bottom-margin" x="0" y="0" width="1" height="{BORDER}" fill="none"/>\n'
        f'  <rect id="decoration-inactive-hint-top-margin" x="0" y="0" width="1" height="{CAPTION}" fill="none"/>\n'
        f'  <rect id="decoration-inactive-hint-left-margin" x="0" y="0" width="{BORDER}" height="1" fill="none"/>\n'
        f'  <rect id="decoration-inactive-hint-right-margin" x="0" y="0" width="{BORDER}" height="1" fill="none"/>\n'
        f'  <rect id="decoration-inactive-hint-bottom-margin" x="0" y="0" width="1" height="{BORDER}" fill="none"/>\n'
        + "\n".join(body)
        + "</svg>\n"
    )


def glyph(name: str, colour: str) -> str:
    """White XP caption glyphs, measured on the 19x19 glyph bitmaps."""
    if name == "close":
        # two 3 px bars crossed, 13 px long, centred in the 21 px button
        return (
            f'<g fill="{colour}">'
            '<g transform="translate(10.5,10.5)">'
            '<rect x="-1.5" y="-6.5" width="3" height="13" transform="rotate(45)"/>'
            '<rect x="-1.5" y="-6.5" width="3" height="13" transform="rotate(-45)"/>'
            "</g></g>"
        )
    if name == "maximize":
        # 13x13 square with a 3 px border
        return (
            f'<g fill="{colour}" fill-rule="evenodd">'
            '<path d="M4.5,4.5 L16.5,4.5 L16.5,16.5 L4.5,16.5 Z '
            'M7.5,7.5 L13.5,7.5 L13.5,13.5 L7.5,13.5 Z"/></g>'
        )
    if name == "restore":
        return (
            f'<g fill="{colour}" fill-rule="evenodd">'
            '<path d="M8.5,4.5 L16.5,4.5 L16.5,12.5 L14.5,12.5 L14.5,6.5 L8.5,6.5 Z"/>'
            '<path d="M4.5,8.5 L12.5,8.5 L12.5,16.5 L4.5,16.5 Z '
            'M7.5,11.5 L9.5,11.5 L9.5,13.5 L7.5,13.5 Z"/></g>'
        )
    # minimize: a 10x3 bar low in the button
    return f'<g fill="{colour}"><rect x="5.5" y="13" width="10" height="3"/></g>'


def blend(a: str, b: str, part: float = 0.55) -> str:
    """Mix two colours, `part` of the way from a to b."""
    def rgb(h: str) -> tuple[int, int, int]:
        h = h.lstrip("#")
        return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)

    ca, cb = rgb(a), rgb(b)
    return "#%02x%02x%02x" % tuple(round(x * (1 - part) + y * part) for x, y in zip(ca, cb))


def button_svg(name: str) -> str:
    normal, hover, pressed, disabled = BUTTON_COLORS[name]
    b = BUTTON
    step = b + 6  # gap between state blocks so they do not overlap

    def block(x: int, state: str, top: str, bottom: str, glyph_colour: str) -> str:
        gid = f"{state}-g"
        return (
            f'<linearGradient id="{gid}" gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="0" y2="{b}">'
            f'<stop offset="0" stop-color="{top}"/><stop offset="55%" stop-color="{top}"/>'
            f'<stop offset="100%" stop-color="{bottom}"/></linearGradient>'
            f'<g id="{state}-topleft"><path d="M{x},3 Q{x},0 {x + 3},0 L{x + 3},3 Z" fill="{top}"/></g>'
            f'<g id="{state}-top"><rect x="{x + 3}" y="0" width="{b - 6}" height="3" fill="url(#{gid})"/></g>'
            f'<g id="{state}-topright"><path d="M{x + b - 3},0 Q{x + b},0 {x + b},3 L{x + b - 3},3 Z" fill="{top}"/></g>'
            f'<g id="{state}-left"><rect x="{x}" y="3" width="3" height="{b - 6}" fill="url(#{gid})"/></g>'
            f'<g id="{state}-center"><rect x="{x + 3}" y="3" width="{b - 6}" height="{b - 6}" fill="url(#{gid})"/>'
            f'<g transform="translate({x},0)">{glyph(name, glyph_colour)}</g></g>'
            f'<g id="{state}-right"><rect x="{x + b - 3}" y="3" width="3" height="{b - 6}" fill="url(#{gid})"/></g>'
            f'<g id="{state}-bottomleft"><path d="M{x},{b - 3} L{x + 3},{b - 3} L{x + 3},{b} Q{x},{b} {x},{b - 3} Z" fill="{bottom}"/></g>'
            f'<g id="{state}-bottom"><rect x="{x + 3}" y="{b - 3}" width="{b - 6}" height="3" fill="url(#{gid})"/></g>'
            f'<g id="{state}-bottomright"><path d="M{x + b - 3},{b - 3} L{x + b},{b - 3} Q{x + b},{b} {x + b - 3},{b} Z" fill="{bottom}"/></g>'
        )

    inactive_top = blend(normal, "#b8bfdc", 0.55)
    parts = [
        block(0, "active", normal, pressed, "#ffffff"),
        block(step, "inactive", inactive_top, "#dfe4f2", "#e8ecf7"),
        block(2 * step, "hover", hover, normal, "#ffffff"),
        block(3 * step, "pressed", pressed, pressed, "#ffffff"),
        block(4 * step, "deactivated", disabled, disabled, "#d8dbe8"),
    ]
    width = 4 * step + b
    return (
        '<?xml version="1.0" encoding="UTF-8" standalone="no"?>\n'
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{b}" viewBox="0 0 {width} {b}">\n'
        f'  <rect id="hint-stretch-borders" x="0" y="0" width="3" height="3" fill="none"/>\n'
        '  ' + "\n  ".join(parts) + "\n</svg>\n"
    )


def rc(name: str) -> str:
    return f"""[General]
TitleAlignment=Left
TitleVerticalAlignment=CenterCenter
ActiveTextColor=255,255,255,255
InactiveTextColor=216,228,248,255
UseTextShadow=true
ActiveTextShadowColor=10,24,131,255
InactiveTextShadowColor=60,80,140,255
TextShadowOffsetX=1
TextShadowOffsetY=1
LeftButtons=
RightButtons=IAX
Animation=0
Shadow=false

[Layout]
BorderLeft={BORDER}
BorderRight={BORDER}
BorderBottom={BORDER}
TitleEdgeTop=4
TitleEdgeBottom=4
TitleEdgeLeft=8
TitleEdgeRight=8
TitleHeight=21
ButtonWidth={BUTTON}
ButtonHeight={BUTTON}
ButtonMarginTop={BUTTON_TOP}
ButtonSpacing={BUTTON_SPACING}
"""


def metadata(name: str) -> str:
    return f"""[Desktop Entry]
Name={name}
Comment=Windows XP Luna window frame
X-KDE-PluginInfo-Name={name}
X-KDE-PluginInfo-Author=eliotbyte
X-KDE-PluginInfo-Email=eliotbyte@proton.me
X-KDE-PluginInfo-Version=0.1
X-KDE-PluginInfo-License=AGPLv3
X-KDE-PluginInfo-Website=https://gitgud.io/wackyideas/aerothemeplasma
"""


# name -> (active palette, inactive palette)
THEMES = {
    "XPLuna": (ACTIVE, INACTIVE),
    "XPLuna-Dark": (DARK_ACTIVE, DARK_INACTIVE),
}


def write_theme(out: Path, name: str, active: dict, inactive: dict) -> None:
    out.mkdir(parents=True, exist_ok=True)
    (out / "decoration.svg").write_text(decoration_svg(active, inactive), encoding="utf-8")
    for button in ("close", "minimize", "maximize", "restore"):
        (out / f"{button}.svg").write_text(button_svg(button), encoding="utf-8")
    (out / f"{name}rc").write_text(rc(name), encoding="utf-8")
    (out / "metadata.desktop").write_text(metadata(name), encoding="utf-8")


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--out", type=Path, required=True, help="folder to put XPLuna and XPLuna-Dark in")
    args = p.parse_args()

    for name, (active, inactive) in THEMES.items():
        write_theme(args.out / name, name, active, inactive)
        print(f"wrote {args.out / name}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
