// SPDX-License-Identifier: GPL-2.0-or-later

// One tile of the quick settings (11) and of the notification centre's quick
// actions (10): an icon, a name, and under it what the service says ("Домашняя",
// "Подключено"). Clicking it flips the switch, the "›" opens its details in the
// same window (QS-002).
//
// The colours come from the window that uses it - the tiles of 10 and 11 are
// drawn in their own style's colours (styles/10.json, 11.json, COL-002).
import QtQuick
import org.kde.kirigami as Kirigami
import org.aeroshell.style

Item {
    id: tile

    property string icon: ""
    property string label: ""
    property string sublabel: ""
    property bool checked: false
    // False for a service the machine has not: the tile is grey and does
    // nothing (QS-001).
    property bool available: true
    property bool showArrow: false
    // 11's cards are rounded, 10's quick actions are flat squares.
    property bool rounded: true

    property color faceColor: "transparent"
    property color faceCheckedColor: "#0078d7"
    property color borderColor: "transparent"
    property color textColor: "#000000"
    property color checkedTextColor: "#ffffff"
    property color mutedColor: "#6d6d6d"
    property int labelFontSize: 11
    property int iconSize: 20

    signal clicked()
    signal details()

    // A tile that is on is drawn in the accent colour - but only when the
    // machine can do the thing at all: an off service stays grey (QS-001).
    readonly property bool lit: checked && available

    implicitHeight: 64

    Rectangle {
        id: face
        anchors.fill: parent
        radius: tile.rounded ? 4 : 0
        color: tile.lit ? tile.faceCheckedColor
             : tileMouse.containsMouse ? Qt.lighter(tile.faceColor, 1.15)
             : tile.faceColor
        border.width: tile.borderColor.a > 0 ? 1 : 0
        border.color: tile.borderColor
        Behavior on color {
            enabled: Style.animations
            ColorAnimation { duration: 100 }
        }
    }

    // Pressing shows: Windows' tiles darken under the pointer's button.
    Rectangle {
        anchors.fill: face
        radius: face.radius
        color: "#ffffff"
        opacity: tile.available && tileMouse.pressed ? 0.12 : 0
    }

    Kirigami.Icon {
        id: iconImage
        x: 12
        y: 10
        width: tile.iconSize
        height: tile.iconSize
        source: tile.icon
        // Windows' symbolic icons are drawn in the tile's own text colour.
        color: tile.lit ? tile.checkedTextColor : tile.textColor
        opacity: tile.available ? 1 : 0.4
    }

    Column {
        x: 12
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        width: parent.width - 24 - (tile.showArrow ? 16 : 0)
        spacing: 1

        Text {
            width: parent.width
            text: tile.label
            color: tile.lit ? tile.checkedTextColor
                 : tile.available ? tile.textColor : tile.mutedColor
            font.pixelSize: tile.labelFontSize
            elide: Text.ElideRight
        }
        Text {
            width: parent.width
            text: tile.sublabel
            visible: text.length > 0
            color: tile.lit ? tile.checkedTextColor : tile.mutedColor
            font.pixelSize: tile.labelFontSize - 1
            elide: Text.ElideRight
        }
    }

    // QS-002's "›": the details of this tile, in the same window.
    Item {
        id: arrowArea
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 24
        visible: tile.showArrow
        Text {
            anchors.centerIn: parent
            text: "›"
            color: tile.lit ? tile.checkedTextColor : tile.textColor
            font.pixelSize: 18
        }
        MouseArea {
            anchors.fill: parent
            onClicked: tile.details()
        }
    }

    MouseArea {
        id: tileMouse
        anchors.fill: parent
        // Under the arrow: it has its own click.
        enabled: tile.available
        hoverEnabled: true
        onClicked: tile.clicked()
    }
}
