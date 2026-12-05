// SPDX-License-Identifier: LGPL-2.1-or-later

// The four cards of the style choice (T26, STY-024), with the heading and the
// line that explains what a style is. The preview of each card is light on the
// left half and dark on the right (STY-020).
//
// The same block is shown by the window aeroshell-style-welcome and as the
// first page of the atpootb wizard, so that a new user's first login is one
// window: the wizard takes it from /usr/share/aeroshell/chooser through a
// Loader. Both hosts put "Chooser" into their QML context (the object of
// chooser.cpp) - this block only shows and selects. The dark switch and the
// Next button belong to the host, which has its own footer.

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

ColumnLayout {
    id: root

    /// The card that is selected now (Chooser.family of the host).
    property string selected: Chooser.family
    /// A host that writes its own page title above the cards (the wizard)
    /// turns the heading off.
    property bool showTitle: true
    /// A card was clicked or picked with the keyboard.
    signal familySelected(string family)

    spacing: 0

    Text {
        visible: root.showTitle
        text: i18nd("aeroshell-style-welcome", "Choose a style")
        color: Kirigami.Theme.textColor
        font.pointSize: 16
        font.bold: true
        Layout.bottomMargin: 4
    }
    Text {
        text: i18nd("aeroshell-style-welcome", "Which look do you prefer? A style sets the window frames, the taskbar, the Start menu, icons and cursors. It can be changed later in Settings.")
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
                readonly property bool chosen: root.selected === entry.family

                // 168 px in the style window; the wizard is narrower, and the
                // cards then share its width instead of running over its edge.
                Layout.fillWidth: true
                Layout.maximumWidth: 168
                implicitWidth: 168
                implicitHeight: Math.round(width * 0.62) + 62
                activeFocusOnTab: true
                Keys.onReturnPressed: root.familySelected(entry.family)
                Keys.onSpacePressed: root.familySelected(entry.family)
                Keys.onLeftPressed: root.familySelected(entry.family)
                Keys.onRightPressed: root.familySelected(entry.family)

                Rectangle {
                    anchors.fill: parent
                    radius: 3
                    color: Kirigami.Theme.backgroundColor
                    border.width: card.chosen ? 2 : 1
                    border.color: card.chosen ? Kirigami.Theme.highlightColor : "#a0a0a0"
                }
                Image {
                    id: preview
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: card.chosen ? 3 : 4
                    height: Math.round(width * 0.62)
                    source: card.entry.preview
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
                    text: i18nd("aeroshell-style-welcome", "light only")
                    horizontalAlignment: Text.AlignHCenter
                    color: Kirigami.Theme.disabledTextColor
                    font.pointSize: 8
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        card.forceActiveFocus();
                        root.familySelected(card.entry.family);
                    }
                }
            }
        }
    }
}
