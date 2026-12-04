// SPDX-License-Identifier: GPL-2.0-or-later

// "Taskbar settings" — the window behind the item of the same name in the
// panel's menu, the way Windows opens its own: right click the taskbar, choose
// Taskbar settings, get a window with the options.
//
// The contents follow Windows 7's "Taskbar and Start Menu Properties": the
// taskbar options first, the Start menu's below, OK / Cancel at the bottom.
import QtQuick
import QtQuick.Layouts
import QtQuick.Window

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.aeroshell.style

Window {
    id: dialog

    // The panel's ContainmentItem.
    property var panelRoot

    flags: Qt.Dialog
    title: i18n("Taskbar and Start Menu Properties")
    width: Kirigami.Units.gridUnit * 32
    height: column.implicitHeight + Kirigami.Units.gridUnit * 2
    color: Kirigami.Theme.backgroundColor

    // Windows closes these dialogs with Esc; a plain Window does not.
    Shortcut {
        sequences: ["Escape"]
        onActivated: dialog.visible = false
    }

    ColumnLayout {
        id: column
        anchors.fill: parent
        anchors.margins: Kirigami.Units.gridUnit

    
            PC3.Label {
                text: i18n("Taskbar")
                font.bold: true
            }

            GridLayout {
                columns: 2
                columnSpacing: Kirigami.Units.largeSpacing
                rowSpacing: Kirigami.Units.smallSpacing

                PC3.Label { text: i18n("Start button:") }
                RowLayout {
                    PC3.RadioButton {
                        text: i18n("left")
                        checked: !dialog.startCentred
                        onClicked: dialog.startCentred = false
                    }
                    PC3.RadioButton {
                        text: i18n("centred")
                        checked: dialog.startCentred
                        onClicked: dialog.startCentred = true
                    }
                }

                PC3.Label { text: i18n("Height:") }
                RowLayout {
                    Repeater {
                        model: [{t: i18n("thin"), v: 30}, {t: i18n("normal"), v: 40}, {t: i18n("large"), v: 48}]
                        PC3.RadioButton {
                            required property var modelData
                            text: modelData.t
                            checked: dialog.panelHeight === modelData.v
                            onClicked: dialog.panelHeight = modelData.v
                        }
                    }
                }

                PC3.Label { text: i18n("Taskbar location on screen:") }
                Flow {
                    spacing: Kirigami.Units.smallSpacing
                    Repeater {
                        model: [{t: i18n("Bottom"), v: PlasmaCore.Types.BottomEdge},
                                {t: i18n("Top"), v: PlasmaCore.Types.TopEdge},
                                {t: i18n("Left"), v: PlasmaCore.Types.LeftEdge},
                                {t: i18n("Right"), v: PlasmaCore.Types.RightEdge}]
                        PC3.RadioButton {
                            required property var modelData
                            text: modelData.t
                            checked: dialog.panelLocation === modelData.v
                            onClicked: dialog.panelLocation = modelData.v
                        }
                    }
                }

                PC3.Label { text: i18n("Task buttons:") }
                RowLayout {
                    PC3.RadioButton {
                        text: i18n("icons only")
                        checked: !dialog.labels
                        onClicked: dialog.labels = false
                    }
                    PC3.RadioButton {
                        text: i18n("icons and text")
                        checked: dialog.labels
                        onClicked: dialog.labels = true
                    }
                }

                PC3.Label { text: i18n("Hidden icons:") }
                RowLayout {
                    PC3.RadioButton {
                        text: i18n("in the taskbar")
                        checked: dialog.hiddenInline
                        onClicked: dialog.hiddenInline = true
                    }
                    PC3.RadioButton {
                        text: i18n("in a window")
                        checked: !dialog.hiddenInline
                        onClicked: dialog.hiddenInline = false
                    }
                }
            }

            // Windows 10 and 11: a lower taskbar with smaller icons (TB-015).
            // XP and 7 have no such item in this window.
            PC3.CheckBox {
                visible: Style.family === "10" || Style.family === "11"
                text: i18n("Use small taskbar buttons")
                checked: dialog.smallButtons
                onToggled: dialog.smallButtons = checked
            }

            PC3.CheckBox {
                text: i18n("Hide inactive icons")
                checked: dialog.hideInactive
                onToggled: dialog.hideInactive = checked
            }

            PC3.CheckBox {
                text: i18n("Show the Show Desktop button")
                checked: dialog.showDesktopButton
                onToggled: dialog.showDesktopButton = checked
            }

            Kirigami.Separator {}

            PC3.Label {
                text: i18n("Start menu")
                font.bold: true
            }

            PC3.CheckBox {
                text: i18n("Search box in the Start menu")
                checked: dialog.search
                onToggled: dialog.search = checked
            }

            RowLayout {
                Layout.alignment: Qt.AlignRight
                spacing: Kirigami.Units.smallSpacing

                PC3.Button {
                    text: i18n("OK")
                    onClicked: {
                        dialog.apply();
                        dialog.visible = false;
                    }
                }
                PC3.Button {
                    text: i18n("Cancel")
                    onClicked: dialog.visible = false
                }
                PC3.Button {
                    text: i18n("Apply")
                    onClicked: dialog.apply()
                }
            }
        }

    property bool labels: false
    property bool search: true
    property bool startCentred: false
    property int panelHeight: 40
    property bool hideInactive: true
    property bool hiddenInline: false
    property bool showDesktopButton: true
    property bool smallButtons: false
    property int panelLocation: PlasmaCore.Types.BottomEdge

    function trayConfig() {
        return panelRoot ? panelRoot.appletConfig("io.gitgud.wackyideas.systemtray") : null;
    }

    // Read what the panel and its applets have now.
    function reload() {
        const tasks = panelRoot ? panelRoot.appletConfig("io.gitgud.wackyideas.seventasks") : null;
        const start = panelRoot ? panelRoot.appletConfig("io.gitgud.wackyideas.SevenStart") : null;
        const tray = trayConfig();
        labels = tasks ? tasks.showLabels === true : false;
        search = start ? start.showSearch !== false : true;
        panelHeight = Plasmoid.configuration.panelThickness || 40;
        startCentred = Plasmoid.configuration.startCentred === true;
        // Windows' "Hide inactive icons": Plasma keeps every icon in the panel
        // unless it is told otherwise, which is this key inverted.
        hideInactive = tray ? tray.showAllItems !== true : true;
        hiddenInline = tray ? tray.hiddenArea === "panel" : false;
        showDesktopButton = Plasmoid.configuration.showDesktopButton !== false;
        smallButtons = Plasmoid.configuration.smallButtons === true;
        panelLocation = panelRoot && panelRoot.panel ? panelRoot.panel.location : PlasmaCore.Types.BottomEdge;
    }

    function apply() {
        const tasks = panelRoot ? panelRoot.appletConfig("io.gitgud.wackyideas.seventasks") : null;
        if (tasks) {
            tasks.showLabels = labels;
            tasks.writeConfig();
        }
        const start = panelRoot ? panelRoot.appletConfig("io.gitgud.wackyideas.SevenStart") : null;
        if (start) {
            start.showSearch = search;
            start.writeConfig();
        }
        const tray = trayConfig();
        if (tray) {
            tray.showAllItems = !hideInactive;
            tray.hiddenArea = hiddenInline ? "panel" : "popup";
            tray.writeConfig();
        }
        Plasmoid.configuration.panelThickness = panelHeight;
        Plasmoid.configuration.startCentred = startCentred;
        Plasmoid.configuration.showDesktopButton = showDesktopButton;
        Plasmoid.configuration.smallButtons = smallButtons;
        Plasmoid.configuration.writeConfig();
        if (panelRoot && panelRoot.panel) {
            // The thickness follows the small-buttons switch, and the panel
            // moves to the chosen edge: both at once, nothing logs out.
            panelRoot.applyThickness();
            if (panelRoot.panel.location !== panelLocation) {
                panelRoot.panel.location = panelLocation;
            }
        }
    }
}
