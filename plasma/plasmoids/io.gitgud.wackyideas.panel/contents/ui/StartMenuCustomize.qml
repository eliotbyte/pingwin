// SPDX-License-Identifier: GPL-2.0-or-later

// Windows XP's "Customize Start Menu" / Windows 7's "Customize Start Menu"
// dialog (ST-018, T30): the places of the Start menu - Documents, Pictures,
// Music, Downloads, Computer, Control Panel, Network, Run - each one shown as a
// link, opened as a menu of its folder's contents or not shown at all. It is
// the window behind the "Customize…" button of the Start Menu page of the
// property sheet (XP, 7); 10 and 11 have the same list on their own settings
// page instead.
//
// The rows are the list of the settings window that opens it (its
// `startPlaces`), and its "link / as a menu / not shown" is what the menus read
// back. OK writes the choices into that window (which writes them to
// SevenStart's keys with its own OK / Apply), Cancel leaves them alone, as in
// Windows' dialog.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.aeroshell.style

Window {
    id: dialog

    // TaskbarSettingsDialog: the places' list and where a choice is written.
    property var settings: null

    // The choices while the window is open; OK hands them over.
    property var modes: ({})

    title: i18n("Customize Start Menu")
    flags: Qt.Dialog
    // Wide enough for the three choices side by side: at 32 units the last
    // one ("Don't display this item") was cut off by the window's edge.
    width: Kirigami.Units.gridUnit * 40
    height: content.implicitHeight + Kirigami.Units.gridUnit * 2
    color: Style.dark ? "#2b2b30" : (Style.family === "xp" ? "#ece9d8" : "#f0f0f0")

    readonly property color textColour: Style.dark ? "#f0efe8" : "#000000"
    readonly property color pageColour: Style.dark ? "#202226" : "#ffffff"
    readonly property color borderColour: Style.dark ? "#4a4a50" : "#7f9db9"

    function open(source) {
        settings = source;
        const chosen = ({});
        if (source) {
            for (const place of source.startPlaces) {
                chosen[place.id] = source.placeMode(place.id);
            }
        }
        modes = chosen;
        visible = true;
        requestActivate();
    }

    function mode(id) {
        return modes[id] !== undefined ? modes[id] : "link";
    }

    function setMode(id, mode) {
        // A plain object, written whole: a property of a var that is changed in
        // place does not notify the rows.
        const next = ({});
        for (const key in modes) {
            next[key] = modes[key];
        }
        next[id] = mode;
        modes = next;
    }

    Shortcut {
        sequences: ["Escape"]
        onActivated: dialog.visible = false
    }

    ColumnLayout {
        id: content
        x: Kirigami.Units.gridUnit
        y: Kirigami.Units.gridUnit
        width: dialog.width - Kirigami.Units.gridUnit * 2
        spacing: Kirigami.Units.smallSpacing

        Text {
            text: i18n("Start menu items:")
            color: dialog.textColour
            font: Kirigami.Theme.defaultFont
        }

        // The table of places: one row each, with Windows' three choices to the
        // right of the name.
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: table.implicitHeight + Kirigami.Units.smallSpacing * 2
            color: dialog.pageColour
            border { color: dialog.borderColour; width: 1 }

            ColumnLayout {
                id: table
                x: Kirigami.Units.smallSpacing
                y: Kirigami.Units.smallSpacing
                width: parent.width - Kirigami.Units.smallSpacing * 2
                spacing: Kirigami.Units.smallSpacing

                // Windows' radio: drawn here, as the property sheet's "Large
                // icons / Small icons" is - a Qt Quick Controls radio with a
                // custom item takes no click in these windows (AGENTS.md).
                component Radio: Item {
                    id: radio
                    property string name
                    property bool checked: false
                    signal clicked

                    Layout.preferredWidth: row.implicitWidth
                    implicitWidth: row.implicitWidth
                    implicitHeight: Math.max(15, row.implicitHeight)

                    Row {
                        id: row
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Kirigami.Units.smallSpacing

                        Rectangle {
                            width: 13
                            height: 13
                            radius: 6.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: dialog.pageColour
                            border.width: 1
                            border.color: dialog.borderColour

                            Rectangle {
                                anchors.centerIn: parent
                                width: 7
                                height: 7
                                radius: 3.5
                                color: Style.dark ? "#7fd47f" : "#1a9b1a"
                                visible: radio.checked
                            }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: radio.name
                            color: dialog.textColour
                            font: Kirigami.Theme.defaultFont
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: radio.clicked()
                    }
                }

                Repeater {
                    model: dialog.settings ? dialog.settings.startPlaces : []
                    delegate: GridLayout {
                        required property var modelData
                        required property int index

                        Layout.fillWidth: true
                        columns: 4
                        columnSpacing: Kirigami.Units.gridUnit * 0.8

                        Text {
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 8
                            text: modelData.label
                            color: dialog.textColour
                            elide: Text.ElideRight
                            font: Kirigami.Theme.defaultFont
                        }
                        Radio {
                            name: i18n("Display as a link")
                            checked: dialog.mode(modelData.id) === "link"
                            onClicked: dialog.setMode(modelData.id, "link")
                        }
                        Radio {
                            name: i18n("Display as a menu")
                            // A command has no contents of its own: Windows'
                            // dialog greys the choice out rather than hiding it
                            // (ST-018).
                            enabled: modelData.folder
                            opacity: modelData.folder ? 1 : 0.4
                            checked: dialog.mode(modelData.id) === "menu"
                            onClicked: if (modelData.folder) dialog.setMode(modelData.id, "menu")
                        }
                        Radio {
                            name: i18n("Don't display this item")
                            checked: dialog.mode(modelData.id) === "hidden"
                            onClicked: dialog.setMode(modelData.id, "hidden")
                        }
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            text: i18n("A place shown as a menu opens its folder's contents as a cascade, as Windows' menus do.")
            color: dialog.textColour
            opacity: 0.7
            wrapMode: Text.WordWrap
            font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * 0.9
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            Item { Layout.fillWidth: true }
            QQC2.Button {
                text: i18n("OK")
                onClicked: {
                    if (dialog.settings) {
                        for (const place of dialog.settings.startPlaces) {
                            dialog.settings.setPlaceMode(place.id, dialog.mode(place.id));
                        }
                        if (!dialog.settings.classic) {
                            // The settings page writes at once; the sheet waits
                            // for its own OK.
                            dialog.settings.apply();
                        }
                    }
                    dialog.visible = false;
                }
            }
            QQC2.Button {
                text: i18n("Cancel")
                onClicked: dialog.visible = false
            }
        }
    }
}
