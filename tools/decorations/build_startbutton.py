#!/usr/bin/env python3
"""Write the XP Start button's three faces from Luna's own bitmap.

    tools/decorations/build_startbutton.py [LUNA_IMAGES_DIR]

Writes plasma/plasmoids/io.gitgud.wackyideas.SevenStart/contents/ui/images/
start-normal.png, start-hot.png and start-pressed.png (99x33 each), the three
frames XpStart.qml draws as one BorderImage: the button's normal, hot and
pressed states.

The source is Window::StartButton of luna.msstyles
(BLUE_STARTBUTTON_BMP, 99x99: three states of 33 rows), extracted with
research/xp/luna-blue/images (research/ is not published; the same files
build_decoration.py cuts the frames from).

The Luna bitmap is a copy of the taskbar: its last two rows are the blue
strip *below* the button, not the button. Drawn as they are in a 30 px panel
they put 2 px of panel-coloured fringe under the green face, and the button
stops 2 px above the screen's bottom edge (T35). Windows XP's Start button
fills the taskbar's height - a click in the left bottom corner hits it - so
the two rows continue the face's own bottom edge instead: the last button row
dimmed a little, twice, which is the shade the real button ends in.
"""
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_decoration import LUNA  # noqa: E402

OUT = (Path(__file__).resolve().parents[2] / "plasma" / "plasmoids"
       / "io.gitgud.wackyideas.SevenStart" / "contents" / "ui" / "images")
FRAME_HEIGHT = 33
STATES = ("normal", "hot", "pressed")
# How much darker the two rows below the face are than its last row.
SHADE = (0.92, 0.84)


def extend_face(frame: Image.Image) -> Image.Image:
    """The frame's last two rows are the taskbar behind the button: replace
    them with the face's bottom edge, dimmed, so it reaches the panel's edge."""
    out = frame.convert("RGBA").copy()
    px = out.load()
    w, h = out.size
    last = h - 1 - len(SHADE)
    for i, factor in enumerate(SHADE, start=1):
        y = last + i
        for x in range(w):
            r, g, b, a = px[x, last]
            px[x, y] = (round(r * factor), round(g * factor), round(b * factor), a)
    return out


def main() -> None:
    luna = Path(sys.argv[1]) if len(sys.argv) > 1 else LUNA
    strip = Image.open(luna / "BLUE_STARTBUTTON_BMP.png").convert("RGBA")
    if strip.size != (99, FRAME_HEIGHT * len(STATES)):
        sys.exit(f"{luna / 'BLUE_STARTBUTTON_BMP.png'}: {strip.size}, "
                 f"expected 99x{FRAME_HEIGHT * len(STATES)}")
    OUT.mkdir(parents=True, exist_ok=True)
    for row, state in enumerate(STATES):
        frame = strip.crop((0, row * FRAME_HEIGHT, strip.width, (row + 1) * FRAME_HEIGHT))
        path = OUT / f"start-{state}.png"
        extend_face(frame).save(path, optimize=True)
        print(path.relative_to(Path(__file__).resolve().parents[2]))


if __name__ == "__main__":
    main()
