/*
    SPDX-FileCopyrightText: 2026 eliotbyte <eliotbyte@proton.me>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls

import org.kde.kirigami as Kirigami
import org.aeroshell.style

import "code/DesktopMenuStyle.js" as MenuStyle

// One row of the desktop's own menu (T06), drawn as Windows draws its menu
// rows: one line of text, no shortcut, a check mark in a gutter for the items
// that are on, the arrow of a submenu at the right, the selection under the
// pointer or the keyboard's current row. Only "Display settings" and
// "Personalize" carry an icon in Windows 7 and 10; XP has none at all.
MenuItem {
    id: item

    // Windows ticks the item that is on; every row of such a list keeps the
    // gutter, so that the labels stand in one column.
    property bool hasCheckMark: false
    property bool checkMark: false
    /// The row's icon, or "" for none: the "Display settings" and
    /// "Personalize" rows alone have one, and only in 7, 10 and 11.
    property string iconName: ""
    /// Windows' bold row: the action a double click performs (MENU-002).
    property bool boldText: false
    /// The submenu this row opens, a DesktopSubmenu of ours (T77), or null.
    /// It is not the row's Qt `subMenu`: that one's window is placed by the
    /// compositor, which cuts a long submenu near the screen's bottom.
    property var submenuWindow: null
    /// The menu this row sits in, so that its hover can open and shut the
    /// menu's submenus.
    property var menuWindow: null

    implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.2)

    // Qt Quick Controls' own submenu indicator is the widget style's arrow
    // image (the XP icon theme's green "go-next"), and the style also draws its
    // own arrow for a submenu row; Windows draws a thin chevron, so the row
    // draws it itself below and both are switched off.
    indicator: Item {}
    arrow: Item {}

    contentItem: Item {
        implicitWidth: row.implicitWidth + 18
        implicitHeight: item.implicitHeight

        Row {
            id: row

            anchors.verticalCenter: parent.verticalCenter
            x: 3
            spacing: 0

            Item {
                width: item.hasCheckMark ? 18 : 0
                height: 1

                Text {
                    anchors.centerIn: parent
                    text: item.checkMark ? "✓" : ""
                    color: label.color
                }
            }

            Kirigami.Icon {
                visible: item.iconName !== ""
                width: visible ? 16 : 0
                height: 16
                anchors.verticalCenter: parent.verticalCenter

                source: item.iconName
                // Windows keeps the icon coloured when the row is greyed out.
                opacity: item.enabled ? 1 : 0.5
            }

            Item {
                width: item.iconName !== "" ? 4 : 0
                height: 1
            }

            Text {
                id: label

                anchors.verticalCenter: parent.verticalCenter
                text: item.text
                font.bold: item.boldText
                color: !item.enabled ? MenuStyle.disabled(Style.family, Style.dark)
                     : item.highlighted ? MenuStyle.selectedText(Style.family, Style.dark)
                     : MenuStyle.text(Style.family, Style.dark)
            }
        }

        Text {
            anchors {
                right: parent.right
                rightMargin: 5
                verticalCenter: parent.verticalCenter
            }

            visible: (item.subMenu !== null && item.subMenu !== undefined)
                     || item.submenuWindow !== null
            text: MenuStyle.submenuArrow(Style.family)
            font.pixelSize: Math.round(item.implicitHeight * 0.7)
            color: label.color
        }
    }

    background: Rectangle {
        // The gutter and the arrow stay part of the selection, as in Windows:
        // the whole row lights up, edge to edge.
        color: item.highlighted ? MenuStyle.selected(Style.family, Style.dark) : "transparent"
    }

    // A row whose submenu is ours (T77): Windows opens it when the row under
    // the pointer, and takes down the one another row had opened. Moving the
    // pointer off the row and into the submenu leaves it open.
    onHoveredChanged: {
        if (!item.hovered || !item.menuWindow) {
            return;
        }
        if (item.submenuWindow) {
            item.menuWindow.showSubmenuOf(item);
        } else {
            item.menuWindow.hideSubmenus();
        }
    }

    // Right and Enter open a submenu row from the keyboard; the rows of our
    // submenus are walked by the menu of their own window.
    Keys.onRightPressed: event => {
        if (item.submenuWindow && item.menuWindow) {
            item.menuWindow.showSubmenuOf(item);
        }
        if (item.submenuWindow) {
            event.accepted = true;
        }
    }

    Keys.onReturnPressed: event => {
        if (item.submenuWindow && item.menuWindow) {
            item.menuWindow.showSubmenuOf(item);
            event.accepted = true;
        }
    }

    Keys.onEnterPressed: event => {
        if (item.submenuWindow && item.menuWindow) {
            item.menuWindow.showSubmenuOf(item);
            event.accepted = true;
        }
    }

    // The row's own pointer for a submenu row: a click on it must open the
    // submenu and leave the menu open, and Qt closes a whole menu whose row
    // has no subMenu of its own when that row is triggered.
    MouseArea {
        id: pointer

        anchors.fill: parent
        z: 1
        visible: item.submenuWindow !== null
        acceptedButtons: Qt.LeftButton
        hoverEnabled: true

        onContainsMouseChanged: item.highlighted = containsMouse
        onEntered: if (item.menuWindow) item.menuWindow.showSubmenuOf(item)
        onPressed: if (item.menuWindow) item.menuWindow.showSubmenuOf(item)
    }
}
