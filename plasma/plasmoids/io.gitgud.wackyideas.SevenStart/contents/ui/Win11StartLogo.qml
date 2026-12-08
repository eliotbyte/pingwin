// SPDX-License-Identifier: GPL-2.0-or-later

// The four squares of the Windows 11 Start button, and their own animation
// (T49). Windows draws them as a Lottie icon (Taskbar.View.dll,
// AnimatedVisuals::StartLight / StartDark, research/vm/win11/anim/
// decompile.md §2): the squares do not move; a solid accent #0077D2 runs over
// them as a wave on the press, one square 16,7 ms after the next, and on the
// release a turquoise #4DD2FF glint runs after the wave as the accent fades.
// The whole button's 0,8 press-in is the shared animation of
// CompactRepresentation.qml.
//
// The squares at rest are Windows 11's own drawing (T51): 11x11 px with a 1 px
// gap and a 1 px corner radius, each one filled with a 45° linear gradient —
// measured pixel by pixel on the reference shots
// (research/vm/win11/scenes/reference/desktop.png, .../reference-dark/
// desktop.png, 100 %). Windows has a light and a dark palette of them
// (StartLight, StartDark); the dark one is the brighter cyan of the dark
// taskbar. Style 10 shares this component but keeps its plain square.
import QtQuick
import QtQuick.Window
import QtQuick.Shapes
import org.aeroshell.style

