// SPDX-License-Identifier: GPL-2.0-or-later

// Windows 11's magnifier, drawn rather than taken from the icon theme, because
// it turns when the search opens (T49). Windows' icon is a Lottie visual
// (Taskbar.View.dll, AnimatedVisuals::SearchLight, research/vm/win11/anim/
// decompile.md §4): on the press the lens shrinks to 0,9; when the search
// opens it overshoots to 1,149 (167 ms) and settles at 1,1 (317 ms) while it
// turns 180 degrees, from 45 to -135, over 400 ms. At rest it is 45 degrees
// and 1, as before.
import QtQuick

Item {
    id: icon

    property color colour: "#ffffff"
    property bool pressed: false
    property bool open: false
    property bool animated: true

    implicitWidth: 18
    implicitHeight: 18

    // Kept as two plain numbers: the release is two keyframes (1,149 then
    // 1,1), which no single Behavior can do.
    property real lensScale: 1
    property real angle: 45

    scale: lensScale
    rotation: angle
    transformOrigin: Item.Center

    function press() {
        if (!animated) { lensScale = 0.9; return; }
        settle.stop();
        turnBack.stop();
        pressedAnim.restart();
    }
    function release(opens) {
        pressedAnim.stop();
        if (!animated) {
            lensScale = opens ? 1.1 : 1;
            angle = opens ? -135 : 45;
            return;
        }
        if (opens) {
            openAnim.restart();
            turnAnim.restart();
        } else {
            settle.restart();
            turnBack.restart();
        }
    }
    function reset() {
        pressedAnim.stop(); openAnim.stop(); settle.stop(); turnAnim.stop(); turnBack.stop();
        lensScale = 1;
        angle = 45;
    }

    // Pressed: 1 → 0,9 over 150 ms, S0 (0.167,0.167)(0,1).
    NumberAnimation {
        id: pressedAnim
        target: icon
        property: "lensScale"
        to: 0.9
        duration: 150
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.167, 0.167, 0, 1, 1, 1]
    }
    // Released into the open search: 0,9 → 1,149 (167 ms, S4) → 1,1 (317 ms,
    // S5), and the 180 degree turn over 400 ms (S3).
    SequentialAnimation {
        id: openAnim
        NumberAnimation {
            target: icon
            property: "lensScale"
            to: 1.149
            duration: 167
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.85, 0, 0.75, 1, 1, 1]
        }
        NumberAnimation {
            target: icon
            property: "lensScale"
            to: 1.1
            duration: 317
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.35, 0, 0, 1, 1, 1]
        }
    }
    NumberAnimation {
        id: settle
        target: icon
        property: "lensScale"
        to: 1
        duration: 200
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.167, 0.167, 0, 1, 1, 1]
    }
    NumberAnimation {
        id: turnAnim
        target: icon
        property: "angle"
        to: -135
        duration: 400
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.167, 0.167, 0.25, 1, 1, 1]
    }
    NumberAnimation {
        id: turnBack
        target: icon
        property: "angle"
        to: 45
        duration: 200
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.167, 0.167, 0, 1, 1, 1]
    }

    Item {
        id: group
        anchors.fill: parent

        Rectangle {
            id: lens
            x: (parent.width - width) / 2 - 1
            y: (parent.height - height) / 2 - 1
            width: 11
            height: 11
            radius: width / 2
            color: "transparent"
            border.width: 1.5
            border.color: icon.colour
        }
        Rectangle {
            // The handle, 45 degrees off the lens's lower right in the item's
            // own frame; the group's rotation carries it around.
            x: lens.x + lens.width / 2 + 3
            y: lens.y + lens.height / 2 + 3
            width: 1.5
            height: 6
            radius: 0.75
            color: icon.colour
            transform: Rotation { origin.x: 0; origin.y: 0; angle: 45 }
        }
    }
}
