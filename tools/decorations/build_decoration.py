#!/usr/bin/env python3
"""Write the Aurorae window decorations of the styles from their measurements.

Four themes, one generator, the numbers of each in THEMES below:

  XPLuna, XPLuna-Dark   Windows XP's own Luna Blue art, cut out of the bitmaps
                        of `luna.msstyles`, extracted into
                        `research/xp/luna-blue/images` (research/ is not
                        published; the cut pieces land in the theme as embedded
                        PNGs, as the XP Start button's `start-*.png` do).
  Win10, Win11          flat frames drawn here: a white (10) or #f3f3f3 (11)
                        caption, a 1 px border, three 46 px wide buttons with
                        1 px glyphs, the close button reddening under the
                        pointer.

XP's numbers are the theme's own (`properties.json`):

  caption 29 px (WP_CAPTION, two states: active, inactive), round top corners
  5 px; frame 5 px left, right and bottom (WP_FRAMELEFT/RIGHT/BOTTOM);
  21x21 caption buttons 5 px from the top, close 5 px from the right edge
  and the window icon 6 px from the left one (Aurorae's TitleEdgeLeft/Right
  count from the window's outer edge, not from the border),
  3 px between buttons (OFFSET -25/-49/-73, 5); eight button states
  (normal, hot, pressed, disabled; the same inactive); 13x13 glyphs;
  title Trebuchet MS 10 bold, white with a 1 px #0a1883 shadow
  (inactive #d8e4f8).

The dark XP theme is the same art recoloured into the Aeroshell XP Blue Dark
palette (slate blue frame, the glyphs stay white).

10's numbers are measured on the reference Windows 10 (1024x768, Explorer,
Notepad and the Run dialog): a 30 px white caption, 46x30 buttons flush with the
top and the right edge, hover #e5e5e5, pressed #cccccc, close hover #e81123,
pressed #f1707a, 1 px border #c0c0c0, black title (inactive #999999), 10x10 1 px
glyphs whose square starts 10 px below the caption's top edge, the window icon
16 px at the left 8 px in (the menu button Windows opens the window menu from,
`M`), the title 30 px in.
11's numbers are measured on the reference Windows 11: a 32 px #f3f3f3 caption,
46x32 buttons, hover #e7e7e7, pressed #dcdcdc, close hover #c42b1c, 1 px border
#d0d0d0, title #1b1b1b (inactive #6b6b6b), the same 10x10 glyphs with softened
ends.

Aurorae cannot round a window's corners: a transparent corner pixel shows the
window's own background, not the wallpaper (the frame is drawn over the window,
and shaping it would need a mask the engine does not offer). 11 is therefore
drawn with straight corners, as the task allows; the radius is still in THEMES
for the day the engine learns to shape.

Usage:
    tools/decorations/build_decoration.py --out plasma/aurorae
    tools/decorations/build_decoration.py --out plasma/aurorae --theme win10
    tools/decorations/build_decoration.py --out plasma/aurorae --theme xp --luna research/xp/luna-blue/images
"""

from __future__ import annotations

import argparse
import base64
import colorsys
import io
from pathlib import Path

from PIL import Image, ImageColor, ImageDraw, ImageFilter

REPO = Path(__file__).resolve().parents[2]
LUNA = REPO / "research" / "xp" / "luna-blue" / "images"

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
    # aurorae name -> (button strip, glyph strip) for the XP art
    "close": ("CLOSEBUTTON", "CLOSEGLYPH"),
    "maximize": ("CAPTIONBUTTON", "MAXIMIZEGLYPH"),
    "minimize": ("CAPTIONBUTTON", "MINIMIZEGLYPH"),
    "restore": ("CAPTIONBUTTON", "RESTOREGLYPH"),
}

