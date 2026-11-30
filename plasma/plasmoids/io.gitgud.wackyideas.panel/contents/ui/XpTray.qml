// SPDX-License-Identifier: GPL-2.0-or-later

// Windows XP's notification area: a lighter blue strip behind the tray, the
// clock and whatever follows them, up to the end of the panel. Gradient
// stops measured on the Luna theme.
import QtQuick
import org.kde.plasma.plasmoid
import org.aeroshell.style

Rectangle {
    id: strip

    // The panel's layout of applet containers.
    required property Item layout

    readonly property var firstTrayPlugins: ["io.gitgud.wackyideas.systemtray", "org.kde.plasma.systemtray",
                                             "io.gitgud.wackyideas.keyboardlayout", "io.gitgud.wackyideas.digitalclocklite"]
    // The leftmost of them; everything to its right belongs to the area.
    readonly property real start: {
        let found = -1;
        for (const item of layout.children) {
            if (firstTrayPlugins.indexOf(item.applet?.Plasmoid?.pluginName) >= 0
                    && (found < 0 || item.x < found)) {
                found = item.x;
            }
        }
        return found;
    }

    visible: Style.family === "xp" && start >= 0
    x: layout.x + start - 6
    width: parent.width - x
    height: parent.height

    gradient: Gradient {
        GradientStop { position: 0.0; color: "#095bc9" }
        GradientStop { position: 0.06; color: "#19b9f3" }
        GradientStop { position: 0.2; color: "#1290e8" }
        GradientStop { position: 0.6; color: "#0d8dea" }
        GradientStop { position: 0.85; color: "#0f9fee" }
        GradientStop { position: 0.95; color: "#1580d8" }
        GradientStop { position: 1.0; color: "#095bc9" }
    }
    Rectangle { width: 1; height: parent.height; color: "#095bc9" }
    Rectangle { x: 1; width: 1; height: parent.height; color: "#22bce6" }
}
