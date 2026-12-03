/*
 *    SPDX-FileCopyrightText: 2026 eliotbyte <eliotbyte@proton.me>
 *
 *    SPDX-License-Identifier: GPL-2.0-or-later
 */

import QtQuick

import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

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
    // Vista/7's menu highlight; the jump list uses the same light palette.
    property color highlightColor: "#cde8ff"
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
        color: "#c8d0da"
        opacity: 0.5
    }

    // The colours of the jump list (TasksMenu.qml): a light menu with black
    // text, as Windows' own menus are, whatever the panel behind it. Kirigami's
    // theme colours here are the *panel's* (white text in the 7 style, which was
    // invisible on the white dialog), and the dialog's palette is the app's.
    Rectangle {
        anchors.fill: parent
        visible: !row.separator && mouse.containsMouse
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
        color: "#000000"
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
