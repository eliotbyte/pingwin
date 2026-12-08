/*
    SPDX-FileCopyrightText: 2026 eliotbyte <eliotbyte@proton.me>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts

import org.kde.kirigami as Kirigami

import org.aeroshell.style

import "code/DesktopMenuStyle.js" as MenuStyle

// "Properties" of the desktop's own icons (T52): Windows' property sheet of
// the Recycle Bin and of the computer, cut down to what this system can honest-
// ly say - the name, the kind, and the one number Windows shows there (the
// bin's size, or the system's name and processor). Drawn in the colours of the
// style's menus, so that it is not a Breeze window in an XP desktop.
Window {
    id: window

    /// "trash" or "computer".
    property string kind: "trash"
    /// The name the icon has on the desktop - the style's own, or the one a
    /// "Rename" gave it.
    property string name: ""
    /// The lines under the name, filled in by DesktopIcons.qml once the system
    /// has answered.
    property string details: ""

    flags: Qt.Dialog
    title: window.kind === "trash" ? i18n("Recycle Bin Properties") : i18n("System Properties")
    width: Kirigami.Units.gridUnit * 22
    height: Kirigami.Units.gridUnit * 12

    x: Math.round((Screen.virtualX + (Screen.width - width) / 2))
    y: Math.round((Screen.virtualY + (Screen.height - height) / 3))

    color: MenuStyle.background(Style.family, Style.dark)

    Shortcut {
        sequences: ["Escape"]
        onActivated: window.close()
    }

    ColumnLayout {
        id: content

        anchors.fill: parent
        anchors.margins: Kirigami.Units.gridUnit

        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.gridUnit

            Kirigami.Icon {
                Layout.preferredWidth: Kirigami.Units.iconSizes.huge
                Layout.preferredHeight: Kirigami.Units.iconSizes.huge
                source: window.kind === "trash" ? "user-trash" : "computer"
            }

            ColumnLayout {
                spacing: 2

                Text {
                    text: window.name !== "" ? window.name
                                             : (window.kind === "trash" ? i18nc("@title Name of the Recycle Bin", "Recycle Bin")
                                                                        : (Style.family === "xp" ? i18nc("@title XP's name for the computer", "My Computer")
                                                                                                 : Style.family === "7" ? i18nc("@title 7's name for the computer", "Computer")
                                                                                                                        : i18nc("@title 10's and 11's name for the computer", "This PC")))
                    font.family: Kirigami.Theme.defaultFont.family
                    font.pixelSize: Kirigami.Theme.defaultFont.pixelSize
                    font.bold: true
                    color: MenuStyle.text(Style.family, Style.dark)
                }

                Text {
                    text: window.kind === "trash" ? i18nc("@info Kind of the Recycle Bin", "System folder")
                                                  : i18nc("@info Kind of the computer", "System")
                    font: Kirigami.Theme.defaultFont
                    color: MenuStyle.text(Style.family, Style.dark)
                }
            }

            Item {
                Layout.fillWidth: true
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            height: 1
            color: MenuStyle.border(Style.family, Style.dark)
        }

        Text {
            Layout.fillWidth: true
            text: window.details
            font: Kirigami.Theme.defaultFont
            color: MenuStyle.text(Style.family, Style.dark)
            wrapMode: Text.Wrap
        }

        Item {
            Layout.fillHeight: true
        }

        RowLayout {
            Layout.fillWidth: true

            Item {
                Layout.fillWidth: true
            }

            Button {
                text: i18nc("@action:button Close the properties window", "OK")
                onClicked: window.close()
            }
        }
    }

    onVisibleChanged: {
        if (!visible) {
            window.destroy();
        }
    }
}