# Every number of every theme. "raster" themes cut the XP bitmaps; the others
# are drawn from these colours.
THEMES = {
    "xp": {
        "name": "XPLuna",
        "comment": "Windows XP Luna window frame",
        "raster": True, "dark": False,
        "caption": 29, "border": 5, "corner": 5, "button": 21, "glyph": 13,
        "button_top": 5, "button_right": 5, "icon_left": 6, "button_spacing": 3,
        "caption_stretch": 30,
        "title_height": 21, "button_height": 21,
        "active_text": "255,255,255,255", "inactive_text": "216,228,248,255",
        "text_shadow": True,
        "active_shadow": "10,24,131,255", "inactive_shadow": "60,80,140,255",
        "left_buttons": "M", "right_buttons": "IAX",
    },
    "xp-dark": {
        "name": "XPLuna-Dark",
        "comment": "Windows XP Luna window frame",
        "raster": True, "dark": True,
        "caption": 29, "border": 5, "corner": 5, "button": 21, "glyph": 13,
        "button_top": 5, "button_right": 5, "icon_left": 6, "button_spacing": 3,
        "caption_stretch": 30,
        "title_height": 21, "button_height": 21,
        "active_text": "255,255,255,255", "inactive_text": "200,206,222,255",
        "text_shadow": True,
        "active_shadow": "0,0,0,255", "inactive_shadow": "20,24,36,255",
        "left_buttons": "M", "right_buttons": "IAX",
    },
    "win10": {
        "name": "Win10",
        "comment": "Windows 10 window frame",
        "raster": False, "dark": False,
        "caption": 30, "border": 1, "corner": 0, "button": 46, "glyph": 10,
        "button_top": 0, "button_right": 0, "icon_left": 8, "button_spacing": 0,
        "title_height": 30, "button_height": 30,
        "active_text": "0,0,0,255", "inactive_text": "153,153,153,255",
        "text_shadow": False,
        "left_buttons": "M", "right_buttons": "IAX",
        "caption_colors": ("#ffffff", "#ffffff"),
        "border_colors": ("#c0c0c0", "#c0c0c0"),
        "glyph_colors": ((0, 0, 0, 255), (160, 160, 160, 255)),
        "face_hover": "#e5e5e5", "face_pressed": "#cccccc",
        "close_hover": "#e81123", "close_pressed": "#f1707a",
        "close_glyph": (255, 255, 255, 255),
        "smooth_glyph": False,
    },
    "win11": {
        "name": "Win11",
        "comment": "Windows 11 window frame",
        "raster": False, "dark": False,
        "caption": 32, "border": 1, "corner": 8, "button": 46, "glyph": 10,
        "button_top": 0, "button_right": 0, "icon_left": 8, "button_spacing": 0,
        "title_height": 32, "button_height": 32,
        "active_text": "27,27,27,255", "inactive_text": "107,107,107,255",
        "text_shadow": False,
        "left_buttons": "M", "right_buttons": "IAX",
        "caption_colors": ("#f3f3f3", "#f3f3f3"),
        "border_colors": ("#d0d0d0", "#d0d0d0"),
        "glyph_colors": ((38, 38, 38, 255), (138, 138, 138, 255)),
        "face_hover": "#e7e7e7", "face_pressed": "#dcdcdc",
        "close_hover": "#c42b1c", "close_pressed": "#b02a1f",
        "close_glyph": (255, 255, 255, 255),
        "smooth_glyph": True,
    },
}


