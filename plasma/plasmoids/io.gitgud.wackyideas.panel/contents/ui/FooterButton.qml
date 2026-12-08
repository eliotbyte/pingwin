// SPDX-License-Identifier: GPL-2.0-or-later

// One round button of the quick settings' footer (the gear and the pencil of
// Windows 11): an icon that takes the hover colour and shows its name.
import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

Item {
    id: button

    property string icon: ""
    property string tooltip: ""
    property color textColor: "#000000"
    property int size: 32

    signal clicked()

    implicitWidth: size
    implicitHeight: size

    Rectangle {
        anchors.fill: parent
        radius: 4
        color: Qt.rgba(button.textColor.r, button.textColor.g, button.textColor.b, 0.06)
        opacity: mouse.containsMouse ? 1 : 0
    }
    Kirigami.Icon {
        anchors.centerIn: parent
        width: 16
        height: 16
        source: button.icon
        color: button.textColor
        opacity: 0.85
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: button.clicked()
    }
    PlasmaCore.ToolTipArea {
        anchors.fill: parent
        mainText: button.tooltip
    }
}
