/*
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

// The task button of Windows 10 and 11: no bitmaps, a translucent plate and
// a running indicator. Measured on the reference VMs (research/vm/win10,
// win11, scene explorer, 100 %):
//  10 - the button fills the 48 px cell and the 40 px panel; a running program
//       has a 2 px bar #76b9ed at the bottom, inset a little; the active one a
//       plate of white ~15 % and the bar the full width; hover white ~10 %.
//  11 - a 40x40 plate, 4 px radius, centred in the 48 px panel; running: a
//       grey 6x3 pill under the icon; active: plate #f7f7f7 with a 1 px border
//       #e5e5e5 and a 16x3 accent pill #0f7fd6; hover: the plate without the
//       border. The dark mode of 11 uses white plates at low opacity.
Item {
    id: button

    property string family: "10"
    property bool dark: false
    property bool launcher: false
    property bool active: false
    property bool hovered: false
    property bool pressed: false
    property bool attention: false
    property bool group: false

    readonly property bool eleven: family === "11"
    readonly property bool running: !launcher
    readonly property color accent: eleven ? (dark ? "#4cc2ff" : "#0f7fd6") : "#76b9ed"
    readonly property color attentionColour: "#f7a300"

    // 10: the whole cell; 11: a 40x40 plate in the middle.
    Rectangle {
        id: plate
        anchors.centerIn: parent
        width: button.eleven ? Math.min(parent.width - 4, 40) : parent.width
        height: button.eleven ? Math.min(parent.height - 8, 40) : parent.height
        radius: button.eleven ? 4 : 0
        color: {
            if (button.attention && !button.eleven) {
                return Qt.rgba(0.97, 0.64, 0, 0.55);
            }
            if (button.eleven) {
                if (button.active) {
                    return button.dark ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(1, 1, 1, 0.7);
                }
                if (button.hovered || button.pressed) {
                    return button.dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.5);
                }
                return "transparent";
            }
            if (button.pressed) {
                return Qt.rgba(1, 1, 1, 0.08);
            }
            if (button.active) {
                return button.hovered ? Qt.rgba(1, 1, 1, 0.21) : Qt.rgba(1, 1, 1, 0.15);
            }
            return button.hovered ? Qt.rgba(1, 1, 1, 0.1) : "transparent";
        }
        border.width: button.eleven && button.active ? 1 : 0
        border.color: button.dark ? Qt.rgba(1, 1, 1, 0.06) : "#e5e5e5"
    }

    // 10: the bar along the bottom edge of the cell.
    Rectangle {
        visible: !button.eleven && button.running
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: button.active || button.hovered ? parent.width : parent.width - 8
        height: 2
        color: button.attention ? button.attentionColour : button.accent
    }
    // 10: a second program window - the plate's right edge is doubled.
    Rectangle {
        visible: !button.eleven && button.group
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2
        width: 2
        color: Qt.rgba(1, 1, 1, button.active ? 0.25 : 0.12)
    }

    // 11: the pill under the icon.
    Rectangle {
        visible: button.eleven && button.running
        anchors.horizontalCenter: plate.horizontalCenter
        anchors.bottom: plate.bottom
        anchors.bottomMargin: 1
        width: button.active ? 16 : 6
        height: 3
        radius: 1.5
        color: button.attention ? button.attentionColour
             : button.active ? button.accent
             : (button.dark ? "#9e9e9e" : "#858585")
        Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
    }
}
