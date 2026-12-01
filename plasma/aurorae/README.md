# XPLuna window frame (Aurorae)

Windows XP Luna window decoration, in two themes: `XPLuna` (light, Luna Blue)
and `XPLuna-Dark` (the same shape in the colours of Aeroshell XP Blue Dark).

## Geometry and colours, all measured

Taken from the `Window::*` bitmaps of `luna.msstyles` (Windows XP x64), parsed
into `research/xp/luna-blue` by `tools/win-research/msstyles_xp.py`:

| What | Value |
|---|---|
| caption height | 29 px (`FRAMECAPTION` frame) |
| caption buttons | 21x21, 4 px from the top, gap 3 px, order minimize, maximize, close |
| frame border | 5 px at the sides and bottom |
| active caption | `#0058eb` -> `#3f97ff` (1 px highlight) -> `#0050e2` -> `#026afe` -> `#0043cf` |
| inactive caption | `#688de0` -> `#9bb7ea` -> `#7993de` -> `#82a9e9` |
| side border | `#0019cf` -> `#0731d8` -> `#1255e7` -> `#166aee`, inner line `#0855dd` |
| bottom border | `#0048f1` -> `#003dd8` -> `#002ebf` -> `#001ea0` -> `#00138c` |
| title text | white, 1 px shadow `#0a1883`; inactive `#d8e4f8` |
| close button | red `#e45f3e`; minimize/maximize blue `#3b77f5` |

The glyphs are redrawn from the measured 19x19 bitmaps (an X, a square, a bar
and the restore pair), not copied.

## Rebuilding

```sh
tools/decorations/build_decoration.py --out plasma/aurorae
```

Writes both themes: `decoration.svg` (9-piece frame, `decoration` and
`decoration-inactive`), `close/minimize/maximize/restore.svg` (5 states each),
the `.rc` with the measured layout and `metadata.desktop`.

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
ButtonsOnLeft=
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
