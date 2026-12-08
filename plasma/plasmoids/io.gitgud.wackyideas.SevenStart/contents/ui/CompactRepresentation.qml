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
    // ST-019: the user's own picture of the Start button replaces the style's
    // own face; drawn over it, XP's Luna art and its "start" label showed
    // around a picture that is not the button's shape.
    readonly property bool hasCustomButton: kicker.startButtonImage.length > 0

    // ST-016: the layout of the menu is chosen apart from the style. "auto"
    // (and an unknown value, or a key an older config does not have yet) is
    // the style's own menu, as before; the others name a layout, which is
    // drawn in the colours of whatever style is applied (ST-017).
    readonly property string styleLayout: Style.family === "xp" ? "xp"
                                        : Style.family === "7" ? "seven"
                                        : Style.family === "11" ? "eleven" : "ten"
    readonly property string startLayout: ["xp", "seven", "ten", "eleven", "classic"].indexOf(Plasmoid.configuration.startLayout) >= 0
                                           ? Plasmoid.configuration.startLayout : styleLayout
    readonly property int startWidth: windowsStart ? (Style.family === "11" ? 44 : 40)
                                                     : (xpStart.active ? xpStart.buttonWidth : startButton.implicitWidth)
    readonly property color windowsLogoColor: Style.family === "11" ? "#0067c0" : "#ffffff"

    property QtObject dashWindow: null
    // The XP menu, when the layout is XP in a style whose own button is not
    // XP's (XpStart.qml makes its own for the XP style).
    property var xpMenu: null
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

    // Win+X (T53): the same menu a right click on Start opens, at the button's
    // own corner, as Windows puts it there.
    function showQuickLinks() {
        const pos = root.mapToGlobal(0, 0);
        startMenu.showAt(pos.x, pos.y);
    }

    function showMenu() {
        // The menu of the chosen layout (ST-016). XP's own button toggles its
        // menu itself (XpStart.qml, a protected file), so its presses only get
        // here when the style is XP and the layout is another one (the overlay
        // below), or when the layout is XP in another style.
        if (startLayout === "xp") {
            if (!xpMenu) {
                xpMenu = xpMenuComponent.createObject(root);
            }
            xpMenu.visible = !xpMenu.visible;
            return;
        }
        if (startLayout === "ten") {
            win10Start.toggle();
            return;
        }
        if (startLayout === "eleven") {
            win11Start.toggle();
            return;
        }
        if (startLayout === "classic") {
            classicStart.toggle();
            return;
        }

        // "seven": the dash of SevenStart, whatever the style.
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

    // Windows' search on the taskbar opens Start at its search (T42): 10's menu
    // has no field of its own, typing goes into it; 11's focuses its field. A
    // click while the menu is up is Windows' click into its field, not the
    // toggle the Start button does.
    function showSearch() {
        if (startLayout === "ten") {
            if (!win10Start.visible) {
                win10Start.toggle();
            }
            return;
        }
        if (startLayout === "eleven") {
            if (!win11Start.visible) {
                win11Start.toggle();
            }
            return;
        }
        showMenu();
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
        // Not made at all in 10 and 11 (T63): a Loader's item is created even
        // while the Loader is invisible, and the orb with floating on (Windows
        // 7's "stick out", which a 30 px panel turns on) draws itself over the
        // taskbar - the Windows 7 ball came back on top of 10's four squares as
        // soon as "small buttons" made the panel 30 px.
        active: !xpStart.active && !windowsStart && !root.hasCustomButton
        visible: active

        anchors {
            left: parent.left
            top: parent.top
            bottom: parent.bottom
        }

        source: "OrbButton.qml"
        onStatusChanged: if (status === Loader.Error) source = "OrbFallback.qml"

        onLoaded: {
            item.floating = Qt.binding(() => root.stickOutOrb && !xpStart.active)
            // The orb texture is Windows 7's 54 px frame (explorer.exe 6801),
            // and the StartButton draws it at its own size unless it is given
            // one. Windows 7 draws the frame 1:1 at 96 DPI on its 40 px taskbar
            // (T36): the sphere in the frame is 38 px, as tall as the taskbar,
            // and the frame's transparent glow sticks out above and below. So
            // the frame is 1.35 x the panel's thickness - exactly 54 px at 40,
            // the texture's own size, not resampled and sharp - and smaller or
            // taller panels keep the same proportion. It comes from the panel,
            // not from this item's height, so the orb's size cannot feed back
            // into the applet's own size (a binding loop).
            item.buttonWidthOverride = Qt.binding(() => Plasmoid.configuration.orbWidth > 0
                                                  ? Plasmoid.configuration.orbWidth
                                                  : Math.round(1.35 * (Plasmoid.containment && Plasmoid.containment.thickness > 0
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
        // The user's own picture stands in for the Luna button (ST-019); its
        // own menu is opened by the picture's MouseArea through showMenu().
        visible: active && !root.hasCustomButton
        plasmoidItem: kicker
        favorites: globalFavorites
    }

    // XP's menu in a style that has another button (ST-016). The XP button
    // toggles its own menu (XpStart.qml), so this one is only made when the XP
    // style's button is not what is on the panel.
    Component {
        id: xpMenuComponent
        XpStartMenu {
            plasmoidItem: kicker
            favorites: globalFavorites
            button: root
        }
    }

    // The XP button's own menu follows its own press (XpStart.qml, protected).
    // When the layout is another one, this takes the left click above it, so
    // that the chosen layout opens instead; the button's face stays XP's.
    MouseArea {
        anchors.fill: parent
        visible: Style.family === "xp" && startLayout !== "xp"
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                const pos = root.mapToGlobal(0, 0);
                startMenu.showAt(pos.x, pos.y);
            } else {
                root.showMenu();
            }
        }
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

    // Windows 95/2000's single-column menu (ST-016, T29), whatever the style.
    ClassicStartMenu {
        id: classicStart
        visible: false
        plasmoidItem: kicker
        favorites: globalFavorites
        button: root
    }

    // Windows 10/11 four-square logo instead of the Aero orb.
    Item {
        id: windowsButton
        visible: windowsStart && !root.hasCustomButton
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
        width: root.startWidth

        // Windows 11 presses the whole button in (T49): 0,80 over 167 ms on the
        // press (cubic-bezier(0,0,0,1)), then a 2 % overshoot back in two steps
        // over 500 ms — exactly the shared taskbar button animation of
        // Taskbar.View.dll (decompile.md §1). The plate moves with the logo.
        // At rest the scale is 1, so the still panel is the picture it was.
        property real pressScale: 1
        scale: pressScale
        transformOrigin: Item.Center

        SequentialAnimation {
            id: pressAnimation
            NumberAnimation {
                target: windowsButton
                property: "pressScale"
                to: 0.8
                duration: Style.animations ? 167 : 0
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0, 0, 0, 1, 1, 1]
            }
        }
        SequentialAnimation {
            id: releaseAnimation
            NumberAnimation {
                target: windowsButton
                property: "pressScale"
                to: 1.02
                duration: Style.animations ? 165 : 0
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.85, 0, 0.75, 1, 1, 1]
            }
            NumberAnimation {
                target: windowsButton
                property: "pressScale"
                to: 1
                duration: Style.animations ? 335 : 0
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.35, 0, 0, 1, 1, 1]
            }
        }

        Rectangle {
            anchors.fill: parent
            color: mouse.containsMouse
                ? (Style.family === "11" ? "#14000000" : "#22ffffff")
                : "transparent"
        }
        // The four squares and their own wave (T49): the accent runs over them
        // on the press, the turquoise glint on the release. 10's logo is the
        // same four squares, still.
        Win11StartLogo {
            anchors.centerIn: parent
            baseColor: root.windowsLogoColor
            animated: Style.family === "11"
            // T51: 11's four gradients, 11 px squares and a 1 px gap; 10 keeps
            // its plain white square and the accepted taskbar.
            eleven: Style.family === "11"
            pressed: mouse.pressed
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            onPressed: {
                if (Style.family === "11") {
                    releaseAnimation.stop();
                    pressAnimation.start();
                }
            }
            onReleased: {
                if (Style.family === "11") {
                    pressAnimation.stop();
                    releaseAnimation.start();
                }
            }
            onClicked: root.showMenu()
        }
    }

    // ST-019: the user's own picture of the Start button, in place of the
    // style's own face (XP's Luna button, 7's orb, 10's and 11's four squares),
    // which it hides. The key is the applet's own and no style writes it, so a
    // style change keeps the picture (STY-022).
    Image {
        id: customButton
        visible: root.hasCustomButton
        anchors.fill: parent
        source: customButton.visible ? kicker.startButtonImage : ""
        fillMode: Image.PreserveAspectFit
        // The panel is drawn at the screen's scale: without this the picture
        // comes out soft on a HiDPI screen.
        sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
        asynchronous: true

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    const pos = root.mapToGlobal(0, 0);
                    startMenu.showAt(pos.x, pos.y);
                } else {
                    root.showMenu();
                }
            }
        }
    }

    Component.onCompleted: {
        dashWindow = Qt.createQmlObject("MenuRepresentation {}", kicker);
        Plasmoid.activated.connect(function () {
            showMenu();
        });
    }
}
