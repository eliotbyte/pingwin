// SPDX-License-Identifier: GPL-2.0-or-later

// The Windows 7 orb: AeroShellComponents.StartButton from the AeroShell
// workspace. The module only exists from the 6.8 workspace on, so this lives
// in its own file: CompactRepresentation loads it through a Loader, and on a
// Plasma without the module only this file fails to load (OrbFallback takes
// over) instead of the whole Start applet.
import QtQuick

import org.kde.plasma.plasmoid

import aeroshell.components as AeroShellComponents

Item {
    id: root

    property bool floating: false
    property int buttonWidthOverride: 0
    property bool toggled: false
    property url textureSource: ""

    signal clicked

    // The panel's layout takes the button's width from the Loader's implicit
    // width. A plain Item has none, so the applet came out 0 px wide, the orb
    // was drawn centred on that zero-size point (half of it off the left edge
    // of the screen) and a click on the panel's left end missed it: the menu
    // never opened. The StartButton is the only child with a size of its own,
    // so the orb's implicit size is its.
    implicitWidth: button.implicitWidth
    implicitHeight: button.implicitHeight

    function repositionWindow() {
        button.repositionWindow()
    }

    AeroShellComponents.StartButton {
        id: button
        anchors.fill: parent
        floating: root.floating
        buttonWidthOverride: root.buttonWidthOverride
        toggled: root.toggled
        textureSource: root.textureSource
        // Windows 7 lights the orb up as the pointer comes to it, and the
        // light goes out as slowly when it leaves (T43): the workspace's
        // StartButton cross-fades its hover frame over this many ms instead
        // of swapping it in one frame.
        animate: true
        onClicked: root.clicked()
    }
}
