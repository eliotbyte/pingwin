// SPDX-License-Identifier: GPL-2.0-or-later

// One row of the classic Start menu or of one of its cascades (ST-016, T29):
// an icon, a label and, for a row that opens another menu, a small arrow on
// the right. The colours come from the window that draws it (the style's
// start.menu.* tokens), so the row itself knows no colour of a style.
pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: row

    required property color textColour
    required property color highlightColour
    required property color highlightTextColour

    property string text: ""
    property string icon: ""
    // The row opens a menu: Windows' small arrow on its right end.
    property bool arrow: false
    property bool highlighted: false
    property int rowHeight: 22
    property int iconSize: 16
    property font font: Kirigami.Theme.defaultFont

    signal activated()
    signal hovered()
    // Windows' right click on a program of the menu (T54): the row does not
    // know what it is, so the menu that holds it gets the click and the place.
    signal rightClicked(var mouse)
    // The pointer rested on the row for a while: open its menu, as Windows'
    // Start menu does after about 400 ms.
    signal hoverOpened()

    implicitHeight: rowHeight

    Rectangle {
        anchors.fill: parent
        color: row.highlighted ? row.highlightColour : "transparent"
    }

    Kirigami.Icon {
        id: iconItem
        anchors { left: parent.left; leftMargin: 4; verticalCenter: parent.verticalCenter }
        width: row.iconSize
        height: row.iconSize
        source: row.icon
        visible: row.icon.length > 0
    }

    Text {
        anchors {
            left: iconItem.visible ? iconItem.right : parent.left
            leftMargin: iconItem.visible ? 6 : 8
            right: arrowItem.left
            rightMargin: 4
            verticalCenter: parent.verticalCenter
        }
        text: row.text
        elide: Text.ElideRight
        color: row.highlighted ? row.highlightTextColour : row.textColour
        font: row.font
    }

    Text {
        id: arrowItem
        anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
        visible: row.arrow
        text: "▶"
        color: row.highlighted ? row.highlightTextColour : row.textColour
        font.family: row.font.family
        font.pixelSize: Math.max(8, row.font.pixelSize - 3)
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: (event) => {
            if (event.button === Qt.RightButton) {
                row.rightClicked(event);
            } else {
                row.activated();
            }
        }
        onEntered: {
            row.hovered();
            hoverTimer.restart();
        }
        onExited: hoverTimer.stop()
    }

    Timer {
        id: hoverTimer
        interval: 400
        onTriggered: row.hoverOpened()
    }
}
