#!/usr/bin/env python3
"""Write the snap hint (KWin's outline) of each Plasma theme: T57.

KWin draws the "this window will go here" hint of quick tiling with its own
outline window, whose content is the Plasma theme's
`widgets/translucentbackground` (KWin's src/qml/outline/plasma/outline.qml).
Breeze's is a drop shadow, so under our styles the hint was a soft glow that
Windows does not show. Windows fills the half with a light translucent veil and
a thin white line; 11 rounds its corners. This script writes that asset for
our themes as a nine-slice frame: M px corners, a 1 px line, the veil over the
whole region.

    tools/decorations/build_snap_hint.py [--check]

The files are committed; --check reports a theme whose asset is out of date.
"""
import argparse
import os
import sys

HERE = os.path.dirname(os.path.realpath(__file__))
REPO = os.path.realpath(os.path.join(HERE, "..", ".."))
THEMES = os.path.join(REPO, "plasma", "desktoptheme")

# theme -> (corner margin, veil rgba, line rgba)
STYLES = {
    # Windows 10: a square veil; the line is a hair lighter than the veil.
    "Win10": (2, (255, 255, 255, 0.45), (255, 255, 255, 0.85)),
    "Win10Dark": (2, (24, 24, 24, 0.45), (255, 255, 255, 0.22)),
    # Windows 11: the rounded corners of its overlays.
    "Win11": (10, (255, 255, 255, 0.55), (255, 255, 255, 0.88)),
    "Win11Dark": (10, (28, 28, 28, 0.55), (255, 255, 255, 0.20)),
}

SVG = """<?xml version="1.0" encoding="UTF-8" standalone="no"?>
<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">
  <defs>
    <style type="text/css" id="current-color-scheme">
      .ColorScheme-Text {{ color:#31363b; }}
    </style>
  </defs>
{items}
</svg>
"""


def rgba(colour):
    r, g, b, a = colour
    if a >= 1:
        return 'fill="#%02x%02x%02x"' % (r, g, b)
    return 'fill="#%02x%02x%02x" fill-opacity="%.2f"' % (r, g, b, a)


def rect(x, y, w, h, colour):
    return '    <rect x="{}" y="{}" width="{}" height="{}" {} stroke="none"/>'.format(
        x, y, w, h, rgba(colour))


def path(d, colour):
    return '    <path d="{}" {} stroke="none"/>'.format(d, rgba(colour))


def rounded_corner(name, m, line, veil):
    """One corner element, drawn inside its own m x m tile.

    The outer path is the quarter of the line's rounded corner, the inner one
    the same shape a pixel in, filled with the veil: the difference is the
    line, which goes on along the two edges as the neighbouring elements'
    line pixels.
    """
    r = m - 1                    # radius of the line's outer edge
    ri = max(1, r - 1)           # and of the veil inside it
    if name == "topleft":
        outer = f"M0,{m} L0,{r} A{r},{r} 0 0 1 {r},0 L{m},0 L{m},{m} Z"
        inner = f"M1,{m} L1,{ri} A{ri},{ri} 0 0 1 {ri},1 L{m},1 L{m},{m} Z"
    elif name == "topright":
        outer = f"M0,0 L{m-r},0 A{r},{r} 0 0 1 {m},{r} L{m},{m} L0,{m} Z"
        inner = f"M0,1 L{m-ri},1 A{ri},{ri} 0 0 1 {m-1},{ri} L{m-1},{m} L0,{m} Z"
    elif name == "bottomright":
        outer = f"M0,0 L{m},0 L{m},{m-r} A{r},{r} 0 0 1 {m-r},{m} L0,{m} Z"
        inner = f"M0,1 L{m-1},1 L{m-1},{m-ri} A{ri},{ri} 0 0 1 {m-ri},{m-1} L0,{m-1} Z"
    else:  # bottomleft
        outer = f"M0,0 L0,{m-r} A{r},{r} 0 0 1 {r},{m} L{m},{m} L{m},0 Z"
        inner = f"M1,1 L1,{m-ri} A{ri},{ri} 0 0 1 {ri},{m-1} L{m},{m-1} L{m},1 Z"
    return [path(outer, line), path(inner, veil)]


def build(theme):
    m, veil, line = STYLES[theme]
    radius = m > 2
    w = h = 2 * m + 2
    items = []

    if radius:
        corners = {"topleft": (0, 0), "topright": (m + 1, 0),
                   "bottomleft": (0, m + 1), "bottomright": (m + 1, m + 1)}
        for name, (x, y) in corners.items():
            items.append('  <g id="{}" transform="translate({},{})">'.format(name, x, y))
            items.extend(rounded_corner(name, m, line, veil))
            items.append('  </g>')
        # Edges: the line on the outer side, the veil within; the element is
        # 1 px on its short side and stretches along the edge.
        for name, x, y, cw, ch in (("top", m, 0, 1, m), ("bottom", m, m + 1, 1, m),
                                   ("left", 0, m, m, 1), ("right", m + 1, m, m, 1)):
            items.append('  <g id="{}">'.format(name))
            if name == "top":
                items.append(rect(x, y, cw, 1, line))
                items.append(rect(x, y + 1, cw, ch - 1, veil))
            elif name == "bottom":
                items.append(rect(x, y, cw, ch - 1, veil))
                items.append(rect(x, y + ch - 1, cw, 1, line))
            elif name == "left":
                items.append(rect(x, y, 1, ch, line))
                items.append(rect(x + 1, y, cw - 1, ch, veil))
            else:
                items.append(rect(x, y, cw - 1, ch, veil))
                items.append(rect(x + cw - 1, y, 1, ch, line))
            items.append('  </g>')
    else:
        # Square corners: every element is the veil, with the line on its
        # outer edges.
        elements = {
            "topleft": (0, 0, m, m), "top": (m, 0, 1, m), "topright": (m + 1, 0, m, m),
            "left": (0, m, m, 1), "center": (m, m, 1, 1), "right": (m + 1, m, m, 1),
            "bottomleft": (0, m + 1, m, m), "bottom": (m, m + 1, 1, m),
            "bottomright": (m + 1, m + 1, m, m),
        }
        for name, (x, y, cw, ch) in elements.items():
            items.append('  <g id="{}">'.format(name))
            items.append(rect(x, y, cw, ch, veil))
            if "top" in name:
                items.append(rect(x, y, cw, 1, line))
            if "bottom" in name:
                items.append(rect(x, y + ch - 1, cw, 1, line))
            if "left" in name:
                items.append(rect(x, y, 1, ch, line))
            if "right" in name:
                items.append(rect(x + cw - 1, y, 1, ch, line))
            items.append('  </g>')

    items.append('  <g id="center">')
    items.append(rect(m, m, 1, 1, veil))
    items.append('  </g>')

    return SVG.format(w=w, h=h, items="\n".join(items))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--check", action="store_true", help="only report an out-of-date asset")
    a = ap.parse_args()

    stale = []
    for theme in STYLES:
        path = os.path.join(THEMES, theme, "widgets", "translucentbackground.svg")
        wanted = build(theme)
        current = None
        if os.path.exists(path):
            with open(path) as f:
                current = f.read()
        if a.check:
            if current != wanted:
                stale.append(path)
            continue
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as f:
            f.write(wanted)
        print("wrote", os.path.relpath(path, REPO))

    if stale:
        print("out of date:\n  " + "\n  ".join(os.path.relpath(p, REPO) for p in stale), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
