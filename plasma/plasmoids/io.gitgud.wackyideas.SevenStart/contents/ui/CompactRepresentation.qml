/***************************************************************************
 *   Copyright (C) 2013-2014 by Eike Hein <hein@kde.org>                   *
 *                                                                         *
 *   This program is free software; you can redistribute it and/or modify  *
 *   it under the terms of the GNU General Public License as published by  *
 *   the Free Software Foundation; either version 2 of the License, or     *
 *   (at your option) any later version.                                   *
 *                                                                         *
 *   This program is distributed in the hope that it will be useful,       *
 *   but WITHOUT ANY WARRANTY; without even the implied warranty of        *
 *   MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the         *
 *   GNU General Public License for more details.                          *
 *                                                                         *
 *   You should have received a copy of the GNU General Public License     *
 *   along with this program; if not, write to the                         *
 *   Free Software Foundation, Inc.,                                       *
 *   51 Franklin Street, Fifth Floor, Boston, MA  02110-1301  USA .        *
 ***************************************************************************/

import QtQuick 2.0
import QtQuick.Layouts 1.1

import org.kde.kirigami as Kirigami

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.aeroshell.style
import org.kde.plasma.private.sessions as Sessions


Item {
    id: root

    readonly property bool editMode: Plasmoid.containment.corona.editMode
    readonly property bool inPanel: (Plasmoid.location == PlasmaCore.Types.TopEdge || Plasmoid.location == PlasmaCore.Types.RightEdge || Plasmoid.location == PlasmaCore.Types.BottomEdge || Plasmoid.location == PlasmaCore.Types.LeftEdge)
    readonly property bool stickOutOrb: (Plasmoid.location == PlasmaCore.Types.TopEdge || Plasmoid.location == PlasmaCore.Types.BottomEdge) && Plasmoid.configuration.stickOutOrb && kicker.height <= 30 && !editMode
    readonly property bool windowsStart: Style.family === "10" || Style.family === "11"
    readonly property int startWidth: windowsStart ? (Style.family === "11" ? 44 : 40)
                                                     : (xpStart.active ? xpStart.buttonWidth : startButton.implicitWidth)
    readonly property color windowsLogoColor: Style.family === "11" ? "#0067c0" : "#ffffff"

    property QtObject dashWindow: null
    // The applet itself (main.qml): the menu of a right click asks it to run
    // programs and to open the Start menu for "Search".
    property QtObject appletRoot: null

    Layout.minimumWidth: startWidth
    Layout.maximumWidth: startWidth
    Layout.minimumHeight: startButton.implicitHeight
    Layout.maximumHeight: startButton.implicitHeight

    implicitWidth: Layout.maximumWidth
    implicitHeight: Layout.maximumHeight

    Binding {
        target: kicker
        property: "Layout.minimumWidth"
        value: root.Layout.minimumWidth
    }
    Binding {
        target: kicker
        property: "Layout.maximumWidth"
        value: root.Layout.maximumWidth
    }

    Binding {
        target: kicker
        property: "Layout.minimumHeight"
        value: root.Layout.minimumHeight
    }
    Binding {
        target: kicker
        property: "Layout.maximumHeight"
        value: root.Layout.maximumHeight
    }

    // Windows toggles Start: a second press of Win closes the menu. A click on
    // the applet, though, emits Plasmoid.activated *and* the orb's
    // TapHandler, so showMenu() runs twice in one gesture and a plain toggle
    // would close what it just opened. Two calls closer than this are one
    // gesture; a second press of Win comes later.
    property double lastShow: 0

    // Windows' right click on Start: the menu of system tools (MENU-START).
    // Taking the press here keeps Plasma's own applet menu away - it would come
    // with "Configure Seven Start…" and the panel's items in it.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        onPressed: {
            const pos = root.mapToGlobal(0, 0);
            startMenu.showAt(pos.x, pos.y);
        }
    }

    Sessions.SessionManagement { id: sessionManagement }

    StartMenu {
        id: startMenu
        appletRoot: root.appletRoot
        session: sessionManagement
    }

    function showMenu() {
        if (windowsStart) {
            if (Style.family === "11") {
                win11Start.toggle();
            } else {
                win10Start.toggle();
            }
            return;
        }
        if (xpStart.active) {
            xpStart.toggle();
            return;
        }

        const now = Date.now();
        if (now - lastShow < 200) {
            return;
        }
        lastShow = now;

        if (dashWindow.visible) {
            dashWindow.visible = false;
            return;
        }
        dashWindow.visible = true;
        dashWindow.showingAllPrograms = false;
        dashWindow.m_searchField.focus = true;
    }

    // If the url is empty (default value), then use the fallback url. Otherwise, return the url path relative to
    // the location of the source code.
    function getResolvedUrl(url, fallback) {
        if (url.toString() === "" || !Plasmoid.fileExists(url)) {
            return Qt.resolvedUrl(fallback);
        } else {
            return Qt.resolvedUrl(url);
        }
    }

    Connections {
        target: kicker

        function onScreenChanged() {
            if (startButton.item) startButton.item.repositionWindow();
        }
        function onScreenGeometryChanged() {
            if (startButton.item) startButton.item.repositionWindow();
        }
    }

    // The orb is loaded, not instantiated: `aeroshell.components` only comes
    // with the 6.8 workspace, and a missing module in a direct import takes the
    // whole applet down. On 6.6/6.7 OrbFallback draws the plain textured button.
    Loader {
        id: startButton
        visible: !xpStart.active && !windowsStart

        anchors {
            left: parent.left
            top: parent.top
            bottom: parent.bottom
        }

        source: "OrbButton.qml"
        onStatusChanged: if (status === Loader.Error) source = "OrbFallback.qml"

        onLoaded: {
            item.floating = Qt.binding(() => root.stickOutOrb && !xpStart.active)
            // The orb texture is Windows 7's 54 px frame, and the StartButton
            // draws it at its own size unless it is given one: on a 40 px panel
            // the sphere was 44 px and its bottom went below the screen edge.
            // Windows 7's sphere is as tall as its 40 px taskbar (~80% of the
            // frame), so the frame is 1.25 x the panel's thickness: 50 px, the
            // sphere 40, its transparent glow cut by the panel's edges. (A frame
            // as wide as the panel made a 30 px orb - "too small".) It comes
            // from the panel, not from this item's height, so the orb's size
            // cannot feed back into the applet's own size (a binding loop).
            item.buttonWidthOverride = Qt.binding(() => Plasmoid.configuration.orbWidth > 0
                                                  ? Plasmoid.configuration.orbWidth
                                                  : Math.round(1.25 * (Plasmoid.containment && Plasmoid.containment.thickness > 0
                                                                       ? Plasmoid.containment.thickness : 40)))
            item.toggled = Qt.binding(() => dashWindow ? dashWindow.visible : false)
            item.textureSource = Qt.binding(() => root.getResolvedUrl(Plasmoid.configuration.customButtonImage,
                                                                      "orbs/orb" + (root.stickOutOrb ? "_small" : "") + ".png"))
            item.clicked.connect(() => root.showMenu())
        }
    }

    XpStart {
        id: xpStart
        anchors.fill: parent
        visible: active
        plasmoidItem: kicker
        favorites: globalFavorites
    }

    // Windows 10 and 11 have different Start menus: 10's strip, list and tiles
    // are one component, 11's own the other (T09, T10).
    Win10StartMenu {
        id: win10Start
        visible: false
        plasmoidItem: kicker
        favorites: globalFavorites
        button: root
    }

    Win11StartMenu {
        id: win11Start
        visible: false
        plasmoidItem: kicker
        favorites: globalFavorites
        button: root
    }

    // Windows 10/11 four-square logo instead of the Aero orb.
    Item {
        id: windowsButton
        visible: windowsStart
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
        width: root.startWidth

        Rectangle {
            anchors.fill: parent
            color: mouse.containsMouse
                ? (Style.family === "11" ? "#14000000" : "#22ffffff")
                : "transparent"
        }
        Grid {
            anchors.centerIn: parent
            columns: 2
            spacing: 2
            Rectangle { width: 8; height: 8; color: root.windowsLogoColor }
            Rectangle { width: 8; height: 8; color: root.windowsLogoColor }
            Rectangle { width: 8; height: 8; color: root.windowsLogoColor }
            Rectangle { width: 8; height: 8; color: root.windowsLogoColor }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: root.showMenu()
        }
    }

    Component.onCompleted: {
        dashWindow = Qt.createQmlObject("MenuRepresentation {}", kicker);
        Plasmoid.activated.connect(function () {
            showMenu();
        });
    }
}
