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

    // The frame is square, as many pixels wide as the panel is thick - but the
    // frame is the texture's own, 1.35 x the panel (54 px at 40, T36): square
    // and drawn 1:1 it stays sharp, where stretching the three 54 px frames
    // over the panel's height squashed the sphere.
    readonly property int frame: buttonWidthOverride > 0 ? buttonWidthOverride : (height > 0 ? height : 30)

    // The orb is a square button filling the panel's height; the Loader anchors
    // its top and bottom, so the height is known and only the width is asked for.
    implicitWidth: frame

    // The orb texture holds three square frames one under another: normal,
    // hovered, pressed. One frame fills the button, centred on it like the
    // workspace's StartButton centres it: on a 40 px panel the 54 px frame
    // hangs 7 px over each edge and its glow goes with it.
    Item {
        anchors.fill: parent

        readonly property int row: (mouse.pressed || root.toggled) ? 2 : (mouse.containsMouse ? 1 : 0)

        Image {
            x: (parent.width - width) / 2
            y: (parent.height - root.frame) / 2 - parent.row * root.frame
            width: root.frame
            height: root.frame * 3
            source: root.textureSource
            fillMode: Image.Stretch
            smooth: true
        }
    }
}
