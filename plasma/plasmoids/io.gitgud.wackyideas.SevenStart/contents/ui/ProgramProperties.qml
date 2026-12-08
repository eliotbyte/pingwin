// SPDX-License-Identifier: GPL-2.0-or-later

// "Свойства" of a program of the Start menu (T54): Windows XP's and 7's item of
// that name opens the properties of the program's shortcut. This system has no
// shortcut file dialog of its own, so the window says what it can say honestly -
// the program's name, its launcher and where the launcher lies - in the colours
// of the style's Start menu, not as a Breeze window on an XP desktop (the same
// choice as the desktop icons' own properties, T52).
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.aeroshell.style

Window {
    id: window

    /// The program's name in the Start menu.
    property string programName: ""
    /// Its launcher, file:///... (empty when the row is not a launcher).
    property string launcherUrl: ""
    /// Its icon.
    property string programIcon: ""

    readonly property color background: Style.colours["start.menu.background"]
    readonly property color textColour: Style.colours["start.menu.text"]
    readonly property color line: Style.colours["start.menu.separator"]

    // The path of the launcher, without the URL's scheme.
    readonly property string launcherPath: launcherUrl.toString().replace(/^file:\/\//, "")

    flags: Qt.Dialog
    title: i18n("Properties")
    width: Kirigami.Units.gridUnit * 22
    height: Kirigami.Units.gridUnit * 11

    x: Math.round(Screen.virtualX + (Screen.width - width) / 2)
    y: Math.round(Screen.virtualY + (Screen.height - height) / 3)
    color: window.background

    Shortcut {
        sequences: ["Escape"]
        onActivated: window.close()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.gridUnit
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.gridUnit

            Kirigami.Icon {
                Layout.preferredWidth: Kirigami.Units.iconSizes.huge
                Layout.preferredHeight: Kirigami.Units.iconSizes.huge
                source: window.programIcon !== "" ? window.programIcon : "application-x-executable"
            }

            ColumnLayout {
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    text: window.programName
                    elide: Text.ElideRight
                    // Qt 6.8 refuses "font: ..." and "font.bold:" on one
                    // object ("Property has already been assigned a value"),
                    // and a failing file takes the whole applet down.
                    font.family: Kirigami.Theme.defaultFont.family
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize
                    font.bold: true
                    color: window.textColour
                }
                Text {
                    text: i18n("Application")
                    font: Kirigami.Theme.defaultFont
                    color: window.textColour
                    opacity: 0.75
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
            color: window.line
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: Kirigami.Units.gridUnit
            rowSpacing: Kirigami.Units.smallSpacing

            Text {
                text: i18n("Location:")
                font: Kirigami.Theme.defaultFont
                color: window.textColour
            }
            Text {
                Layout.fillWidth: true
                text: window.launcherPath !== "" ? window.launcherPath : i18n("Unknown")
                elide: Text.ElideMiddle
                font: Kirigami.Theme.defaultFont
                color: window.textColour
            }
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