Item {
    id: logo

    // The style's square colour at rest (10: white). Style 11 draws the four
    // gradients below and does not use it.
    property color baseColor: "#0067c0"
    // Only 11 has the logo's own animation; 10's four squares stay still.
    property bool animated: false
    // Windows 11's drawing: 11 px squares, 1 px gap, rounded corners and a
    // gradient in each (T51). 10 keeps the flat 8 px square with a 2 px gap.
    property bool eleven: false
    property bool pressed: false

    // Windows 11's squares, measured on the reference: 11x11 with a 1 px gap
    // (23x23 in all) and a 1 px corner radius, read at 100 %.
    readonly property int squareBase: eleven ? 11 : 8
    readonly property int gapBase: eleven ? 1 : 2
    readonly property real radiusBase: eleven ? 1 : 0

    // The panel is drawn at the screen's scale. Sizes are taken in device
    // pixels and turned back into logical ones, so a square starts and ends on
    // a device pixel at 125, 150 and 200 % (the trick of XpStart.qml; Screen.
    // devicePixelRatio lies on this stand, the window's ratio does not).
    readonly property real ratio: logo.Window.window
                                  ? logo.Window.window.devicePixelRatio : 1
    readonly property int squareDevice: Math.round(squareBase * ratio)
    readonly property int gapDevice: Math.round(gapBase * ratio)
    readonly property real squareSize: squareDevice / ratio
    readonly property real gap: gapDevice / ratio
    readonly property real cornerRadius: Math.round(radiusBase * ratio) / ratio

    implicitWidth: 2 * squareSize + gap
    implicitHeight: 2 * squareSize + gap

    // decompile.md §2: the accent is the Lottie colour wave's solid layer.
    readonly property color accentColour: "#0077d2"
    readonly property color glintColour: "#4dd2ff"
    // One square's step of the wave, 1 frame of the 3500 ms timeline.
    readonly property int waveStep: 17

    // The gradient of each square, light to dark from the top-left corner.
    // Light palette: StartLight at 100 % on the #eeeeee taskbar; dark: StartDark
    // on the #1c1c1c one. Squares run 0 = top-left, 1 = top-right, 2 =
    // bottom-left, 3 = bottom-right.
    function gradientStart(index) {
        if (Style.dark) {
            return ["#7af5ff", "#5ddeff", "#53d7ff", "#3ac2ff"][index];
        }
        return ["#4cd1fe", "#2dacec", "#25a4e8", "#0e88dd"][index];
    }
    function gradientEnd(index) {
        if (Style.dark) {
            return ["#4fd2ff", "#2fb8ff", "#1facff", "#099bff"][index];
        }
        return ["#25a3e9", "#0d86db", "#0075d1", "#0077d3"][index];
    }

    // A rounded rectangle as an SVG path, so the corner radius follows the
    // screen's scale and stays a circle at 200 %.
    function roundedPath(w, h, r) {
        if (r <= 0) {
            return "M0,0 L" + w + ",0 L" + w + "," + h + " L0," + h + " Z";
        }
        return "M" + r + ",0 L" + (w - r) + ",0 A" + r + "," + r + " 0 0 1 " + w + "," + r
             + " L" + w + "," + (h - r) + " A" + r + "," + r + " 0 0 1 " + (w - r) + "," + h
             + " L" + r + "," + h + " A" + r + "," + r + " 0 0 1 0," + (h - r)
             + " L0," + r + " A" + r + "," + r + " 0 0 1 " + r + ",0 Z";
    }

    function startPress() {
        for (let i = 0; i < squares.count; ++i) {
            squares.itemAt(i).press();
        }
    }
    function startRelease() {
        for (let i = 0; i < squares.count; ++i) {
            squares.itemAt(i).release();
        }
    }
    function reset() {
        for (let i = 0; i < squares.count; ++i) {
            squares.itemAt(i).reset();
        }
    }

    onPressedChanged: {
        if (pressed) {
            startPress();
        } else {
            startRelease();
        }
    }
    // The switch (ANIM-006): a state change stays, its movement does not.
    onAnimatedChanged: if (!animated) reset()

    Repeater {
        id: squares
        model: 4

        Item {
            id: square
            // 0 top-left, 1 top-right, 2 bottom-left, 3 bottom-right.
            x: (index % 2) * (logo.squareSize + logo.gap)
            y: Math.floor(index / 2) * (logo.squareSize + logo.gap)
            width: logo.squareSize
            height: logo.squareSize

            property real accentOpacity: 0
            property real glintOpacity: 0

            function press() {
                if (!logo.animated) {
                    accentOpacity = 1;
                    return;
                }
                releaseAnim.stop();
                pressAnim.restart();
            }
            function release() {
                if (!logo.animated) {
                    accentOpacity = 0;
                    return;
                }
                pressAnim.stop();
                releaseAnim.restart();
            }
            function reset() {
                pressAnim.stop();
                releaseAnim.stop();
                accentOpacity = 0;
                glintOpacity = 0;
            }

            // PressedOff → PressedOff: the accent runs in, each square a
            // frame later than the last, about 120 ms each.
            SequentialAnimation {
                id: pressAnim
                PauseAnimation { duration: index * logo.waveStep }
                NumberAnimation { target: square; property: "accentOpacity"; to: 1; duration: 120 }
            }
            // Released: the accent fades out the same way and the glint
            // runs after it (50 ms up, 160 ms down).
            SequentialAnimation {
                id: releaseAnim
                PauseAnimation { duration: index * logo.waveStep }
                ParallelAnimation {
                    NumberAnimation { target: square; property: "accentOpacity"; to: 0; duration: 100 }
                    SequentialAnimation {
                        PauseAnimation { duration: 20 }
                        NumberAnimation { target: square; property: "glintOpacity"; to: 1; duration: 50 }
                        NumberAnimation { target: square; property: "glintOpacity"; to: 0; duration: 160 }
                    }
                }
            }

            // 11's own face: a gradient over the diagonal of the square.
            Shape {
                anchors.fill: parent
                visible: logo.eleven
                ShapePath {
                    strokeWidth: 0
                    fillGradient: LinearGradient {
                        x1: 0
                        y1: 0
                        x2: square.width
                        y2: square.height
                        GradientStop { position: 0; color: logo.gradientStart(index) }
                        GradientStop { position: 1; color: logo.gradientEnd(index) }
                    }
                    PathSvg { path: logo.roundedPath(square.width, square.height, logo.cornerRadius) }
                }
            }
            // 10's plain square, as it was.
            Rectangle {
                anchors.fill: parent
                visible: !logo.eleven
                color: logo.baseColor
            }
            Rectangle {
                anchors.fill: parent
                radius: logo.cornerRadius
                color: logo.accentColour
                opacity: square.accentOpacity
            }
            Rectangle {
                anchors.fill: parent
                radius: logo.cornerRadius
                color: logo.glintColour
                opacity: square.glintOpacity
            }
        }
    }
}
