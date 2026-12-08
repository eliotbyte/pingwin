// SPDX-License-Identifier: GPL-2.0-or-later

// One clickable row of the XP Start menu: icon, text, blue highlight.
import QtQuick
import org.kde.kirigami as Kirigami
import org.aeroshell.style

Rectangle {
    id: item

    property var icon: null
    property int iconSize: 16
    property alias text: label.text
    property color textColor: Style.colours["start.xp.text"]
    property bool bold: false
    property bool centered: false
    property string arrow: ""

    signal clicked()
    // Windows' right click on a program of the menu (T54): the row does not
    // know what it is, so the menu that holds it gets the click and the place.
    signal rightClicked(var mouse)

    implicitWidth: row.implicitWidth + 12
    color: mouse.containsMouse ? Style.colours["start.xp.hover"] : "transparent"

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        x: item.centered ? (parent.width - width) / 2 : 6
        spacing: 6

        Kirigami.Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: item.icon !== null
            width: item.iconSize
            height: item.iconSize
            source: item.icon
        }
        Text {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            color: mouse.containsMouse ? Style.colours["start.xp.hoverText"] : item.textColor
            elide: Text.ElideRight
            width: Math.min(implicitWidth, item.width > 0 && item.implicitWidth !== item.width
                            ? item.width - row.x - (item.icon !== null ? item.iconSize + 6 : 0) - 4 : implicitWidth)
            font { family: "Tahoma"; pixelSize: 11; bold: item.bold }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: item.arrow !== ""
            text: item.arrow
            color: mouse.containsMouse ? Style.colours["start.xp.hoverText"] : Style.colours["start.xp.arrow"]
            font.pixelSize: 11
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: (event) => {
            if (event.button === Qt.RightButton) {
                item.rightClicked(event);
            } else {
                item.clicked();
            }
        }
    }
}
