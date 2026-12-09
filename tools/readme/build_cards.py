#!/usr/bin/env python3
"""Draws the cards of README.md (assets/cards/): the four styles and the big
screenshot.

    tools/readme/build_cards.py SHOTS_DIR

SHOTS_DIR holds hero-7.png (the 7 desktop with Start open) and
desk-{xp,7,10,11}.png (empty desktops). Needs Pillow, ImageMagick and Noto Sans.
The cards are drawn at four times their size on the page and saved at two.
"""
import io
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

REPO = Path(__file__).resolve().parents[2]
SHOTS = Path(sys.argv[1])
OUT = REPO / "assets/cards"
K = 4  # drawing pixels for one page pixel
W = 830  # the width of a README on GitHub
NOTO = "/usr/share/fonts/truetype/noto/NotoSans-%s.ttf"

TEXT = {
    "en": dict(title="Multiple Windows styles — your choice",
               sub="Bring back the look of your favourite Windows on KDE Plasma.",
               more="And more", lines=["Light and dark modes,", "your own colours"],
               badge="Windows 7 style"),
}


def font(size, weight="Regular"):
    return ImageFont.truetype(NOTO % weight, round(size * K))


def px(*v):
    return tuple(round(x * K) for x in v)


def mask(size, radius):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), round(radius * K), fill=255)
    return m


def gradient(size, top, bottom):
    g = Image.new("RGB", (1, 256))
    for y in range(256):
        g.putpixel((0, y), tuple(round(a + (b - a) * y / 255) for a, b in zip(top, bottom)))
    return g.resize(size)


def cover(img, size, centre=(0.5, 0.5), zoom=1.0):
    """The part of `img` that fills `size`, around `centre`."""
    s = max(size[0] / img.width, size[1] / img.height) * zoom
    w, h = size[0] / s, size[1] / s
    x = min(max(img.width * centre[0] - w / 2, 0), img.width - w)
    y = min(max(img.height * centre[1] - h / 2, 0), img.height - h)
    return img.resize(size, Image.LANCZOS, box=(x, y, x + w, y + h))


