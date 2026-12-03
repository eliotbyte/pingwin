# XPLuna window frame (Aurorae)

Windows XP Luna window decoration, in two themes: `XPLuna` (light, Luna Blue)
and `XPLuna-Dark` (the same shape in the colours of Aeroshell XP Blue Dark).

## What it is made of

XP's own frame art: the `Window::*` bitmaps of `luna.msstyles` (Windows XP
x64), parsed into `research/xp/luna-blue` by
`tools/win-research/msstyles_xp.py`, cut by
`tools/decorations/build_decoration.py` into the pieces Aurorae stretches and
embedded in the SVGs as PNGs - the same way the XP Start button's
`start-*.png` are the `Window::StartButton` frames. The light theme uses
them as they are, the dark one recoloured into the Aeroshell XP Blue Dark
palette (glyphs stay white).

| What | Value (`properties.json`) |
|---|---|
| caption | 29 px, `FRAMECAPTION` (active, inactive), round top corners inside the 5 px border |
| frame | 5 px at the sides and bottom (`FRAMELEFT`/`FRAMERIGHT`/`FRAMEBOTTOM`) |
| caption buttons | 21x21, 5 px from the top, close 5 px from the window's outer right edge, 3 px apart (`OFFSET` -25/-49/-73, 5) |
| button states | 8: normal, hot, pressed, disabled, then the same for an inactive window |
| glyphs | 13x13 (`*GLYPH_BMP`), centred in the button |
| window icon | left of the title (`ButtonsOnLeft=M`), 16 px, 6 px from the outer left edge |
| title text | Trebuchet MS 10 bold (`styles/xp.json` `fonts.windowTitle`), white, 1 px shadow `#0a1883`; inactive `#d8e4f8` |

The 9-slice corners are 5 px, the caption's rounded corner radius: Aurorae
sizes the top corners by the side border, so the caption's 28/35 px sizing
margins cannot be kept; only its middle column is stretched.

## Rebuilding

```sh
tools/decorations/build_decoration.py --out plasma/aurorae
```

Needs `research/xp/luna-blue/images` (not in the repository) or `--luna DIR`.
Writes both themes: `decoration.svg` (`decoration` and `decoration-inactive`),
`close/minimize/maximize/restore.svg` (eight states each), the `.rc` and
`metadata.desktop`.

## Why Aurorae and not SMOD

SMOD is the project's Windows 7/10/11 decoration and paints Aero glass in C++.
XP's frame is a flat bitmap with a 29 px caption, which is exactly what
Aurorae's 9-piece SVG does, and it ships with KWin itself - nothing extra to
install, and one less thing to keep working on Plasma 6.6-6.8.

KWin picks the theme by `kwinrc`:

```ini
[org.kde.kdecoration2]
library=org.kde.kwin.aurorae.v2
theme=__aurorae__svg__XPLuna
ButtonsOnLeft=M
ButtonsOnRight=IAX
```

`plasma-apply-aurorae __aurorae__svg__XPLuna` applies it in a session.

## Checking it

The frame is checked in the test VM, not on the host: copy the theme to
`~/.local/share/aurorae/themes/`, then

```sh
plasma-apply-aurorae Breeze
plasma-apply-aurorae __aurorae__svg__XPLuna   # forces a reload of the theme
tools/vm/screenshot.sh kubuntu-26.04 /tmp/frame.png
```

`plasma-apply-aurorae` only reloads when the theme actually changes, so
switching away and back is what makes it pick up an edited SVG.
