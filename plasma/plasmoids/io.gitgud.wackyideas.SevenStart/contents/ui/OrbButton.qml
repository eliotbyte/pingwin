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
        onClicked: root.clicked()
    }
}