# ---------- the XP art ----------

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
                 bottom: Image.Image, t) -> dict[str, Image.Image]:
    w = caption.width
    border = t["border"]
    mid_l = left.height // 2
    side = left.crop((0, mid_l - 4, border, mid_l + 4))
    side_r = right.crop((0, mid_l - 4, border, mid_l + 4))
    return {
        "topleft": caption.crop((0, 0, t["corner"], t["caption"])),
        "top": caption.crop((t["caption_stretch"], 0, t["caption_stretch"] + 2, t["caption"])),
        "topright": caption.crop((w - t["corner"], 0, w, t["caption"])),
        "left": side,
        "center": Image.new("RGBA", (8, 8), (0, 0, 0, 0)),
        "right": side_r,
        "bottomleft": bottom.crop((0, 0, border, border)),
        "bottom": bottom.crop((bottom.width // 2, 0, bottom.width // 2 + 2, border)),
        "bottomright": bottom.crop((bottom.width - border, 0, bottom.width, border)),
    }


SVG_HEAD = ('<?xml version="1.0" encoding="UTF-8" standalone="no"?>\n'
            '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
            'width="{w}" height="{h}" viewBox="0 0 {w} {h}">\n')


def maximized_parts(t, luna: Path, y0: int) -> list[str]:
    """The two `decoration-maximized*` pieces of a theme.

    A maximized window keeps its title bar but has no side or bottom frame.
    Aurorae draws that bar from a FrameSvgItem with `enabledBorders = NoBorder`,
    and KSvg paints only the prefix's `center` element then, stretched over the
    whole bar (`FrameSvgPrivate::paintCenter`); the nine-slice's side pieces are
    never asked for. So the art is one column of the caption: the `top`/`left`
    pieces of a maximized frame would be dead weight in the theme.

    XP's bar is a middle column of `FRAMEMAXIMIZED` (Luna's own MaxCaption,
    active and inactive): the bitmap also has a horizontal sheen, which Windows
    keeps at the ends of the bar, but the bar is stretched from the column, so
    the column comes from the flat middle of it - it keeps the vertical gradient
    and the dark line along the bar's bottom edge. 10 and 11 are a flat fill of
    the caption's colour, as their normal frame is.

    The centers carry `hint-tile-center`: KSvg then tiles the strip at its own
    size instead of stretching it. A stretched center came out as a single
    smeared row of the strip (the gradient's top two rows over the whole bar) -
    the texture is drawn with the wrong part of itself - while a tiled one is
    exact vertically (the bar is as tall as the strip) and the strip is uniform
    across, so tiling it sideways looks like a stretch.
    """
    gap = t["caption"] + 4
    # Not at x=0: KSvg's SvgPrivate::makeUniform() hands back the target rect
    # unchanged when the element's own x is 0, and a maximized center element
    # there is then painted from the wrong part of the picture - the bar came
    # out as one smeared row of the strip. Placed away from the left edge (and
    # below the two normal rows) the column is drawn as it is.
    x0 = 70
    if t["raster"]:
        rows = [state(load(luna, "FRAMEMAXIMIZED"), 2, i) for i in (0, 1)]
        if t["dark"]:
            rows = [darken(r) for r in rows]
        imgs = [r.crop((28, 0, 34, r.height)) for r in rows]
    else:
        imgs = [Image.new("RGBA", (2, t["caption"]),
                          tuple(ImageColor.getrgb(t["caption_colors"][i])) + (255,))
                for i in (0, 1)]
    hint = ('<rect id="decoration-maximized{}hint-tile-center" x="0" y="0" width="1" height="1" fill="none"/>')
    return [image("decoration-maximized-center", imgs[0], x0, y0),
            image("decoration-maximized-inactive-center", imgs[1], x0, y0 + gap),
            hint.format("-"), hint.format("-inactive-")]


def xp_decoration_svg(luna: Path, t) -> str:
    parts: list[str] = []
    width = 0
    for row, prefix in ((0, "decoration"), (1, "decoration-inactive")):
        imgs = [state(load(luna, "FRAMECAPTION"), 2, row), state(load(luna, "FRAMELEFT"), 2, row),
                state(load(luna, "FRAMERIGHT"), 2, row), state(load(luna, "FRAMEBOTTOM"), 2, row)]
        if t["dark"]:
            imgs = [darken(i) for i in imgs]
        pieces, x = nine(prefix, frame_pieces(*imgs, t), 0, row * (t["caption"] + 4))
        parts += pieces
        width = max(width, x)
    parts += maximized_parts(t, luna, 2 * (t["caption"] + 4))
    width = max(width, 76)
    height = 4 * (t["caption"] + 4)
    hints = []
    for p in ("", "decoration-", "decoration-inactive-"):
        hints += [
            f'<rect id="{p}hint-top-margin" x="0" y="0" width="1" height="{t["caption"]}" fill="none"/>',
            f'<rect id="{p}hint-left-margin" x="0" y="0" width="{t["border"]}" height="1" fill="none"/>',
            f'<rect id="{p}hint-right-margin" x="0" y="0" width="{t["border"]}" height="1" fill="none"/>',
            f'<rect id="{p}hint-bottom-margin" x="0" y="0" width="1" height="{t["border"]}" fill="none"/>',
        ]
    hints.append(f'<rect id="hint-stretch-borders" x="0" y="0" width="{t["border"]}" height="{t["border"]}" fill="none"/>')
    return SVG_HEAD.format(w=width, h=height) + "  " + "\n  ".join(parts + hints) + "\n</svg>\n"


def xp_button_svg(luna: Path, name: str, t) -> str:
    strip_name, glyph_name = BUTTONS[name]
    strip, glyphs = load(luna, strip_name), load(luna, glyph_name)
    button, glyph = t["button"], t["glyph"]
    parts, x = [], 0
    for aurorae_state, row in BUTTON_ROWS.items():
        face = state(strip, 8, row)
        pix = state(glyphs, 8, GLYPH_ROWS[aurorae_state])
        if t["dark"]:
            face, pix = darken(face), darken(pix, glyph=True)
        off = (button - glyph) // 2
        face.alpha_composite(pix, (off, off))
        # Nine pieces with 3 px corners: the button keeps its rounded white
        # rim at any size Aurorae asks for (it asks for exactly 21x21).
        c = 3
        pieces = {
            "topleft": face.crop((0, 0, c, c)), "top": face.crop((c, 0, button - c, c)),
            "topright": face.crop((button - c, 0, button, c)),
            "left": face.crop((0, c, c, button - c)), "center": face.crop((c, c, button - c, button - c)),
            "right": face.crop((button - c, c, button, button - c)),
            "bottomleft": face.crop((0, button - c, c, button)), "bottom": face.crop((c, button - c, button - c, button)),
            "bottomright": face.crop((button - c, button - c, button, button)),
        }
        p, x = nine(aurorae_state, pieces, x, 0)
        parts += p
    parts.append('<rect id="hint-stretch-borders" x="0" y="0" width="3" height="3" fill="none"/>')
    return SVG_HEAD.format(w=x, h=button) + "  " + "\n  ".join(parts) + "\n</svg>\n"


# ---------- the Windows 10/11 frames ----------

def win_decoration_svg(t, luna: Path) -> str:
    """A flat frame: the caption's colour and its 1 px border, and nothing in
    the middle - the window draws itself there."""
    cap, bd = t["caption"], t["border"]
    c = max(t["corner"], 1)  # the corner piece at least one pixel wide
    parts: list[str] = []
    width = 0
    for row, prefix in ((0, "decoration"), (1, "decoration-inactive")):
        face = t["caption_colors"][row]
        edge = t["border_colors"][row]
        topleft = Image.new("RGBA", (c, cap), (0, 0, 0, 0))
        d = ImageDraw.Draw(topleft)
        d.rectangle((0, 0, c - 1, cap - 1), fill=face)
        d.line((0, 0, c - 1, 0), fill=edge, width=1)
        d.line((0, 0, 0, cap - 1), fill=edge, width=1)

        top = Image.new("RGBA", (2, cap), (0, 0, 0, 0))
        d = ImageDraw.Draw(top)
        d.rectangle((0, 0, 1, cap - 1), fill=face)
        d.line((0, 0, 1, 0), fill=edge, width=1)

        topright = Image.new("RGBA", (c, cap), (0, 0, 0, 0))
        d = ImageDraw.Draw(topright)
        d.rectangle((0, 0, c - 1, cap - 1), fill=face)
        d.line((0, 0, c - 1, 0), fill=edge, width=1)
        d.line((c - 1, 0, c - 1, cap - 1), fill=edge, width=1)

        side = Image.new("RGBA", (bd, 8), edge)
        bottom = Image.new("RGBA", (16, bd), edge)
        pieces = {
            "topleft": topleft, "top": top, "topright": topright,
            "left": side, "center": Image.new("RGBA", (8, 8), (0, 0, 0, 0)), "right": side,
            "bottomleft": bottom.crop((0, 0, bd, bd)),
            "bottom": bottom.crop((8, 0, 10, bd)),
            "bottomright": bottom.crop((16 - bd, 0, 16, bd)),
        }
        p, x = nine(prefix, pieces, 0, row * (cap + 4))
        parts += p
        width = max(width, x)
    height = 2 * (cap + 4)
    parts += maximized_parts(t, luna, height)
    width = max(width, 76)
    height *= 2
    hints = []
    for p in ("", "decoration-", "decoration-inactive-"):
        hints += [
            f'<rect id="{p}hint-top-margin" x="0" y="0" width="1" height="{cap}" fill="none"/>',
            f'<rect id="{p}hint-left-margin" x="0" y="0" width="{bd}" height="1" fill="none"/>',
            f'<rect id="{p}hint-right-margin" x="0" y="0" width="{bd}" height="1" fill="none"/>',
            f'<rect id="{p}hint-bottom-margin" x="0" y="0" width="1" height="{bd}" fill="none"/>',
        ]
    hints.append(f'<rect id="hint-stretch-borders" x="0" y="0" width="{bd}" height="{bd}" fill="none"/>')
    return SVG_HEAD.format(w=width, h=height) + "  " + "\n  ".join(parts + hints) + "\n</svg>\n"


def glyph(name: str, size: int, colour, smooth: bool) -> Image.Image:
    """A caption glyph in Windows' line art, as a `size` x `size` picture.

    The square is even-sized (10x10) and its centre falls between the pixels:
    on the reference Windows 10 the maximize square is x 840..849, y 84..93,
    and the close cross runs corner to corner of exactly that square. Every
    line here therefore goes from the square's first pixel to its last one
    (index 0 to size - 1), never a pixel past it.

    The minimize bar lies on the square's middle row - Windows 10's row 89 of
    the square's 84..93, i.e. the sixth of ten rows - and not on its bottom
    edge, which is where it used to be drawn.

    11 draws the same line art with soft ends: the 1 px picture is blown up 4x,
    blurred by a quarter of a pixel and shrunk with LANCZOS, and its alpha is
    stretched back so the line stays as dark as the crisp one. The result is
    as soft as the reference Windows 11's own antialiased glyphs and still has
    no pixel outside the square.
    """
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    last = size - 1
    if name == "close":
        d.line((0, 0, last, last), fill=colour)
        d.line((0, last, last, 0), fill=colour)
    elif name == "minimize":
        d.line((0, size // 2, last, size // 2), fill=colour)
    elif name == "maximize":
        d.rectangle((0, 0, last, last), outline=colour)
    elif name == "restore":
        # The back window's top edge and right corner behind the front square,
        # as Windows draws it.
        d.line((2, 0, last, 0), fill=colour)
        d.line((last, 0, last, 7), fill=colour)
        d.rectangle((0, 2, 7, last), outline=colour)
    if smooth:
        scale = 4
        img = img.resize((size * scale, size * scale), Image.NEAREST)
        img = img.filter(ImageFilter.GaussianBlur(scale * 0.25))
        img = img.resize((size, size), Image.LANCZOS)
        red, green, blue, alpha = img.split()
        top = alpha.getextrema()[1] or 1
        alpha = alpha.point(lambda v: min(255, round(v * 255 / top)))
        img = Image.merge("RGBA", (red, green, blue, alpha))
    return img


def win_button_svg(name: str, t) -> str:
    size, glyph_size = t["button"], t["glyph"]
    height = t["caption"]
    parts, x = [], 0
    for aurorae_state, row in BUTTON_ROWS.items():
        active = not aurorae_state.endswith("inactive") or aurorae_state in ("active", "hover", "pressed")
        face = None
        if aurorae_state in ("hover", "hover-inactive"):
            face = t["face_hover"]
        elif aurorae_state in ("pressed", "pressed-inactive"):
            face = t["face_pressed"]
        colour = t["glyph_colors"][0 if active else 1]
        if name == "close" and aurorae_state in ("hover", "pressed", "hover-inactive", "pressed-inactive"):
            face = t["close_hover"] if aurorae_state.startswith("hover") else t["close_pressed"]
            colour = t["close_glyph"]
        img = Image.new("RGBA", (size, height), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        if face:
            d.rectangle((0, 0, size - 1, height - 1), fill=face)
        # The glyph's square is centred in the button, its centre between the
        # pixels of an even button width (46 x 30: x 18..27, y 10..19).
        pix = glyph(name, glyph_size, colour, t["smooth_glyph"])
        img.alpha_composite(pix, (size // 2 - glyph_size // 2, height // 2 - glyph_size // 2))
        # Nine pieces: the glyph sits in the centre, which Aurorae asks for at
        # exactly ButtonWidth x ButtonHeight, so it keeps its 1 px lines.
        c = 3
        pieces = {
            "topleft": img.crop((0, 0, c, c)), "top": img.crop((c, 0, size - c, c)),
            "topright": img.crop((size - c, 0, size, c)),
            "left": img.crop((0, c, c, height - c)), "center": img.crop((c, c, size - c, height - c)),
            "right": img.crop((size - c, c, size, height - c)),
            "bottomleft": img.crop((0, height - c, c, height)), "bottom": img.crop((c, height - c, size - c, height)),
            "bottomright": img.crop((size - c, height - c, size, height)),
        }
        p, x = nine(aurorae_state, pieces, x, 0)
        parts += p
    parts.append('<rect id="hint-stretch-borders" x="0" y="0" width="3" height="3" fill="none"/>')
    return SVG_HEAD.format(w=x, h=height) + "  " + "\n  ".join(parts) + "\n</svg>\n"


# ---------- the theme files ----------

def rc(t) -> str:
    shadow = ""
    if t["text_shadow"]:
        shadow = (f"UseTextShadow=true\n"
                  f"ActiveTextShadowColor={t['active_shadow']}\n"
                  f"InactiveTextShadowColor={t['inactive_shadow']}\n"
                  f"TextShadowOffsetX=1\n"
                  f"TextShadowOffsetY=1\n")
    else:
        shadow = "UseTextShadow=false\n"
    return f"""[General]
TitleAlignment=Left
TitleVerticalAlignment=CenterCenter
ActiveTextColor={t['active_text']}
InactiveTextColor={t['inactive_text']}
{shadow}LeftButtons={t['left_buttons']}
RightButtons={t['right_buttons']}
Animation=0
Shadow=false

[Layout]
BorderLeft={t['border']}
BorderRight={t['border']}
BorderBottom={t['border']}
TitleEdgeTop={t['button_top']}
TitleEdgeBottom={t['caption'] - t['button_top'] - t['button_height']}
TitleEdgeTopMaximized={t['button_top']}
TitleEdgeBottomMaximized={t['caption'] - t['button_top'] - t['button_height']}
TitleEdgeLeft={t['icon_left']}
TitleEdgeRight={t['button_right']}
TitleEdgeLeftMaximized={t['icon_left']}
TitleEdgeRightMaximized={t['button_right']}
TitleHeight={t['title_height']}
TitleBorderLeft=4
TitleBorderRight=4
ButtonWidth={t['button']}
ButtonHeight={t['button_height']}
ButtonMarginTop=0
ButtonMarginTopMaximized=0
ButtonSpacing={t['button_spacing']}
ButtonWidthMenu=16
ExplicitButtonSpacer=0
"""


def metadata(t) -> str:
    name = t["name"]
    return f"""[Desktop Entry]
Name={name}
Comment={t['comment']}
X-KDE-PluginInfo-Name={name}
X-KDE-PluginInfo-Author=eliotbyte
X-KDE-PluginInfo-Email=eliotbyte@proton.me
X-KDE-PluginInfo-Version=0.2
X-KDE-PluginInfo-License=AGPLv3
X-KDE-PluginInfo-Website=https://gitgud.io/wackyideas/aerothemeplasma
"""


def write_theme(out: Path, t, luna: Path) -> None:
    name = t["name"]
    out.mkdir(parents=True, exist_ok=True)
    if t["raster"]:
        decoration = xp_decoration_svg(luna, t)
        buttons = {button: xp_button_svg(luna, button, t) for button in BUTTONS}
    else:
        decoration = win_decoration_svg(t, luna)
        buttons = {button: win_button_svg(button, t) for button in BUTTONS}
    (out / "decoration.svg").write_text(decoration, encoding="utf-8")
    for button, svg in buttons.items():
        (out / f"{button}.svg").write_text(svg, encoding="utf-8")
    (out / f"{name}rc").write_text(rc(t), encoding="utf-8")
    (out / "metadata.desktop").write_text(metadata(t), encoding="utf-8")


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--out", type=Path, required=True, help="folder to put the themes in")
    p.add_argument("--theme", action="append", choices=list(THEMES),
                   help="theme to write; repeatable; default: all")
    p.add_argument("--luna", type=Path, default=LUNA, help="the extracted luna.msstyles Luna Blue images")
    args = p.parse_args()

    for key in args.theme or list(THEMES):
        t = THEMES[key]
        write_theme(args.out / t["name"], t, args.luna)
        print(f"wrote {args.out / t['name']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
