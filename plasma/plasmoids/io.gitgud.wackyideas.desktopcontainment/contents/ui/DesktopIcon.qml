/*
    SPDX-FileCopyrightText: 2026 eliotbyte <eliotbyte@proton.me>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

import org.kde.kirigami as Kirigami

// One of the desktop's own icons (T52): "Recycle Bin" or "This PC". Windows
// draws it as the file icons are drawn on the desktop - the picture on top,
// the label under it, both centred in a grid cell - so it borrows the
// FolderItemDelegate's look: the same label with its shadow, the same
// selection of a whole cell. What it does not borrow is the model: these two
// are not files, they are the system's own places, and their menu and their
// double click are Windows' own (DesktopIconMenu.qml).
Item {
    id: icon

    property string iconName: ""
    property string text: ""
    property bool selected: false
    property int iconSize: 48
    /// Windows' "Use drop shadows for icon labels": the containment's setting,
    /// which the file icons read too.
    property bool textShadow: true
    /// Windows' "Rename" of the icon: the label turns into a field of its own
    /// (Windows keeps the two system icons' names in its own settings, not in
    /// a file, and so does this one).
    property bool renaming: false

    signal activated()
    /// The name typed in the rename field, when it is accepted.
    signal renameAccepted(string name)
    /// Escape in the rename field, or a click somewhere else: the old name.
    signal renameCancelled()
    /// The right button came up on the icon; the point is in this item's
    /// coordinates, where the menu opens.
    signal contextMenuRequested(point position)
    /// The icon was clicked: the desktop clears the other icons' selection and
    /// lets this one keep it.
    signal clicked()

    readonly property int padding: Kirigami.Units.smallSpacing

    Rectangle {
        anchors.fill: parent
        anchors.margins: 1

        visible: icon.selected
        radius: 3
        color: "#3d2f66b0"
        border.width: 0
    }

    Kirigami.Icon {
        id: picture

        anchors.top: parent.top
        anchors.topMargin: icon.padding
        anchors.horizontalCenter: parent.horizontalCenter

        width: icon.iconSize
        height: icon.iconSize

        source: icon.iconName
        animated: false
    }

    Item {
        id: labelArea

        // Windows' label keeps to its cell and wraps a long name onto a second
        // line ("Этот компьютер" at the desktop's 48 px).
        readonly property int labelWidth: icon.width - 2 * icon.padding

        x: Math.round((icon.width - width) / 2)
        y: picture.y + picture.height + 2
        width: labelWidth

        // `Text.lineHeight` is a multiplier, not pixels: the room left in the
        // cell under the picture is what two lines get.
        height: Math.max(0, icon.height - picture.height - icon.padding - 2)

        Text {
            id: shadowText

            anchors.fill: parent
            anchors.leftMargin: -1
            anchors.rightMargin: 1
            anchors.topMargin: -1

            visible: icon.textShadow
            text: labelText.text
            color: "#c8000000"
            font: labelText.font
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }

        Text {
            id: labelText

            anchors.fill: parent

            visible: !icon.renaming
            text: icon.text
            color: "white"
            font.family: Kirigami.Theme.defaultFont.family
            font.pixelSize: Math.round(Kirigami.Units.gridUnit * 0.55)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignTop
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }
        // Windows' rename: the label becomes a field with the name in it,
        // Enter keeps it and Escape leaves it as it was.
        Rectangle {
            id: renameBox

            anchors.fill: parent

            visible: icon.renaming
            color: "#ffffff"
            border.color: "#0055ea"
            border.width: 1

            TextInput {
                id: renameInput

                anchors.fill: parent
                anchors.margins: 2

                horizontalAlignment: TextInput.AlignHCenter
                verticalAlignment: TextInput.AlignTop
                font: labelText.font
                color: "#000000"
                clip: true
                selectByMouse: true

                onAccepted: icon.renameAccepted(text)
                Keys.onEscapePressed: icon.renameCancelled()
            }
        }

        Connections {
            target: icon

            function onRenamingChanged() {
                if (icon.renaming) {
                    renameInput.text = icon.text;
                    renameInput.forceActiveFocus();
                    renameInput.select(0, renameInput.text.length);
                }
            }
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        enabled: !icon.renaming

        property point pressPoint: Qt.point(0, 0)

        onPressed: mouseEvent => {
            pressPoint = Qt.point(mouseEvent.x, mouseEvent.y);
            icon.selected = true;
            icon.clicked();
        }

        onReleased: mouseEvent => {
            // Windows opens the icon's menu when the button comes up (the
            // desktop's own menu does the same, T06).
            if (mouseEvent.button === Qt.RightButton) {
                icon.contextMenuRequested(pressPoint);
            }
        }

        onDoubleClicked: icon.activated()
    }
}
