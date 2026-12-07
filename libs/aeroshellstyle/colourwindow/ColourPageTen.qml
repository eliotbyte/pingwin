// SPDX-License-Identifier: LGPL-2.1-or-later

// The Windows 10 and 11 face of the colour window (T32, COL-007): the settings
// page "Personalization > Colors". The heading, the preview, "Choose your
// accent color" with Windows' 48 samples, "Custom color", "Transparency
// effects" and the box "Show accent color on the following surfaces", as the
// Windows page has them. Every change is written at once and the page has no
// OK, as in Windows 10 and 11; the window's title bar closes it.
//
// The mode (light / dark) of the page is not here: 10 and 11 have no dark
// package yet (T19, T20), and Windows' "Choose your default app mode" row would
// have nothing to switch to.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Layouts
import QtQuick.Window

import org.aeroshell.style

Item {
    id: view

    // The window; set by its Loader.
    property var dialog

    readonly property bool eleven: Style.family === "11"
    readonly property bool styleDark: Style.dark
    // A settings page is white with black text in every light style (Windows'
    // Settings does not take the shell's taskbar colour); dark in a dark one.
    readonly property color faceColour: styleDark ? "#202020" : "#ffffff"
    readonly property color textColour: styleDark ? "#f0efe8" : "#000000"
    readonly property color mutedColour: styleDark ? "#a0a0a0" : "#5f5f5f"
    readonly property color borderColour: styleDark ? "#3a3a3a" : "#e5e5e5"
    readonly property color accentColour: Style.colours["start.tile"]

    implicitWidth: 560
    implicitHeight: Math.min(column.implicitHeight + 32, 720)

    function sync() {
        autoBox.checked = false;
    }

    ColumnLayout {
        id: column
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        Text {
            text: i18n("Personalization › Colors")
            color: view.mutedColour
            font.pixelSize: 12
        }
        Text {
            text: i18n("Colors")
            color: view.textColour
            font.pixelSize: 26
        }

        // ---- the preview: Windows shows the desktop picture with the accent
        // on the window frame, Start and the taskbar ----
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 150
            color: Style.colours["start.background"]
            border.color: view.borderColour
            border.width: 1

            // A window of the style.
            Rectangle {
                x: 18
                y: 18
                width: parent.width * 0.5
                height: parent.height - 36
                color: view.faceColour
                border.color: view.accentColour
                border.width: 1
                Rectangle {
                    width: parent.width
                    height: 20
                    color: view.accentColour
                }
                Column {
                    // A width of its own: children that took the column's
                    // width made Column re-polish itself in a loop.
                    width: 240
                    anchors.top: parent.top
                    anchors.topMargin: 28
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    spacing: 4
                    Repeater {
                        model: 4
                        Rectangle {
                            width: parent.width * (0.9 - index * 0.12)
                            height: 4
                            color: view.mutedColour
                            opacity: 0.6
                        }
                    }
                }
            }
            // A dialog next to it: "Sample text", as Windows draws it.
            Rectangle {
                x: parent.width * 0.58
                y: 40
                width: parent.width * 0.3
                height: parent.height * 0.35
                color: view.faceColour
                border.color: view.accentColour
                Text {
                    anchors.centerIn: parent
                    text: i18n("Sample text")
                    color: view.textColour
                    font.pixelSize: 11
                }
            }
            // The taskbar in the accent, when the accent is shown there.
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 26
                color: Colour.accentOnStart ? view.accentColour : (view.styleDark ? "#1f1f1f" : "#202020")
            }
        }

        Text {
            text: i18n("Choose your accent color")
            color: view.textColour
            font.pixelSize: 14
        }
        QQC2.CheckBox {
            id: autoBox
            text: i18n("Automatically pick an accent color from my background")
            palette.windowText: view.textColour
            onToggled: {
                if (checked) {
                    Colour.setAccentFromWallpaper();
                }
            }
        }

        Text {
            text: i18n("Windows colors")
            color: view.textColour
            font.pixelSize: 12
        }
        Grid {
            columns: 8
            spacing: 2
            Repeater {
                model: Colour.samplesTen
                delegate: Rectangle {
                    required property string modelData
                    width: 40
                    height: 24
                    color: modelData
                    border.width: Qt.colorEqual(Colour.accent, modelData) ? 2 : 0
                    border.color: view.textColour
                    MouseArea {
                        anchors.fill: parent
                        onClicked: Colour.setAccentColour(modelData)
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Rectangle {
                width: 40
                height: 24
                color: view.faceColour
                border.color: view.borderColour
                border.width: 1
                Text {
                    anchors.centerIn: parent
                    text: "+"
                    color: view.mutedColour
                    font.pixelSize: 16
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: colourDialog.open()
                }
            }
            Text {
                text: i18nc("Windows 10's and 11's extra accent colour", "Custom color")
                color: view.textColour
                font.pixelSize: 12
            }
        }

        // ---- Windows' row "Transparency effects": a switch with On / Off ----
        RowLayout {
            Layout.fillWidth: true
            Column {
                Text {
                    text: i18n("Transparency effects")
                    color: view.textColour
                    font.pixelSize: 14
                }
                Text {
                    text: i18n("Make windows and surfaces slightly transparent.")
                    color: view.mutedColour
                    font.pixelSize: 11
                }
            }
            Item { Layout.fillWidth: true }
            Row {
                spacing: 8
                QQC2.Switch {
                    checked: Colour.transparency
                    onToggled: Colour.setTransparency(checked)
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Colour.transparency ? i18n("On") : i18n("Off")
                    color: view.textColour
                    font.pixelSize: 12
                }
            }
        }

        Text {
            text: i18n("Show accent color on the following surfaces")
            color: view.textColour
            font.pixelSize: 14
        }
        QQC2.CheckBox {
            text: i18n("Start, taskbar, and action center")
            checked: Colour.accentOnStart
            palette.windowText: view.textColour
            onToggled: Colour.setAccentOnStart(checked)
        }

        Item { Layout.fillHeight: true }

        Text {
            visible: Colour.error
            Layout.fillWidth: true
            text: Colour.errorText
            color: "#b00020"
            font.pixelSize: 11
            wrapMode: Text.Wrap
        }
    }

    ColorDialog {
        id: colourDialog
        title: i18nc("Windows 10's and 11's extra accent colour", "Custom color")
        onAccepted: Colour.setAccentColour(selectedColor.toString())
    }
}
