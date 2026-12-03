#!/usr/bin/env python3
"""Write the XPLuna Aurorae window decoration from the Luna Blue bitmaps.

The frame is Windows XP's own art, cut into the pieces Aurorae (KWin's SVG
decoration engine) stretches: the `Window::*` images of `luna.msstyles`,
extracted into `research/xp/luna-blue/images` (research/ is not published;
the cut pieces land in the theme as embedded PNGs, as the XP Start button's
`start-*.png` do). Metrics are the theme's own (`properties.json`):

  caption 29 px (WP_CAPTION, two states: active, inactive), round top corners
  5 px; frame 5 px left, right and bottom (WP_FRAMELEFT/RIGHT/BOTTOM);
  21x21 caption buttons 5 px from the top, close 5 px from the right edge
  and the window icon 6 px from the left one (Aurorae's TitleEdgeLeft/Right
  count from the window's outer edge, not from the border),
  3 px between buttons (OFFSET -25/-49/-73, 5); eight button states
  (normal, hot, pressed, disabled; the same inactive); 13x13 glyphs;
  title Trebuchet MS 10 bold, white with a 1 px #0a1883 shadow
  (inactive #d8e4f8).

The dark theme is the same art recoloured into the Aeroshell XP Blue Dark
palette (slate blue frame, the glyphs stay white).

Usage:
    tools/decorations/build_decoration.py --out plasma/aurorae
    tools/decorations/build_decoration.py --out plasma/aurorae --luna research/xp/luna-blue/images
"""

from __future__ import annotations

import argparse
import base64
import colorsys
import io
from pathlib import Path

from PIL import Image

REPO = Path(__file__).resolve().parents[2]
LUNA = REPO / "research" / "xp" / "luna-blue" / "images"

CAPTION = 29          # WP_CAPTION image height per state
BORDER = 5            # WP_FRAMELEFT/RIGHT width, WP_FRAMEBOTTOM height
CORNER = 5            # rounded caption corner, inside the 5 px border
BUTTON = 21           # caption button
GLYPH = 13            # caption button glyph (96 DPI)
BUTTON_TOP = 5        # OFFSET y of every caption button
BUTTON_RIGHT = 5      # close button to the window's outer right edge (as far as from the top)
ICON_LEFT = 6         # window icon to the window's outer left edge
BUTTON_SPACING = 3    # -25, -49, -73: 24 px apart
CAPTION_STRETCH = 30  # a column of the caption's stretched middle (SIZINGMARGINS 28 | 35)

# Aurorae button state -> row of the 8-state Luna strip
BUTTON_ROWS = {
    "active": 0, "hover": 1, "pressed": 2, "deactivated": 3,
    "inactive": 4, "hover-inactive": 5, "pressed-inactive": 6, "deactivated-inactive": 7,
}
# The glyph strips: white on an active window (and under the cursor or a
# press on an inactive one), faded on an inactive window, grey when disabled.
GLYPH_ROWS = {
    "active": 0, "hover": 1, "pressed": 1, "deactivated": 3,
    "inactive": 2, "hover-inactive": 5, "pressed-inactive": 5, "deactivated-inactive": 7,
}
BUTTONS = {
    # aurorae name -> (button strip, glyph strip)
    "close": ("CLOSEBUTTON", "CLOSEGLYPH"),
    "maximize": ("CAPTIONBUTTON", "MAXIMIZEGLYPH"),
    "minimize": ("CAPTIONBUTTON", "MINIMIZEGLYPH"),
    "restore": ("CAPTIONBUTTON", "RESTOREGLYPH"),
}


def load(luna: Path, name: str) -> Image.Image:
    return Image.open(luna / f"BLUE_{name}_BMP.png").convert("RGBA")


def state(img: Image.Image, count: int, index: int) -> Image.Image:
    h = img.height // count
    return img.crop((0, index * h, img.width, (index + 1) * h))


def darken(img: Image.Image, glyph: bool = False) -> Image.Image:
    """Luna's blues and reds into the dark XP palette: much darker and
    greyer, hue kept. Glyphs keep their white, only a little dimmed."""
    out = img.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if glyph:
                v *= 0.94
            else:
                s *= 0.55
                v = 0.10 + v * 0.42
            r2, g2, b2 = colorsys.hsv_to_rgb(h, s, v)
            px[x, y] = (round(r2 * 255), round(g2 * 255), round(b2 * 255), a)
    return out


