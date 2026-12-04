// SPDX-License-Identifier: GPL-2.0-or-later

// The Windows XP face of Start: the green "start" button and its menu. Lies
// over the 7 orb and is only there while the current style is XP, so
// CompactRepresentation just has to make room for it and forward activation.
import QtQuick
import org.kde.kirigami as Kirigami
import org.aeroshell.style

Item {
    id: root

    required property var plasmoidItem
    required property var favorites

    readonly property bool active: Style.family === "xp"
    // Measured: the button picture is 99 x 30.
    readonly property int buttonWidth: 99

    property var menu: null

    function toggle() {
        if (!menu) {
            menu = menuComponent.createObject(root);
        }
        menu.visible = !menu.visible;
    }

    visible: active
    onActiveChanged: if (!active && menu) menu.visible = false

    Component {
        id: menuComponent
        XpStartMenu {
            plasmoidItem: root.plasmoidItem
            favorites: root.favorites
            button: root
        }
    }

    // The Luna button itself: the three frames of Window::StartButton from
    // luna.msstyles (99x33), stretched like Windows stretches them, with the
    // flag and the word drawn on top.
    BorderImage {
        id: face
        anchors.fill: parent
        readonly property bool pressed: mouse.pressed || (root.menu !== null && root.menu.visible)
        source: pressed ? "images/start-pressed.png"
                        : (mouse.containsMouse ? "images/start-hot.png" : "images/start-normal.png")
        border { left: 9; right: 12; top: 4; bottom: 4 }
    }

    Row {
        anchors.verticalCenter: parent.verticalCenter
        x: 10
        spacing: 5

        // XP's flag is the four-colour one (the XPLuna icon theme's
        // start-here, a public-domain drawing), not a white silhouette.
        Kirigami.Icon {
            anchors.verticalCenter: parent.verticalCenter
            width: 20
            height: 20
            source: "start-here"
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "start"
            color: "white"
            style: Text.Raised
            styleColor: "#454c10"
            font { family: "Franklin Gothic Medium"; pixelSize: 19; italic: true; bold: true }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.toggle()
    }
}
