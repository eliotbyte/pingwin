/*
 *    SPDX-FileCopyrightText: 2026 eliotbyte <eliotbyte@proton.me>
 *
 *    SPDX-License-Identifier: GPL-2.0-or-later
 */

import QtQuick

import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.aeroshell.style

/*
 * One line of the Start button's right click menu: a Windows menu row, with the
 * flat highlight of a menu item and no icon (Windows has none there either).
 * Plasma's own MenuItem is not used: outside a Menu it has no height of its own,
 * and a QML Menu cannot leave the panel window (see StartMenu.qml).
 *
 * `separator: true` makes it the thin line between groups of items.
 */
Item {
    id: row

    property string text: ""
    property bool separator: false
    // The row the keyboard is on (StartMenu.qml): Windows highlights the row
    // the arrows moved to, and Enter opens it.
    property bool current: false

    // The colours of the jump list (TasksMenu.qml), from the style: a light
    // menu with black text in the light styles, and in a dark one (XP's night
    // mode) the panel's dark menu with its separator grey and blue highlight.
    property color textColor: Style.colours["start.menu.text"]
    property color separatorColor: Style.colours["start.menu.separator"]
    property color highlightColor: Style.colours["start.menu.highlight"]
    signal clicked

    implicitWidth: label.implicitWidth + Kirigami.Units.largeSpacing * 2
    implicitHeight: separator ? Math.round(Kirigami.Units.smallSpacing * 1.5)
                              : Math.round(Kirigami.Units.gridUnit * 1.6)

    Rectangle {
        visible: row.separator
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Kirigami.Units.smallSpacing
        anchors.rightMargin: Kirigami.Units.smallSpacing
        height: 1
        color: row.separatorColor
    }

    // The colours of the jump list (TasksMenu.qml): a light menu with black
    // text, as Windows' own menus are, whatever the panel behind it. Kirigami's
    // theme colours here are the *panel's* (white text in the 7 style, which was
    // invisible on the white dialog), and the dialog's palette is the app's.
    Rectangle {
        anchors.fill: parent
        visible: !row.separator && (mouse.containsMouse || row.current)
        color: row.highlightColor
    }

    PlasmaComponents3.Label {
        id: label
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.leftMargin: Kirigami.Units.largeSpacing
        anchors.right: parent.right
        anchors.rightMargin: Kirigami.Units.largeSpacing
        visible: !row.separator
        text: row.text
        color: row.textColor
        elide: Text.ElideRight
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: !row.separator
        enabled: !row.separator
        onClicked: row.clicked()
    }
}
