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
        sequence: StandardKey.Cancel // Esc: keep the style shown, which is 10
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

        Text {
            text: i18n("Choose a style")
            color: Kirigami.Theme.textColor
            font.pointSize: 16
            font.bold: true
            Layout.bottomMargin: 4
        }
        Text {
            text: i18n("Which look do you prefer? A style sets the window frames, the taskbar, the Start menu, icons and cursors. It can be changed later in Settings.")
            color: Kirigami.Theme.textColor
            font.pointSize: 9
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
            Layout.bottomMargin: 16
        }

        RowLayout {
            id: cards
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignHCenter
            spacing: 16

            Repeater {
                model: Chooser.families.length
                delegate: Item {
                    id: card
                    // Chooser.families[index], not modelData: a list from C++
                    // gives the delegate no modelData role.
                    property var entry: Chooser.families[index]
                    readonly property bool selected: window.selectedFamily === entry.family

                    implicitWidth: 168
                    implicitHeight: 152
                    activeFocusOnTab: true
                    Keys.onReturnPressed: Chooser.select(entry.family)
                    Keys.onSpacePressed: Chooser.select(entry.family)
                    Keys.onLeftPressed: Chooser.select(entry.family)
                    Keys.onRightPressed: Chooser.select(entry.family)

                    Rectangle {
                        anchors.fill: parent
                        radius: 3
                        color: Kirigami.Theme.backgroundColor
                        border.width: card.selected ? 2 : 1
                        border.color: card.selected ? Kirigami.Theme.highlightColor : "#a0a0a0"
                    }
                    Image {
                        id: preview
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: card.selected ? 3 : 4
                        height: Math.round(width * 0.62)
                        source: Qt.resolvedUrl(card.entry.preview)
                        fillMode: Image.PreserveAspectCrop
                        smooth: true
                    }
                    Text {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: preview.bottom
                        anchors.topMargin: 8
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        text: card.entry.name
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        color: Kirigami.Theme.textColor
                        font.pointSize: 9
                    }
                    Text {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 8
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        visible: !card.entry.hasDark
                        text: i18n("light only")
                        horizontalAlignment: Text.AlignHCenter
                        color: Kirigami.Theme.disabledTextColor
                        font.pointSize: 8
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            card.forceActiveFocus();
                            Chooser.select(card.entry.family);
                        }
                    }
                }
            }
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
