// SPDX-License-Identifier: LGPL-2.1-or-later

// The window "Colour" of T32 (COL-007): Windows' own colour window in each
// style. The settings and the writing live in ColourWindow (C++); this file
// only picks the face - XP's display properties on "Appearance" and 7's
// "Window Color and Appearance" are the property sheet (ColourPageClassic.qml),
// 10's and 11's are the settings page "Personalization > Colors"
// (ColourPageTen.qml). The name of the window is Windows' own in each style.
import QtQuick
import QtQuick.Window

import org.aeroshell.style

Window {
    id: window

    visible: true
    // Windows' windows are sized by their contents.
    width: loader.item ? loader.item.implicitWidth : 480
    height: loader.item ? loader.item.implicitHeight : 560
    color: loader.item && loader.item.faceColour !== undefined ? loader.item.faceColour : "#ffffff"
    title: {
        switch (Colour.family) {
        case "xp":
            return i18nc("Window title of the screen properties", "Display Properties");
        case "7":
            return i18nc("Window title of the window colour window", "Window Color and Appearance");
        default:
            return i18nc("Window title of the colours page", "Colors");
        }
    }
    // The window is placed in the middle of the screen, as Windows' own.
    x: Math.round((Screen.width - width) / 2)
    y: Math.round((Screen.height - height) / 2)

    Shortcut {
        sequences: [StandardKey.Cancel]
        onActivated: {
            if (Colour.classic) {
                Colour.revert();
            }
            window.close();
        }
    }

    // XP and 7 close with OK (keep) and Cancel (put back); 10 and 11 write
    // every change at once and have no Cancel, so closing them keeps it.
    onClosing: {
        if (Colour.classic && !window.accepted) {
            Colour.revert();
        }
    }

    // Set by the classic face's OK button, so onClosing does not revert it.
    property bool accepted: false

    Loader {
        id: loader
        anchors.fill: parent
        source: Colour.classic ? Qt.resolvedUrl("ColourPageClassic.qml")
                               : Qt.resolvedUrl("ColourPageTen.qml")
        onLoaded: {
            item.dialog = window;
            if (item.sync) {
                item.sync();
            }
        }
    }
}