def window_mark(d, x, y, s, colours, skew):
    """Four panes: the sign of a version. `skew` leans them in perspective."""
    gap = 0.07
    def point(u, v):
        if skew:
            v = 0.5 + (v - 0.5) * (0.76 + 0.24 * u)
        return px(x + u * s, y + v * s)
    for i, c in enumerate(colours):
        u0, v0 = (i % 2) * (0.5 + gap / 2), (i // 2) * (0.5 + gap / 2)
        u1, v1 = u0 + 0.5 - gap / 2, v0 + 0.5 - gap / 2
        d.polygon([point(u0, v0), point(u1, v0), point(u1, v1), point(u0, v1)], fill=c)


def layers_icon(d, x, y, s, colour, width):
    """A stack of three sheets."""
    cx, w, h = x + s / 2, s / 2, s * 0.24
    top = y + h
    d.line([px(cx, top - h), px(cx + w, top), px(cx, top + h), px(cx - w, top), px(cx, top - h), px(cx + w, top)],
           fill=colour, width=round(width * K), joint="curve")
    for k in (1, 2):
        yy = top + k * s * 0.22
        d.line([px(cx - w, yy), px(cx, yy + h), px(cx + w, yy)], fill=colour, width=round(width * K), joint="curve")


START = REPO / "plasma/plasmoids/io.gitgud.wackyideas.SevenStart/contents/ui"


def xp_flag():
    svg = REPO / "plasma/icons/XPLuna/extra/start-here-color.svg"  # the waving flag, public domain
    png = subprocess.run(["magick", "-background", "none", "-density", "384", svg, "png:-"],
                         check=True, capture_output=True).stdout
    flag = Image.open(io.BytesIO(png)).convert("RGBA")
    return flag.resize(px(flag.width / flag.height * 22, 22), Image.LANCZOS)


def seven_flag():
    """Windows 7's: the same flag, lit from its middle."""
    flag = xp_flag()
    w, h = flag.size
    light = Image.radial_gradient("L").resize((w, h)).point(lambda v: max(0, round(200 - v * 1.45)))
    lit = Image.composite(Image.new("RGB", (w, h), "#fffbe0"), flag.convert("RGB"), light)
    lit.putalpha(flag.getchannel("A"))
    return lit


LOGOS = {"xp": xp_flag, "7": seven_flag}


def finish(card, name):
    OUT.mkdir(parents=True, exist_ok=True)
    card = card.resize((W * 2, round(card.height * 2 / K)), Image.LANCZOS)
    card.save(OUT / f"{name}.webp", quality=92, method=6)
    print(name, card.size, (OUT / f"{name}.webp").stat().st_size // 1024, "KB")


def styles(lang):
    t = TEXT[lang]
    H = 224
    size = px(W, H)
    card = gradient(size, (17, 34, 60), (10, 20, 38)).convert("RGB")
    glow = Image.new("L", size, 0)
    ImageDraw.Draw(glow).ellipse(px(-120, -190, 420, 130), fill=70)
    glow = glow.filter(ImageFilter.GaussianBlur(60 * K))
    card.paste(Image.new("RGB", size, (38, 120, 230)), (0, 0), glow)
    d = ImageDraw.Draw(card)

    layers_icon(d, 25, 19, 40, "#dbe9ff", 2.4)
    d.text(px(83, 12), t["title"], font=font(21, "Bold"), fill="#ffffff")
    d.text(px(83, 42), t["sub"], font=font(14), fill="#b9c9e2")

    tiles = [("xp", "Windows XP", "xp", False, (0.55, 0.5), 1.0),
             ("7", "Windows 7", "7", False, (0.5, 0.52), 1.15),
             ("10", "Windows 10", ["#29b0ff"] * 4, True, (0.72, 0.5), 1.15),
             ("11", "Windows 11", ["#4cc2ff"] * 4, False, (0.5, 0.45), 1.05)]
    gap, left, top, th = 12, 18, 78, 128
    tw = (W - 2 * left - 4 * gap) / 5
    for i, (key, label, colours, skew, centre, zoom) in enumerate(tiles):
        x = left + i * (tw + gap)
        box = px(tw, th)
        desk = Image.open(SHOTS / f"desk-{key}.png").convert("RGB")
        desk = desk.crop((0, 0, desk.width, 725))  # without the taskbar
        tile = cover(desk, box, centre, zoom)
        bar = Image.new("L", box, 0)
        bh = round(34 * K)
        bar.paste(205, (0, box[1] - bh, box[0], box[1]))
        tile.paste(Image.new("RGB", box, (8, 15, 30)), (0, 0), bar)
        m = mask(box, 9)
        card.paste(tile, px(x, top), m)
        d.rounded_rectangle((*px(x, top), *px(x + tw, top + th)), round(9 * K), outline="#4f7fbf", width=K)
        f = font(14, "Bold")
        lw = d.textlength(label, font=f) / K
        # XP and 7 carry their own pictures: the waving flag.
        picture = LOGOS[colours]() if isinstance(colours, str) else None
        mw = picture.width / K if picture else 16
        start = x + (tw - lw - mw - 8) / 2
        if picture:
            card.paste(picture, px(start, top + th - 17 - picture.height / K / 2), picture)
        else:
            window_mark(d, start, top + th - 25, 16, colours, skew)
        d.text(px(start + mw + 8, top + th - 17), label, font=f, fill="#ffffff", anchor="lm")

    # the fifth: a dashed frame
    x = left + 4 * (tw + gap)
    ring = Image.new("L", px(tw, th), 0)
    ImageDraw.Draw(ring).rounded_rectangle((0, 0, *px(tw - 0.5, th - 0.5)), round(9 * K), outline=255, width=round(1.4 * K))
    dashes = Image.new("L", ring.size, 0)
    dd = ImageDraw.Draw(dashes)
    for k in range(-ring.height, ring.width + ring.height, round(10 * K)):
        dd.line([(k, 0), (k + ring.height, ring.height)], fill=255, width=round(4 * K))
    card.paste(Image.new("RGB", ring.size, "#7d97bd"), px(x, top), Image.composite(ring, Image.new("L", ring.size, 0), dashes))
    layers_icon(d, x + tw / 2 - 14, top + 17, 28, "#dbe9ff", 1.9)
    d.text(px(x + tw / 2, top + 66), t["more"], font=font(15, "Bold"), fill="#ffffff", anchor="mm")
    for k, line in enumerate(t["lines"]):
        d.text(px(x + tw / 2, top + 88 + 17 * k), line, font=font(11.5), fill="#b9c9e2", anchor="mm")
    return card, size


def rounded(card, size, outline):
    out = Image.new("RGBA", size, (0, 0, 0, 0))
    out.paste(card, (0, 0), mask(size, 12))
    ImageDraw.Draw(out).rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), round(12 * K), outline=outline, width=round(1.5 * K))
    return out


def hero(lang):
    shot = Image.open(SHOTS / "hero-7.png").convert("RGB")
    size = px(W, W * shot.height / shot.width)
    card = shot.resize(size, Image.LANCZOS)
    f1, f2 = font(15, "Bold"), font(12.5)
    d = ImageDraw.Draw(card)
    tw = max(d.textlength("KDE Plasma", font=f1), d.textlength(TEXT[lang]["badge"], font=f2)) / K
    bw, bh = tw + 72, 52
    x, y = W - bw - 18, 18
    over = Image.new("L", size, 0)
    ImageDraw.Draw(over).rounded_rectangle((*px(x, y), *px(x + bw, y + bh)), round(10 * K), fill=215)
    card.paste(Image.new("RGB", size, (9, 22, 45)), (0, 0), over)
    d.rounded_rectangle((*px(x, y), *px(x + bw, y + bh)), round(10 * K), outline="#8ebcf5", width=round(1.2 * K))
    logo = Image.open(REPO / "assets/logo.png").resize(px(38, 38), Image.LANCZOS)
    card.paste(logo, px(x + 10, y + 7), logo)
    d.text(px(x + 57, y + 17), "KDE Plasma", font=f1, fill="#ffffff", anchor="lm")
    d.text(px(x + 57, y + 36), TEXT[lang]["badge"], font=f2, fill="#c6d6ee", anchor="lm")
    return card, size


for lang in TEXT:
    for name, make in (("styles", styles), ("hero", hero)):
        finish(rounded(*make(lang), "#3f76bd"), f"{name}-{lang}")
