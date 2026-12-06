// SPDX-License-Identifier: GPL-2.0-or-later

// The little picture beside the Start menu layout's list (ST-016, T28): a
// scheme of the menu that layout makes - the classic single column, two
// columns, the 7 dash, 10's strip with its tiles, 11's grid of pinned items -
// not a photograph of any Windows.
// It is drawn in the style's own menu colours, so it follows the style (and a
// change of the colour inputs) as the menu does.
import QtQuick

import org.aeroshell.style

Item {
    id: preview

    // "auto", "classic", "xp", "seven", "ten", "eleven"; "auto" draws the
    // style's own.
    property string layout: "auto"
    readonly property string shape: layout === "auto"
        ? (Style.family === "xp" ? "xp" : Style.family === "7" ? "seven"
           : Style.family === "11" ? "eleven" : "ten")
        : layout

    readonly property color face: Style.colours["start.menu.background"]
    readonly property color line: Style.colours["start.menu.separator"]
    readonly property color text: Style.colours["start.menu.text"]
    readonly property color accent: Style.colours["start.menu.highlight"]
    // The dropdown's own frame, as the sheet's controls have it.
    readonly property color frame: Qt.rgba(0, 0, 0, 0.35)

    implicitWidth: 84
    implicitHeight: 56

    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border { width: 1; color: preview.frame }
    }

    // The window of the menu, and inside it one small block per part of the
    // layout, all of them in the menu's colours.
    Rectangle {
        id: window
        anchors.fill: parent
        anchors.margins: 3
        color: preview.face
        border { width: 1; color: preview.line }
    }

    // A row of the menu: a short line of "text".
    component Line: Rectangle {
        height: 4
        radius: 1
        color: preview.text
        opacity: 0.55
    }

    // Classic: one narrow column with the band down its left side and the
    // arrows of the rows that open a cascade.
    Item {
        anchors.fill: parent
        anchors.margins: 4
        visible: preview.shape === "classic"

        Rectangle {
            id: classicBand
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
            width: 6
            color: preview.accent
            opacity: 0.5
        }
        Column {
            anchors { left: classicBand.right; right: parent.right; top: parent.top; bottom: parent.bottom
                      leftMargin: 3; topMargin: 1 }
            spacing: 4
            Repeater {
                model: 5
                delegate: Item {
                    required property int index
                    width: parent.width
                    height: 4
                    Rectangle {
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                        width: parent.width - (index < 3 ? 8 : 0)
                        height: 4
                        radius: 1
                        color: preview.text
                        opacity: 0.55
                    }
                    // The rows that open a menu ("Programs", "Documents",
                    // "Settings") carry the small arrow on their right.
                    Rectangle {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        width: 3
                        height: 3
                        rotation: 45
                        color: preview.text
                        opacity: 0.55
                        visible: index < 3
                    }
                }
            }
        }
    }

    // XP: the header over two columns, places on the right, the footer below.
    Item {
        anchors.fill: parent
        anchors.margins: 4
        visible: preview.shape === "xp"

        Rectangle {
            id: xpHeader
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 10
            color: preview.accent
        }
        Rectangle {
            id: xpFooter
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 6
            color: preview.accent
        }
        Column {
            anchors { left: parent.left; top: xpHeader.bottom; bottom: xpFooter.top; margins: 3 }
            width: parent.width * 0.55
            spacing: 3
            Line { width: parent.width }
            Line { width: parent.width }
            Line { width: parent.width * 0.7 }
        }
        Rectangle {
            anchors { left: parent.left; leftMargin: parent.width * 0.58; right: parent.right
                      top: xpHeader.bottom; bottom: xpFooter.top; margins: 3 }
            color: preview.accent
            opacity: 0.35
        }
    }

    // 7: programmes on the left, places on the right, the search field below.
    Item {
        anchors.fill: parent
        anchors.margins: 4
        visible: preview.shape === "seven"

        Rectangle {
            id: sevenSearch
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 8
            color: preview.face
            border { width: 1; color: preview.line }
        }
        Column {
            anchors { left: parent.left; right: parent.left; top: parent.top; bottom: sevenSearch.top; margins: 3 }
            width: parent.width * 0.58
            spacing: 3
            Line { width: parent.width }
            Line { width: parent.width }
            Line { width: parent.width }
        }
        Column {
            anchors { left: parent.left; leftMargin: parent.width * 0.63; right: parent.right
                      top: parent.top; bottom: sevenSearch.top; margins: 3 }
            spacing: 3
            Line { width: parent.width }
            Line { width: parent.width * 0.8 }
            Line { width: parent.width }
        }
    }

    // 10: the strip of places, the list of applications, the tiles beside it.
    Item {
        anchors.fill: parent
        anchors.margins: 4
        visible: preview.shape === "ten"

        Rectangle {
            id: tenStrip
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
            width: 10
            color: preview.accent
            opacity: 0.5
        }
        Column {
            anchors { left: tenStrip.right; right: tenTiles.left; top: parent.top; bottom: parent.bottom; margins: 3 }
            spacing: 3
            Line { width: parent.width }
            Line { width: parent.width }
            Line { width: parent.width * 0.8 }
        }
        Grid {
            id: tenTiles
            anchors { right: parent.right; top: parent.top }
            width: parent.width * 0.32
            columns: 2
            spacing: 3
            Repeater {
                model: 4
                Rectangle { width: (tenTiles.width - tenTiles.spacing) / 2; height: width; color: preview.accent }
            }
        }
    }

    // 11: the search pill, the grid of pinned items, the rows of recently used.
    Item {
        anchors.fill: parent
        anchors.margins: 4
        visible: preview.shape === "eleven"

        Rectangle {
            id: elevenSearch
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 6
            radius: 3
            color: preview.face
            border { width: 1; color: preview.line }
        }
        Grid {
            id: elevenGrid
            anchors { left: parent.left; right: parent.right; top: elevenSearch.bottom; topMargin: 6 }
            columns: 4
            spacing: 4
            Repeater {
                model: 8
                Rectangle {
                    width: (elevenGrid.width - 3 * elevenGrid.spacing) / 4
                    height: 9
                    color: preview.accent
                    opacity: 0.35
                }
            }
        }
        Column {
            anchors { left: parent.left; right: parent.right; top: elevenGrid.bottom; topMargin: 8 }
            spacing: 4
            Line { width: parent.width * 0.65 }
            Line { width: parent.width * 0.8 }
        }
    }
}
