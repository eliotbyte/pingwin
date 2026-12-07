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
    // The word on the button is the Windows resource string 578, lower case
    // as the English one, and translated per system language (Windows XP
    // Russian says "пуск").
    readonly property string label: i18nc("Label of the Windows XP Start button, lowercase as in Windows", "start")

    // Windows sizes the button from the label: luna.msstyles' Window::StartButton
    // keeps 6 px on the left and 52 on the right as they are and stretches the
    // middle, and the word sits in the strip left by CONTENTMARGINS (10 px from
    // the left, 24 from the right). Measured on the stand, the English "start"
    // advances 44 px and gives the picture's own 99: 10 px content edge + the
    // 20 px flag + a 5 px gap + the word + 20 px on the right. Qt's advance
    // already carries its synthetic bold (about a pixel a letter).
    //
    // The face was drawn for a 30 px taskbar. On a wide screen the bar is 125 %
    // (main.qml, T41): the word's 19 px, the 20 px flag and the 10/5 px spacing
    // grow with it, and the 99 px face keeps its proportion.
    readonly property real scale: height > 30 ? height / 30 : 1
    readonly property int buttonWidth: customPicture ? Math.round(99 * scale)
                                                     : Math.max(Math.round(59 * scale),
                                                                Math.round(55 * scale) + Math.ceil(labelMetrics.advanceWidth))

    // A picture of the user's own (ST-019) fills this button's place instead
    // of the face; that place keeps the 99 px it had before the label sized
    // the button, as the picture's own proportion, not the word, sets it.
    readonly property bool customPicture: plasmoidItem !== null && plasmoidItem.startButtonImage !== undefined
                                          && plasmoidItem.startButtonImage.length > 0

    // The face's own font, measured with the same settings as the Text below.
    TextMetrics {
        id: labelMetrics
        font { family: "Franklin Gothic Medium"; pixelSize: Math.round(19 * root.scale); italic: true; bold: true }
        text: root.label
    }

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
    // luna.msstyles (99x33), stretched like Windows stretches them - the 6 px
    // left and 52 px right ends fixed, the middle under the flag and the word -
    // with the flag and the word drawn on top.
    BorderImage {
        id: face
        anchors.fill: parent
        readonly property bool pressed: mouse.pressed || (root.menu !== null && root.menu.visible)
        source: pressed ? "images/start-pressed.png"
                        : (mouse.containsMouse ? "images/start-hot.png" : "images/start-normal.png")
        border { left: 6; right: 52; top: 4; bottom: 4 }
    }

    Row {
        anchors.verticalCenter: parent.verticalCenter
        x: Math.round(10 * root.scale)
        spacing: Math.round(5 * root.scale)

        // XP's flag is the four-colour one (the XPLuna icon theme's
        // start-here, a public-domain drawing), not a white silhouette.
        Kirigami.Icon {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(20 * root.scale)
            height: Math.round(20 * root.scale)
            source: "start-here"
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            color: "white"
            style: Text.Raised
            styleColor: "#454c10"
            font { family: "Franklin Gothic Medium"; pixelSize: Math.round(19 * root.scale); italic: true; bold: true }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.toggle()
    }
}
