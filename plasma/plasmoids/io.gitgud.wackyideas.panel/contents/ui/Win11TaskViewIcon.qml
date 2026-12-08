// SPDX-License-Identifier: GPL-2.0-or-later

// Window 11's Task View icon: two rounded windows, drawn with rectangles rather
// than an icon theme glyph, because it has an animation of its own (T49).
// Windows' icon is a Lottie visual (Taskbar.View.dll, AnimatedVisuals::
// TaskViewLight, research/vm/win11/anim/decompile.md §3): the two windows grow
// and move towards each other on the press (1,10 and 1,35 x 1,42 over 150 ms),
// and when the view opens they spread apart and lie flatter (0,88 and 0,941 x
// 0,673). At rest they are where they always were.
import QtQuick

Item {
    id: icon

    property color colour: "#ffffff"
    property bool pressed: false
    property bool open: false

    implicitWidth: 18
    implicitHeight: 18

    // The front window (A, lower left) and the back one (B, upper right). The
    // numbers are the reference icon's 24x24 layout scaled to 18 px.
    Item {
        id: front
        width: 11
        height: 9
        x: 1.4 - width / 2
        y: 10.2 - height / 2
        transformOrigin: Item.Center
        Rectangle {
            anchors.fill: parent
            radius: 1
            color: "transparent"
            border.width: 1.4
            border.color: icon.colour
        }
    }
    Item {
        id: back
        width: 11
        height: 9
        x: 11.2 - width / 2
        y: 7.0 - height / 2
        transformOrigin: Item.Center
        Rectangle {
            anchors.fill: parent
            radius: 1
            color: "transparent"
            border.width: 1.4
            border.color: icon.colour
        }
    }

    // The two states of decompile.md §3: pressed (windows grown, moved to the
    // middle) and open (spread out, flatter). Rest is 1 and the offsets above.
    state: pressed ? "pressed" : (open ? "open" : "off")
    states: [
        State {
            name: "off"
            PropertyChanges { target: front; x: 1.4 - front.width / 2; y: 10.2 - front.height / 2; scale: 1; }
            PropertyChanges { target: back; x: 11.2 - back.width / 2; y: 7.0 - back.height / 2; scale: 1; }
        },
        State {
            name: "pressed"
            PropertyChanges { target: front; x: 4.6 - front.width / 2; y: 8.2 - front.height / 2; scale: 1.10; }
            PropertyChanges { target: back; x: 6.6 - back.width / 2; y: 7.4 - back.height / 2; scale: 1.35; }
        },
        State {
            name: "open"
            PropertyChanges { target: front; x: 1.4 - front.width / 2; y: 10.9 - front.height / 2; scale: 0.88; }
            PropertyChanges { target: back; x: 11.4 - back.width / 2; y: 5.6 - back.height / 2; scale: 0.941; }
        }
    ]

    transitions: [
        Transition {
            from: "off"; to: "pressed"
            NumberAnimation { properties: "x,y,scale"; duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.167, 0.167, 0, 1, 1, 1] }
        },
        Transition {
            from: "pressed"; to: "open"
            NumberAnimation { properties: "x,y,scale"; duration: 317; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.35, 0, 0, 1, 1, 1] }
        },
        Transition {
            from: "pressed"; to: "off"
            NumberAnimation { properties: "x,y,scale"; duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.167, 0.167, 0.45, 1, 1, 1] }
        },
        Transition {
            from: "open"; to: "off"
            NumberAnimation { properties: "x,y,scale"; duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.167, 0.167, 0.45, 1, 1, 1] }
        }
    ]
}
