// SPDX-License-Identifier: LGPL-2.1-or-later

// The style choice of a new user (T26, STY-024): four cards, each with a
// preview that is light on the left half and dark on the right (STY-020),
// the dark switch and "Далее". Windows 10 is proposed; closing the window
// keeps it and nothing is asked again.

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Window
import org.kde.kirigami as Kirigami

Window {
    id: window
    objectName: "StyleChooser"
    visible: true
    width: 760
    height: 400
    minimumWidth: width
    maximumWidth: width
    minimumHeight: height
    maximumHeight: height
    x: Math.round((Screen.width - width) / 2)
    y: Math.round((Screen.height - height) / 2)
    title: i18n("Choose a style")
    // The window's own background is white unless it is told otherwise; the
    // cards and the text already follow the style's colour scheme.
    color: Kirigami.Theme.backgroundColor

    property string errorText: ""
    readonly property string selectedFamily: Chooser.family

    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    Kirigami.Theme.inherit: false

    Shortcut {
        // Esc keeps the style shown, which is 10. Cancel has several bindings;
        // `sequence` takes one of them and warns.
        sequences: [StandardKey.Cancel]
        onActivated: Chooser.closeAndRemember()
    }
    Shortcut {
        sequence: "Return" // Enter on the card, as Windows' default button
        enabled: !Chooser.busy
        onActivated: {
            window.errorText = "";
            Chooser.apply();
        }
    }
    onClosing: Chooser.closeAndRemember()

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 24
        spacing: 0

        // The heading, the explanation and the four cards: the same block the
        // atpootb wizard shows as its first page.
        StyleCards {
            Layout.fillWidth: true
            selected: window.selectedFamily
            onFamilySelected: function(family) { Chooser.select(family) }
        }

        Item {
            Layout.fillHeight: true
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            QQC2.CheckBox {
                text: i18n("Dark theme")
                checked: Chooser.dark
                enabled: Chooser.darkAvailable && !Chooser.busy
                onClicked: Chooser.setDark(checked)
            }
            Item {
                Layout.fillWidth: true
            }
            Text {
                text: window.errorText
                color: "#c42b1c"
                font.pointSize: 9
                visible: text.length > 0
                Layout.maximumWidth: 400
                wrapMode: Text.WordWrap
            }
            QQC2.Button {
                text: Chooser.busy ? i18n("Applying…") : i18n("Next")
                enabled: !Chooser.busy
                onClicked: {
                    window.errorText = "";
                    Chooser.apply();
                }
            }
        }
    }

    Connections {
        target: Chooser
        function onApplied(ok, message) {
            if (!ok) {
                window.errorText = message;
            }
        }
    }
}