def png(img: Image.Image) -> str:
    buf = io.BytesIO()
    img.save(buf, format="PNG", optimize=True)
    return base64.b64encode(buf.getvalue()).decode("ascii")


def image(eid: str, img: Image.Image, x: int, y: int) -> str:
    return (f'<image id="{eid}" x="{x}" y="{y}" width="{img.width}" height="{img.height}" '
            f'preserveAspectRatio="none" xlink:href="data:image/png;base64,{png(img)}"/>')


def nine(prefix: str, pieces: dict[str, Image.Image], x0: int, y0: int) -> tuple[list[str], int]:
    """Lay the nine pieces out side by side (Aurorae finds them by id, their
    place in the file does not matter as long as they do not overlap)."""
    out, x = [], x0
    for part in ("topleft", "top", "topright", "left", "center", "right",
                 "bottomleft", "bottom", "bottomright"):
        img = pieces[part]
        out.append(image(f"{prefix}-{part}", img, x, y0))
        x += img.width + 2
    return out, x


def frame_pieces(caption: Image.Image, left: Image.Image, right: Image.Image,
                 bottom: Image.Image) -> dict[str, Image.Image]:
    w = caption.width
    mid_l = left.height // 2
    side = left.crop((0, mid_l - 4, BORDER, mid_l + 4))
    side_r = right.crop((0, mid_l - 4, BORDER, mid_l + 4))
    return {
        "topleft": caption.crop((0, 0, CORNER, CAPTION)),
        "top": caption.crop((CAPTION_STRETCH, 0, CAPTION_STRETCH + 2, CAPTION)),
        "topright": caption.crop((w - CORNER, 0, w, CAPTION)),
        "left": side,
        "center": Image.new("RGBA", (8, 8), (0, 0, 0, 0)),
        "right": side_r,
        "bottomleft": bottom.crop((0, 0, BORDER, BORDER)),
        "bottom": bottom.crop((bottom.width // 2, 0, bottom.width // 2 + 2, BORDER)),
        "bottomright": bottom.crop((bottom.width - BORDER, 0, bottom.width, BORDER)),
    }


SVG_HEAD = ('<?xml version="1.0" encoding="UTF-8" standalone="no"?>\n'
            '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
            'width="{w}" height="{h}" viewBox="0 0 {w} {h}">\n')


def decoration_svg(luna: Path, dark: bool) -> str:
    parts: list[str] = []
    width = 0
    for row, prefix in ((0, "decoration"), (1, "decoration-inactive")):
        imgs = [state(load(luna, "FRAMECAPTION"), 2, row), state(load(luna, "FRAMELEFT"), 2, row),
                state(load(luna, "FRAMERIGHT"), 2, row), state(load(luna, "FRAMEBOTTOM"), 2, row)]
        if dark:
            imgs = [darken(i) for i in imgs]
        pieces, x = nine(prefix, frame_pieces(*imgs), 0, row * (CAPTION + 4))
        parts += pieces
        width = max(width, x)
    height = 2 * (CAPTION + 4)
    hints = []
    for p in ("", "decoration-", "decoration-inactive-"):
        hints += [
            f'<rect id="{p}hint-top-margin" x="0" y="0" width="1" height="{CAPTION}" fill="none"/>',
            f'<rect id="{p}hint-left-margin" x="0" y="0" width="{BORDER}" height="1" fill="none"/>',
            f'<rect id="{p}hint-right-margin" x="0" y="0" width="{BORDER}" height="1" fill="none"/>',
            f'<rect id="{p}hint-bottom-margin" x="0" y="0" width="1" height="{BORDER}" fill="none"/>',
        ]
    hints.append(f'<rect id="hint-stretch-borders" x="0" y="0" width="{BORDER}" height="{BORDER}" fill="none"/>')
    return SVG_HEAD.format(w=width, h=height) + "  " + "\n  ".join(parts + hints) + "\n</svg>\n"


def button_svg(luna: Path, name: str, dark: bool) -> str:
    strip_name, glyph_name = BUTTONS[name]
    strip, glyphs = load(luna, strip_name), load(luna, glyph_name)
    parts, x = [], 0
    for aurorae_state, row in BUTTON_ROWS.items():
        face = state(strip, 8, row)
        glyph = state(glyphs, 8, GLYPH_ROWS[aurorae_state])
        if dark:
            face, glyph = darken(face), darken(glyph, glyph=True)
        off = (BUTTON - GLYPH) // 2
        face.alpha_composite(glyph, (off, off))
        # Nine pieces with 3 px corners: the button keeps its rounded white
        # rim at any size Aurorae asks for (it asks for exactly 21x21).
        c = 3
        pieces = {
            "topleft": face.crop((0, 0, c, c)), "top": face.crop((c, 0, BUTTON - c, c)),
            "topright": face.crop((BUTTON - c, 0, BUTTON, c)),
            "left": face.crop((0, c, c, BUTTON - c)), "center": face.crop((c, c, BUTTON - c, BUTTON - c)),
            "right": face.crop((BUTTON - c, c, BUTTON, BUTTON - c)),
            "bottomleft": face.crop((0, BUTTON - c, c, BUTTON)), "bottom": face.crop((c, BUTTON - c, BUTTON - c, BUTTON)),
            "bottomright": face.crop((BUTTON - c, BUTTON - c, BUTTON, BUTTON)),
        }
        p, x = nine(aurorae_state, pieces, x, 0)
        parts += p
    parts.append('<rect id="hint-stretch-borders" x="0" y="0" width="3" height="3" fill="none"/>')
    return SVG_HEAD.format(w=x, h=BUTTON) + "  " + "\n  ".join(parts) + "\n</svg>\n"


def rc(dark: bool) -> str:
    inactive = "200,206,222,255" if dark else "216,228,248,255"
    return f"""[General]
TitleAlignment=Left
TitleVerticalAlignment=CenterCenter
ActiveTextColor=255,255,255,255
InactiveTextColor={inactive}
UseTextShadow=true
ActiveTextShadowColor={"0,0,0,255" if dark else "10,24,131,255"}
InactiveTextShadowColor={"20,24,36,255" if dark else "60,80,140,255"}
TextShadowOffsetX=1
TextShadowOffsetY=1
LeftButtons=M
RightButtons=IAX
Animation=0
Shadow=false

[Layout]
BorderLeft={BORDER}
BorderRight={BORDER}
BorderBottom={BORDER}
TitleEdgeTop={BUTTON_TOP}
TitleEdgeBottom={CAPTION - BUTTON_TOP - BUTTON}
TitleEdgeLeft={ICON_LEFT}
TitleEdgeRight={BUTTON_RIGHT}
TitleHeight={BUTTON}
TitleBorderLeft=4
TitleBorderRight=4
ButtonWidth={BUTTON}
ButtonHeight={BUTTON}
ButtonMarginTop=0
ButtonSpacing={BUTTON_SPACING}
ButtonWidthMenu=16
ExplicitButtonSpacer=0
"""


def metadata(name: str) -> str:
    return f"""[Desktop Entry]
Name={name}
Comment=Windows XP Luna window frame
X-KDE-PluginInfo-Name={name}
X-KDE-PluginInfo-Author=eliotbyte
X-KDE-PluginInfo-Email=eliotbyte@proton.me
X-KDE-PluginInfo-Version=0.2
X-KDE-PluginInfo-License=AGPLv3
X-KDE-PluginInfo-Website=https://gitgud.io/wackyideas/aerothemeplasma
"""


def write_theme(out: Path, luna: Path, name: str, dark: bool) -> None:
    out.mkdir(parents=True, exist_ok=True)
    (out / "decoration.svg").write_text(decoration_svg(luna, dark), encoding="utf-8")
    for button in BUTTONS:
        (out / f"{button}.svg").write_text(button_svg(luna, button, dark), encoding="utf-8")
    (out / f"{name}rc").write_text(rc(dark), encoding="utf-8")
    (out / "metadata.desktop").write_text(metadata(name), encoding="utf-8")


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--out", type=Path, required=True, help="folder to put XPLuna and XPLuna-Dark in")
    p.add_argument("--luna", type=Path, default=LUNA, help="the extracted luna.msstyles Luna Blue images")
    args = p.parse_args()

    for name, dark in (("XPLuna", False), ("XPLuna-Dark", True)):
        write_theme(args.out / name, args.luna, name, dark)
        print(f"wrote {args.out / name}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
