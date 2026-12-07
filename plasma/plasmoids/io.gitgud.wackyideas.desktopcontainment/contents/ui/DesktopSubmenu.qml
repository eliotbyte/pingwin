/*
    SPDX-FileCopyrightText: 2026 eliotbyte <eliotbyte@proton.me>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls

import org.aeroshell.style

import "code/DesktopMenuStyle.js" as MenuStyle

// A menu of ours, drawn Windows' way (T06): the desktop's own menu is one, and
// so is every submenu of it - one face, one border, the rows of
// DesktopMenuItem.qml. (A separate component rather than an inline one: an
// inline component's items cannot see the ids of the file they sit in, and the
// submenus act on the desktop menu's view.)
Menu {
    padding: 2

    // A submenu is a Menu added inside its parent (Qt 6.8's MenuItem has a
    // read-only subMenu), and Qt builds the row for it from this delegate - so
    // it has to be the same row as every other one.
    delegate: DesktopMenuItem {}

    background: Rectangle {
        color: MenuStyle.background(Style.family, Style.dark)
        border.width: 1
        border.color: MenuStyle.border(Style.family, Style.dark)
    }
}
