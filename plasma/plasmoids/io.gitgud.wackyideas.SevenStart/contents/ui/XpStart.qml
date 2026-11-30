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

    Rectangle {
        id: face
        anchors.fill: parent
        // Square on the screen edge, rounded on the right, as in Luna.
        topRightRadius: 9
        bottomRightRadius: 9
        readonly property bool pressed: mouse.pressed || (root.menu !== null && root.menu.visible)
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#3b7c3b" }
            GradientStop { position: 0.07; color: "#8ebf8f" }
            GradientStop { position: 0.22; color: "#4fa050" }
            GradientStop { position: 0.45; color: "#44a345" }
            GradientStop { position: 0.8; color: "#47b847" }
            GradientStop { position: 0.93; color: "#3d983d" }
            GradientStop { position: 1.0; color: "#2b7139" }
        }

        Rectangle { // hover brightens, pressed darkens
            anchors.fill: parent
            topRightRadius: parent.topRightRadius
            bottomRightRadius: parent.bottomRightRadius
            color: face.pressed ? "#30001800" : mouse.containsMouse ? "#28ffffff" : "transparent"
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            x: 10
            spacing: 5

            // The current icon theme's start icon, nothing bundled.
            Kirigami.Icon {
                anchors.verticalCenter: parent.verticalCenter
                width: 20
                height: 20
                source: "start-here-kde-symbolic"
                color: "white"
                isMask: true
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
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.toggle()
    }
}
