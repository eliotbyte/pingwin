// SPDX-License-Identifier: GPL-2.0-or-later

// The Windows 10 and 11 face of "Taskbar settings" (T13): the page Windows put
// in Settings — a large heading, then a row per setting: its name, a line of
// explanation, and the switch with "Вкл." / "Откл." under it, as Windows has
// them; drop-down lists for the things with more than two values. There is no
// OK: every change is written at once (the dialog's apply()), and the window
// has only its title bar's close button. The settings live in
// TaskbarSettingsDialog.qml.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.aeroshell.style

Item {
    id: view

    // The dialog with the settings; set by its Loader.
    property var dialog

    // Windows' settings page: white with black text (dark in a dark style),
    // the accent of the style's colour inputs for the switches. Written out
    // here instead of taken from Kirigami's theme: that follows the Plasma
    // theme, and 10's theme background is the taskbar's blue — the page came
    // out blue with blue labels.
    readonly property bool styleDark: Style.dark
    readonly property color faceColour: styleDark ? "#202020" : "#ffffff"
    readonly property color textColour: styleDark ? "#f0efe8" : "#000000"
    readonly property color mutedColour: styleDark ? "#a0a0a0" : "#5f5f5f"
    readonly property color linkColour: styleDark ? "#4cc2ff" : "#0066cc"
    readonly property color accentColour: styleDark ? "#4cc2ff" : "#0078d7"

    readonly property bool eleven: Style.family === "11"

    implicitWidth: Kirigami.Units.gridUnit * 34
    implicitHeight: column.implicitHeight + Kirigami.Units.gridUnit * 2

    // One setting of Windows' page. Windows 10 puts the switch and its "Вкл." /
    // "Откл." under the name, flush left; 11 puts them at the row's right end,
    // the word left of the switch. Both are here, one of them hidden.
    component Toggle: ColumnLayout {
        id: toggle

        property alias text: label.text
        property alias description: explanation.text
        property bool checked: false
        signal toggled()

        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Text {
            id: label
            Layout.fillWidth: true
            color: view.textColour
            elide: Text.ElideRight
        }
        Text {
            id: explanation
            Layout.fillWidth: true
            visible: text.length > 0
            color: view.mutedColour
            font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * 0.85
            wrapMode: Text.WordWrap
        }
        RowLayout {
            spacing: Kirigami.Units.smallSpacing
            // 11 keeps the switch at the row's right end; 10 has it flush left.
            Layout.alignment: view.eleven ? Qt.AlignRight : Qt.AlignLeft

            WindowsSwitch {
                checked: toggle.checked
                onToggled: {
                    toggle.checked = checked;
                    toggle.toggled();
                }
            }
            Text {
                text: toggle.checked ? i18nc("Switch on, as Windows 10 writes it", "On")
                                     : i18nc("Switch off, as Windows 10 writes it", "Off")
                color: view.textColour
            }
        }
    }

    ColumnLayout {
        id: column
        width: view.width - Kirigami.Units.gridUnit * 2
        x: Kirigami.Units.gridUnit
        y: Kirigami.Units.gridUnit
        spacing: Kirigami.Units.gridUnit * 0.6

        // Windows 10's page heading, in its 28 px semibold face.
        Text {
            Layout.fillWidth: true
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            text: i18n("Taskbar")
            color: view.textColour
            font.pixelSize: 26
            font.weight: Font.DemiBold
        }

        Toggle {
            text: i18nc("Check box of the taskbar properties", "Lock the taskbar")
            description: i18n("Prevents moving or resizing the taskbar.")
            checked: view.dialog.locked
            onToggled: {
                view.dialog.locked = checked;
                view.dialog.apply();
            }
        }

        Toggle {
            text: i18n("Automatically hide the taskbar in desktop mode")
            description: i18n("The taskbar comes out when the pointer reaches the screen's edge.")
            checked: view.dialog.autohide
            onToggled: {
                view.dialog.autohide = checked;
                view.dialog.apply();
            }
        }

        Toggle {
            text: i18n("Use small taskbar buttons")
            description: i18n("Makes the taskbar lower and the buttons smaller.")
            checked: view.dialog.smallButtons
            onToggled: {
                view.dialog.smallButtons = checked;
                view.dialog.apply();
            }
        }

        // ---- the notification area, with its link to the icons' own window ----
        Toggle {
            text: i18n("Hide inactive icons")
            description: i18n("Select which icons appear in the notification area.")
            checked: view.dialog.hideInactive
            onToggled: {
                view.dialog.hideInactive = checked;
                view.dialog.apply();
            }
        }

        // Windows 10 has this as a link under the switch.
        Text {
            Layout.fillWidth: true
            Layout.leftMargin: 0
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            text: i18n("Select which icons appear on the taskbar")
            color: view.linkColour
            font.underline: true
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: view.dialog.customizeNotifications()
            }
        }

        Toggle {
            text: i18n("Show the Show Desktop button")
            description: i18n("The strip at the right end of the taskbar: a click shows the desktop.")
            checked: view.dialog.showDesktopButton
            onToggled: {
                view.dialog.showDesktopButton = checked;
                view.dialog.apply();
            }
        }

        // ---- drop-down lists ----
        Text {
            Layout.topMargin: Kirigami.Units.smallSpacing
            text: i18n("Taskbar location on screen")
            color: view.textColour
        }
        QQC2.ComboBox {
            id: locationBox
            Layout.fillWidth: true
            model: [i18n("Bottom"), i18n("Left"), i18n("Right"), i18n("Top")]
            currentIndex: {
                switch (view.dialog.panelLocation) {
                case PlasmaCore.Types.TopEdge:
                    return 3;
                case PlasmaCore.Types.LeftEdge:
                    return 1;
                case PlasmaCore.Types.RightEdge:
                    return 2;
                default:
                    return 0;
                }
            }
            onActivated: (index) => {
                view.dialog.panelLocation = [
                    PlasmaCore.Types.BottomEdge,
                    PlasmaCore.Types.LeftEdge,
                    PlasmaCore.Types.RightEdge,
                    PlasmaCore.Types.TopEdge][index];
                view.dialog.apply();
            }
        }

        Text {
            Layout.topMargin: Kirigami.Units.smallSpacing
            text: i18n("Align taskbar to the left or centre")
            color: view.textColour
        }
        QQC2.ComboBox {
            id: alignBox
            Layout.fillWidth: true
            model: [i18n("Left"), i18n("Centre")]
            currentIndex: view.dialog.startCentred ? 1 : 0
            onActivated: (index) => {
                view.dialog.startCentred = index === 1;
                view.dialog.apply();
            }
        }

        Text {
            Layout.topMargin: Kirigami.Units.smallSpacing
            text: i18n("Combine taskbar buttons")
            color: view.textColour
        }
        QQC2.ComboBox {
            id: combineBox
            Layout.fillWidth: true
            model: [i18n("Always, hide labels"), i18n("Always"), i18n("Never")]
            currentIndex: !view.dialog.grouping ? 2 : (view.dialog.labels ? 1 : 0)
            onActivated: (index) => {
                view.dialog.grouping = index !== 2;
                view.dialog.labels = index !== 0;
                view.dialog.apply();
            }
        }
    }

    // ---- the switch of Windows 10: a 40x20 track, a knob that slides ----
    component WindowsSwitch: Item {
        id: control

        property bool checked: false
        signal toggled()

        implicitWidth: 40
        implicitHeight: 20

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: control.checked ? view.accentColour
                                   : (view.styleDark ? "#8a8a8a" : "#ffffff")
            border.width: control.checked ? 0 : 1
            border.color: view.mutedColour
        }
        Rectangle {
            width: 12
            height: 12
            radius: 6
            y: 4
            x: control.checked ? parent.width - width - 4 : 4
            color: control.checked ? view.faceColour : "#000000"
            opacity: control.checked ? 1 : 0.55

            Behavior on x { NumberAnimation { duration: 100 } }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                control.checked = !control.checked;
                control.toggled();
            }
        }
    }
}
