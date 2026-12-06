// SPDX-License-Identifier: GPL-2.0-or-later

// "Customize notifications" — the window behind the Customize… button of the
// tray's hidden-icons popup, the one Windows has under that name (XP: "Customize
// Notifications", 7 and later: "Notification Area Icons"). Every icon of the
// notification area gets one of Windows' three behaviours, which in Plasma are
// the shown and hidden lists of the tray: in neither list it hides when it has
// nothing to say, in the shown list it never hides, in the hidden list it always
// does.
//
// Its colours are the window's own, as TasksMenu's are: a light page in every
// light style, dark in a dark one (T13). Taken from Kirigami's theme instead,
// the window came out in the panel's colours — blue in 10, and in 7 white text
// on the white page, the panel theme there being dark. The controls are Qt
// Quick Controls, which qqc2-desktop-style draws through the application's
// QStyle: our aeroshell one, so the radio buttons and the buttons are Luna's
// in XP and Aero's in 7.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Window

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.kitemmodels as KItemModels

import org.aeroshell.style

Window {
    id: window

    flags: Qt.Dialog
    title: i18n("Notification Area Icons")
    width: Kirigami.Units.gridUnit * 36
    // Tall enough for a dozen icons without scrolling; a list has no implicit
    // height of its own, so it cannot size the window.
    height: Kirigami.Units.gridUnit * 30
    minimumHeight: Kirigami.Units.gridUnit * 16

    // Windows' dialog colours: XP's cream page with a white list, 7's and
    // 10/11's white page; the style's dark colours in a dark style.
    readonly property bool styleDark: Style.dark
    readonly property color faceColour: styleDark ? "#2b2b30"
                                        : (Style.family === "xp" ? "#ece9d8" : "#ffffff")
    readonly property color listColour: styleDark ? "#202226" : "#ffffff"
    readonly property color textColour: styleDark ? "#f0efe8" : "#000000"
    readonly property color lineColour: styleDark ? "#4a4a50" : "#c8c8c8"

    color: faceColour

    // The two lists of the tray's config, as the window works on them. A typed
    // list, not a plain var: an empty JavaScript array does not convert to an
    // empty QStringList, a list<string> does, and "no icons" has to be written
    // too (the window's Restore defaults).
    property list<string> shown: []
    property list<string> hidden: []

    Shortcut {
        sequences: ["Escape"]
        onActivated: window.visible = false
    }

    function reload() {
        shown = Array.from(Plasmoid.configuration.shownItems || []);
        hidden = Array.from(Plasmoid.configuration.hiddenItems || []);
    }

    // Windows' three behaviours; Plasma knows them as the two lists.
    function behaviourOf(itemId) {
        if (shown.indexOf(itemId) >= 0) {
            return "shown";
        }
        if (hidden.indexOf(itemId) >= 0) {
            return "hidden";
        }
        return "auto";
    }

    function writeLists(nextShown, nextHidden) {
        shown = nextShown;
        hidden = nextHidden;
        Plasmoid.configuration.shownItems = shown;
        Plasmoid.configuration.hiddenItems = hidden;
        Plasmoid.configuration.writeConfig();
    }

    function setBehaviour(itemId, behaviour) {
        const nextShown = shown.filter(id => id !== itemId);
        const nextHidden = hidden.filter(id => id !== itemId);
        if (behaviour === "shown") {
            nextShown.push(itemId);
        } else if (behaviour === "hidden") {
            nextHidden.push(itemId);
        }
        writeLists(nextShown, nextHidden);
    }

    // Back to Windows' defaults: every icon hides when it has nothing to say.
    function resetAll() {
        writeLists([], []);
    }

    // A line of text in the window's own colour (a PC3.Label takes its colour
    // from the Plasma theme, which is the panel's).
    component Label: Text {
        color: window.textColour
        font: Kirigami.Theme.defaultFont
    }

    ColumnLayout {
        id: content
        anchors.fill: parent
        anchors.margins: Kirigami.Units.gridUnit
        spacing: Kirigami.Units.smallSpacing

        Label {
            Layout.fillWidth: true
            text: i18n("Choose which icons appear in the notification area, and when.")
            wrapMode: Text.WordWrap
        }

        // Column headings, as in Windows' list.
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.largeSpacing

            Label {
                Layout.fillWidth: true
                text: i18n("Icon")
                font.bold: true
            }
            Label {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 6
                text: i18n("Hide when inactive")
                font.bold: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }
            Label {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 4
                text: i18n("Always hide")
                font.bold: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }
            Label {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 5
                text: i18n("Always show")
                font.bold: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: window.lineColour
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: window.listColour
            border.width: 1
            border.color: window.lineColour

            ListView {
                id: icons
                anchors.fill: parent
                anchors.margins: 2
                clip: true
                // Only what can actually be in the notification area: an icon
                // the tray has switched off entirely (disabled, or unable to
                // render) has nothing to choose here, and "always show" would
                // not show it.
                model: KItemModels.KSortFilterProxyModel {
                    sourceModel: Plasmoid.systemTrayModel
                    filterRoleName: "effectiveStatus"
                    filterRowCallback: (sourceRow, sourceParent) => {
                        let value = sourceModel.data(sourceModel.index(sourceRow, 0, sourceParent), filterRole);
                        return value !== PlasmaCore.Types.HiddenStatus;
                    }
                }

                delegate: RowLayout {
                    id: row
                    required property string displayText
                    required property var decoration
                    required property string itemId
                    width: icons.width
                    spacing: Kirigami.Units.largeSpacing

                    Kirigami.Icon {
                        source: row.decoration
                        implicitWidth: Kirigami.Units.iconSizes.smallMedium
                        implicitHeight: Kirigami.Units.iconSizes.smallMedium
                    }

                    Label {
                        Layout.fillWidth: true
                        text: row.displayText
                        elide: Text.ElideRight
                    }

                    RowLayout {
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 6
                        Layout.alignment: Qt.AlignHCenter
                        QQC2.RadioButton {
                            autoExclusive: true
                            checked: window.behaviourOf(row.itemId) === "auto"
                            onClicked: window.setBehaviour(row.itemId, "auto")
                            Accessible.name: i18n("%1: hide when inactive", row.displayText)
                        }
                    }
                    RowLayout {
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 4
                        Layout.alignment: Qt.AlignHCenter
                        QQC2.RadioButton {
                            autoExclusive: true
                            checked: window.behaviourOf(row.itemId) === "hidden"
                            onClicked: window.setBehaviour(row.itemId, "hidden")
                            Accessible.name: i18n("%1: always hide", row.displayText)
                        }
                    }
                    RowLayout {
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 5
                        Layout.alignment: Qt.AlignHCenter
                        QQC2.RadioButton {
                            autoExclusive: true
                            checked: window.behaviourOf(row.itemId) === "shown"
                            onClicked: window.setBehaviour(row.itemId, "shown")
                            Accessible.name: i18n("%1: always show", row.displayText)
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing

            QQC2.Button {
                text: i18n("Restore defaults")
                onClicked: window.resetAll()
            }
            Item { Layout.fillWidth: true }
            QQC2.Button {
                text: i18n("OK")
                onClicked: window.visible = false
            }
        }
    }
}
