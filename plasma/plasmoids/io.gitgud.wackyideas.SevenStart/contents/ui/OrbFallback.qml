// SPDX-License-Identifier: GPL-2.0-or-later

// The orb without the AeroShell workspace module: the same button texture,
// hover and pressed states, no floating out of the panel. Used on Plasma
// versions whose workspace has no `aeroshell.components` (6.6, 6.7), so that
// the 7 style keeps a Start button there.
import QtQuick

import org.kde.kirigami as Kirigami

Item {
    id: root

    property bool floating: false
    property int buttonWidthOverride: 0
    property bool toggled: false
    property url textureSource: ""

    signal clicked

    // The workspace's StartButton moves its window on screen changes; there is
    // no separate window here, so nothing to do.
    function repositionWindow() {}

    // The orb is a square button filling the panel's height; the Loader anchors
    // its top and bottom, so the height is known and only the width is asked for.
    implicitWidth: buttonWidthOverride > 0 ? buttonWidthOverride : (height > 0 ? height : 30)

    // The orb texture holds three square frames one under another: normal,
    // hovered, pressed. The image is three items tall and shifted so that one
    // frame fills the button.
    Item {
        anchors.fill: parent
        clip: true

        readonly property int row: (mouse.pressed || root.toggled) ? 2 : (mouse.containsMouse ? 1 : 0)

        Image {
            width: parent.width
            height: parent.height * 3
            y: -parent.row * parent.height
            source: root.textureSource
            fillMode: Image.Stretch
            smooth: true
        }
    }
}
