/*
    SPDX-FileCopyrightText: 2026 eliotbyte <eliotbyte@proton.me>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls

import org.aeroshell.style

import "code/DesktopMenuStyle.js" as MenuStyle

// The line between the groups of the desktop's own menu (T06).
MenuSeparator {
    contentItem: Item {
        implicitHeight: 7
    }

    background: Item {
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: 4
            width: parent.width - 8
            height: 1
            color: MenuStyle.separator(Style.family, Style.dark)
        }
    }
}
