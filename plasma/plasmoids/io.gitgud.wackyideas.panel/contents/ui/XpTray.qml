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
        return first ? first.x : -1;
    }
    readonly property Item first: {
        let found = null;
        for (const item of layout.children) {
            if (firstTrayPlugins.indexOf(item.applet?.Plasmoid?.pluginName) >= 0
                    && (!found || item.x < found.x)) {
                found = item;
            }
        }
        return found;
    }
    // In XP the round arrow of the hidden icons sits astride the strip's left
    // edge, half on the taskbar's darker blue.
    readonly property Item arrow: first?.applet?.expanderArrow ?? null
    readonly property real arrowCentre: {
        if (!arrow || !arrow.visible) {
            return -1;
        }
        // mapFromItem is not a binding: read what moves the arrow
        void [start, layout.x, first.width, arrow.x, arrow.width];
        return Math.round(strip.parent.mapFromItem(arrow, arrow.width / 2, 0).x);
    }

    visible: Style.family === "xp" && start >= 0
    x: arrowCentre >= 0 ? arrowCentre : layout.x + start - 6
    width: parent.width - x
    height: parent.height

    // Light: measured on Luna. Dark: the same steps over XPLunaDark's navy
    // taskbar, so the area stays a shade lighter than the rest of the panel.
    readonly property var stops: Style.dark
        ? ["#0d1e3c", "#3a5c8e", "#263f69", "#213a63", "#29467a", "#1d3460", "#0d1e3c"]
        : ["#095bc9", "#19b9f3", "#1290e8", "#0d8dea", "#0f9fee", "#1580d8", "#095bc9"]

    gradient: Gradient {
        GradientStop { position: 0.0; color: strip.stops[0] }
        GradientStop { position: 0.06; color: strip.stops[1] }
        GradientStop { position: 0.2; color: strip.stops[2] }
        GradientStop { position: 0.6; color: strip.stops[3] }
        GradientStop { position: 0.85; color: strip.stops[4] }
        GradientStop { position: 0.95; color: strip.stops[5] }
        GradientStop { position: 1.0; color: strip.stops[6] }
    }
    Rectangle { width: 1; height: parent.height; color: strip.stops[0] }
    Rectangle { x: 1; width: 1; height: parent.height; color: strip.stops[1] }
}
