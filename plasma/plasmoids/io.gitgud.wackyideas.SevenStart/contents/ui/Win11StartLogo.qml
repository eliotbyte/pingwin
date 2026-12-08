// SPDX-License-Identifier: GPL-2.0-or-later

// The four squares of the Windows 11 Start button, and their own animation
// (T49). Windows draws them as a Lottie icon (Taskbar.View.dll,
// AnimatedVisuals::StartLight, research/vm/win11/anim/decompile.md §2): the
// squares do not move; a solid accent #0077D2 runs over them as a wave on the
// press, one square 16,7 ms after the next, and on the release a turquoise
// #4DD2FF glint runs after the wave as the accent fades. The whole button's
// 0,8 press-in is the shared animation of CompactRepresentation.qml.
//
// At rest nothing of this is visible: the squares are drawn in the style's own
// colour, so the still panel is the picture it was before.
import QtQuick
import org.aeroshell.style

Item {
    id: logo

    // The style's square colour at rest (11: #0067c0, 10: white).
    property color baseColor: "#0067c0"
    // Only 11 has the logo's own animation; 10's four squares stay still.
    property bool animated: false
    property bool pressed: false

    implicitWidth: 18
    implicitHeight: 18

    // decompile.md §2: the accent is the Lottie colour wave's solid layer.
    readonly property color accentColour: "#0077d2"
    readonly property color glintColour: "#4dd2ff"
    // One square's step of the wave, 1 frame of the 3500 ms timeline.
    readonly property int waveStep: 17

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

    Grid {
        anchors.fill: parent
        columns: 2
        spacing: 2

        Repeater {
            id: squares
            model: 4

            Item {
                id: square
                width: 8
                height: 8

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

                Rectangle {
                    anchors.fill: parent
                    color: logo.baseColor
                }
                Rectangle {
                    anchors.fill: parent
                    color: logo.accentColour
                    opacity: square.accentOpacity
                }
                Rectangle {
                    anchors.fill: parent
                    color: logo.glintColour
                    opacity: square.glintOpacity
                }
            }
        }
    }
}
