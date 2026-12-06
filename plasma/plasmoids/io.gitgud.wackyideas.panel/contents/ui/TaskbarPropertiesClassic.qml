// SPDX-License-Identifier: GPL-2.0-or-later

// The XP and 7 face of "Taskbar and Start Menu Properties" (T13): the property
// sheet Windows had — tabs along the top, the settings in group boxes with
// their names, check boxes in a column, OK / Cancel / Apply at the bottom
// right. The settings themselves and their writing live in
// TaskbarSettingsDialog.qml; this file only shows and changes them.
//
// The controls are Qt Quick Controls drawn by qqc2-desktop-style, which draws
// through the application's QStyle — our aeroshell QStyle in the shell — so
// tabs, check boxes, fields and buttons come out as Luna / Aero ones, as in
// Dolphin and kdialog.
//
// Group titles and check box labels are drawn here rather than by the control:
// the style's QML parts take their text colour from the window's Plasma theme,
// and 7's panel theme (Seven-Black) is dark — white labels on the light page.
// The figures of the sheet are the colour scheme's, the ones a Windows dialog
// has, so they are written out here: XP's cream, 7's grey, black on white, and
// the style's dark colours in dark XP.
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

    readonly property bool seven: Style.family === "7"
    readonly property bool styleDark: Style.dark

    readonly property color faceColour: styleDark ? "#2b2b30"
                                        : (Style.family === "xp" ? "#ece9d8" : "#f0f0f0")
    readonly property color pageColour: styleDark ? "#202226" : "#ffffff"
    readonly property color textColour: styleDark ? "#f0efe8" : "#000000"
    readonly property color disabledTextColour: styleDark ? "#8d8b82" : "#6d6d6d"
    readonly property color borderColour: styleDark ? "#4a4a50" : "#7f9db9"

    // Wide enough for 7's drop-down lists and the long group title without
    // eliding either (a Windows dialog is narrower only because its 9 pt face
    // is; ours is the desktop's, a size larger).
    implicitWidth: Kirigami.Units.gridUnit * 31
    implicitHeight: layout.implicitHeight + Kirigami.Units.gridUnit

    function nextTab() {
        tabs.currentIndex = (tabs.currentIndex + 1) % tabs.count;
    }

    // Windows' group box: its name in the sheet's text colour on the frame.
    component Group: QQC2.GroupBox {
        id: group

        property string name

        Layout.fillWidth: true
        implicitHeight: contentBox.implicitHeight + topPadding + bottomPadding

        label: Text {
            x: 8
            width: parent.width - 16
            text: group.name
            font: Kirigami.Theme.defaultFont
            color: view.textColour
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            color: "transparent"
            border.color: view.borderColour
        }
        default property alias content: contentBox.data
        contentItem: ColumnLayout {
            id: contentBox
            spacing: Kirigami.Units.smallSpacing
        }
    }

    // Windows' check box: the box itself from the QStyle, its label from here.
    component Check: RowLayout {
        id: check

        property alias text: label.text
        property bool checked: false
        signal toggled()

        spacing: Kirigami.Units.smallSpacing

        QQC2.CheckBox {
            id: box
            text: ""
            checked: check.checked
            onToggled: {
                check.checked = checked;
                check.toggled();
            }
        }
        Text {
            id: label
            Layout.fillWidth: true
            color: view.textColour
            font: Kirigami.Theme.defaultFont
            verticalAlignment: Text.AlignVCenter

            // As in Windows, a click on the name is a click on the box.
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: box.toggle()
            }
        }
    }

    ColumnLayout {
        id: layout
        anchors.fill: parent
        anchors.margins: Kirigami.Units.gridUnit * 0.5
        spacing: Kirigami.Units.smallSpacing

        QQC2.TabBar {
            id: tabs
            Layout.fillWidth: true

            QQC2.TabButton { text: i18n("Taskbar") }
            QQC2.TabButton { text: i18n("Start Menu") }
        }

        // The page of the property sheet: white, as XP's, inside the tab frame.
        Rectangle {
            id: page
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(taskbarPage.implicitHeight, startPage.implicitHeight)
                                   + Kirigami.Units.gridUnit
            color: view.pageColour
            border.width: 1
            border.color: view.borderColour

            // Two pages shown and hidden. A page that is stacked rather than
            // laid out beside is fine: no repeat of XP's own tab frame width.
            Item {
                id: pages
                anchors.fill: parent
                anchors.margins: Kirigami.Units.gridUnit * 0.6

                // ---- "Taskbar" ----
                ColumnLayout {
                    id: taskbarPage
                    anchors.fill: parent
                    visible: tabs.currentIndex === 0
                    spacing: Kirigami.Units.gridUnit * 0.6

                    Group {
                        name: i18n("Taskbar appearance")
                        Layout.topMargin: Kirigami.Units.smallSpacing

                        // Windows' preview of the taskbar: the frame stands in
                        // for XP's picture of the bar; T13 keeps it empty.
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Kirigami.Units.gridUnit * 1.8
                            color: view.pageColour
                            border.width: 1
                            border.color: view.borderColour
                        }

                        Check {
                            text: i18nc("Check box of the taskbar properties", "Lock the taskbar")
                            checked: view.dialog.locked
                            onToggled: view.dialog.locked = checked
                        }
                        Check {
                            text: i18n("Auto-hide the taskbar")
                            checked: view.dialog.autohide
                            onToggled: view.dialog.autohide = checked
                        }
                        Check {
                            visible: view.seven
                            text: i18n("Use small icons")
                            checked: view.dialog.smallButtons
                            onToggled: view.dialog.smallButtons = checked
                        }
                        Check {
                            visible: !view.seven
                            text: i18n("Group similar taskbar buttons")
                            checked: view.dialog.grouping
                            onToggled: view.dialog.grouping = checked
                        }

                        // 7 has drop-down lists where XP had check boxes.
                        GridLayout {
                            visible: view.seven
                            columns: 2
                            columnSpacing: Kirigami.Units.largeSpacing
                            rowSpacing: Kirigami.Units.smallSpacing

                            Text {
                                text: i18n("Taskbar location on screen:")
                                color: view.textColour
                                font: Kirigami.Theme.defaultFont
                            }
                            QQC2.ComboBox {
                                id: locationBox
                                Layout.preferredWidth: Kirigami.Units.gridUnit * 14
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
                                }
                            }

                            Text {
                                text: i18n("Taskbar buttons:")
                                color: view.textColour
                                font: Kirigami.Theme.defaultFont
                            }
                            QQC2.ComboBox {
                                id: buttonsBox
                                Layout.preferredWidth: Kirigami.Units.gridUnit * 14
                                model: [i18n("Always combine, hide labels"),
                                        i18n("Always combine"),
                                        i18n("Never combine")]
                                currentIndex: !view.dialog.grouping ? 2
                                    : (view.dialog.labels ? 1 : 0)
                                onActivated: (index) => {
                                    view.dialog.grouping = index !== 2;
                                    view.dialog.labels = index !== 0;
                                }
                            }
                        }
                    }

                    Group {
                        name: i18n("Notification area")

                        Check {
                            text: i18n("Hide inactive icons")
                            checked: view.dialog.hideInactive
                            onToggled: view.dialog.hideInactive = checked
                        }
                        QQC2.Button {
                            Layout.alignment: Qt.AlignRight
                            text: i18n("Customize…")
                            onClicked: view.dialog.customizeNotifications()
                        }
                    }

                    Group {
                        visible: view.seven
                        name: i18n("Use Aero Peek to preview the desktop")

                        Check {
                            text: i18n("Show the Show Desktop button")
                            checked: view.dialog.showDesktopButton
                            onToggled: view.dialog.showDesktopButton = checked
                        }
                    }

                    Item { Layout.fillHeight: true }
                }

                // ---- "Start Menu" ----
                ColumnLayout {
                    id: startPage
                    anchors.fill: parent
                    visible: tabs.currentIndex === 1
                    spacing: Kirigami.Units.gridUnit * 0.6

                    Group {
                        name: i18n("Start menu")
                        Layout.topMargin: Kirigami.Units.smallSpacing

                        Check {
                            text: i18n("Search box in the Start menu")
                            checked: view.dialog.search
                            onToggled: view.dialog.search = checked
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }
        }

        // Windows' OK / Cancel / Apply, in this order at the bottom right.
        RowLayout {
            Layout.alignment: Qt.AlignRight
            spacing: Kirigami.Units.smallSpacing

            QQC2.Button {
                text: i18n("OK")
                onClicked: view.dialog.accept()
            }
            QQC2.Button {
                text: i18n("Cancel")
                onClicked: view.dialog.reject()
            }
            QQC2.Button {
                text: i18n("Apply")
                onClicked: view.dialog.apply()
            }
        }
    }
}
