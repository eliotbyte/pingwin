// SPDX-License-Identifier: GPL-2.0-or-later

// The volume and the brightness of Windows 11's quick settings: an icon, a thin
// track that fills with the accent colour and a round handle. Dragging writes
// the value into the service while the pointer moves, as Windows does.
import QtQuick
import org.kde.kirigami as Kirigami
import org.aeroshell.style

Item {
    id: slider

    property string icon: ""
    property int value: 0
    property bool available: true
    property color textColor: "#000000"
    property color mutedColor: "#5f5f5f"
    property color accentColor: "#0078d7"

    signal moved(int percent)

    readonly property int handleSize: 16
    readonly property color trackColor: Qt.rgba(textColor.r, textColor.g, textColor.b, 0.25)

    implicitHeight: 36

    Kirigami.Icon {
        id: iconImage
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 16
        height: 16
        source: slider.icon
        color: slider.mutedColor
        opacity: slider.available ? 0.9 : 0.35
    }

    Item {
        id: trackArea
        anchors.left: iconImage.right
        anchors.leftMargin: 10
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: slider.handleSize

        Rectangle {
            id: track
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 4
            radius: 2
            color: slider.trackColor
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(track.width * slider.value / 100)
            height: 4
            radius: 2
            color: slider.available ? slider.accentColor : slider.trackColor
        }
        Rectangle {
            x: Math.max(0, Math.min(track.width - slider.handleSize,
                                    Math.round(track.width * slider.value / 100) - slider.handleSize / 2))
            anchors.verticalCenter: parent.verticalCenter
            width: slider.handleSize
            height: slider.handleSize
            radius: slider.handleSize / 2
            color: slider.available ? slider.accentColor : slider.mutedColor
            visible: slider.available
        }

        MouseArea {
            anchors.fill: parent
            anchors.margins: -8
            enabled: slider.available
            preventStealing: true
            function percent(x) {
                return Math.round(Math.max(0, Math.min(1, x / track.width)) * 100);
            }
            onPressed: mouse => slider.moved(percent(mouse.x + anchors.margins))
            onPositionChanged: mouse => {
                if (pressed) {
                    slider.moved(percent(mouse.x + anchors.margins));
                }
            }
        }
    }
}
