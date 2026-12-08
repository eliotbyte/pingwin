/*
    SPDX-FileCopyrightText: 2026 eliotbyte <eliotbyte@proton.me>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls

import org.kde.plasma.core as PlasmaCore
import org.aeroshell.style

import "code/DesktopMenuStyle.js" as MenuStyle

// A menu of ours, drawn Windows' way (T06), as a window of its own: the desktop
// menu and the menu of an icon. A popup drawn inside the desktop's window is
// part of that window, and KWin keeps the desktop under every other window, so
// the menu came up under the window beside it and could not be clicked (T62).
// A PlasmaCore.Dialog is a window the compositor places where we ask, above
// the windows; the Menu inside it keeps the rows, the hover, the keys and the
// click-outside of a menu, and every submenu is a window of this one.
//
// (A separate component rather than an inline one: an inline component's items
// cannot see the ids of the file they sit in, and the submenus act on the
// desktop menu's view.)
PlasmaCore.Dialog {
    id: window

    // The rows live in this menu: DesktopMenu.qml builds them, and the
    // submenus are menus added to it.
    readonly property alias menu: menu

    // ---- the row API of DesktopMenu.qml, forwarded to the menu: the desktop's
    // own menu and the icon's build their rows through these.
    readonly property int count: menu.count
    function addItem(item) { menu.addItem(item) }
    function removeItem(item) { menu.removeItem(item) }
    function itemAt(index) { return menu.itemAt(index) }

    /// A submenu of this menu: a menu of its own, and a window of its own -
    /// a menu drawn inside this window is cut off by it.
    function addSubmenu(title) {
        const sub = submenuComponent.createObject(null);
        sub.title = title;
        menu.addMenu(sub);
        return sub;
    }

    /// The size the rows take: the widest of them and their heights, with the
    /// menu's padding and its one-pixel frame.
    function measuredWidth() {
        let widest = 0;
        for (let i = 0; i < menu.count; ++i) {
            widest = Math.max(widest, menu.itemAt(i).implicitWidth);
        }
        return widest + 2 * menu.padding + 2;
    }

    function measuredHeight() {
        let height = 0;
        for (let i = 0; i < menu.count; ++i) {
            height += menu.itemAt(i).implicitHeight;
        }
        return height + 2 * menu.padding + 2;
    }

    // The rectangle the menu may use: the screen. The click that opens it is in
    // the work area, and a menu that would run off an edge turns away from it,
    // so it never reaches the panel nor the screen's edge (MENU-DESK).
    readonly property rect workArea: Qt.rect(Screen.virtualX, Screen.virtualY,
                                            Screen.width, Screen.height)

    /// The point the menu was opened at, in screen pixels: the menu turns away
    /// from an edge around it.
    property point anchor: Qt.point(0, 0)

    /// Puts the window at the point (`gx`, `gy` are screen pixels) and shows
    /// the rows: a menu that would run off the right or the bottom edge turns
    /// back the other way, as Windows' does.
    function openAt(gx, gy) {
        anchor = Qt.point(gx, gy);

        // The size of the rows is only known once the menu has laid them out,
        // so the window comes up at the point with a first guess and is given
        // its real size and place as soon as the menu has it (fit()).
        width = Math.ceil(menu.implicitWidth);
        height = Math.ceil(menu.implicitHeight);
        window.x = gx;
        window.y = gy;

        visible = true;
        raise();
        requestActivate();
        menu.popup(0, 0);
        // Windows shows the menu with no row lit; the arrows start from the top
        // and not from whatever row was current when the menu was last open.
        menu.currentIndex = -1;
        menu.forceActiveFocus();
        Qt.callLater(window.fit);
    }

    /// The window takes the menu's real size and stands within the screen,
    /// turning back from the edges the menu would run off.
    function fit() {
        // The menu's own width, not the width it has in the window: a popup is
        // never wider than the window that holds it, so the window has to make
        // room for the menu first.
        const w = Math.ceil(menu.implicitWidth);
        const h = Math.ceil(menu.implicitHeight);
        if (w < 4 || h < 4) {
            return;
        }
        width = w;
        height = h;

        const area = window.workArea;
        let x = anchor.x;
        let y = anchor.y;
        if (x + w > area.x + area.width) {
            x = Math.max(area.x, anchor.x - w);
        }
        if (y + h > area.y + area.height) {
            y = Math.max(area.y, anchor.y - h);
        }
        window.x = x;
        window.y = y;
    }

    function close() {
        menu.close();
        visible = false;
    }

    // A click on another window closes the menu, as Windows' does.
    hideOnWindowDeactivate: true
    flags: Qt.WindowStaysOnTopHint
    backgroundHints: PlasmaCore.Types.NoBackground
    location: PlasmaCore.Types.Floating
    title: "aeroshell-desktop-menu"

    // The file's own children (the rows' components, the row data source) go
    // into a plain item: a dialog's default property is its mainItem, which is
    // the menu's host alone.
    default property alias contents: host.data

    mainItem: Item {
        id: host

        focus: true
        // The menu holds the focus and answers Esc, the arrows and Enter itself
        // (Qt Quick Controls' Menu walks its own rows); this is the window's way
        // in for Esc should the focus ever sit on the host instead.
        Keys.onEscapePressed: window.close()

        implicitWidth: menu.implicitWidth
        implicitHeight: menu.implicitHeight

        Connections {
            target: menu
            function onImplicitWidthChanged() { window.fit(); }
            function onImplicitHeightChanged() { window.fit(); }
        }


        Component {
            id: submenuComponent

            Menu {
                padding: 2
                // A window of the dialog's: Qt asks the compositor for a place at
                // the row that opens it, and the compositor turns it back at the
                // screen's edge (the desktop window could not be placed at all).
                // Qt puts a submenu's top at its row's top and the compositor cuts
                // it at the screen's work area, so near the bottom edge the "New"
                // menu loses its last rows: a popup window's place and size are
                // the compositor's (T62 round 2, see the report).
                popupType: Popup.Window
                delegate: DesktopMenuItem {}

                background: Rectangle {
                    color: MenuStyle.background(Style.family, Style.dark)
                    border.width: 1
                    border.color: MenuStyle.border(Style.family, Style.dark)
                }
            }
        }

        Menu {
            id: menu

            padding: 2

            // Esc, a click on another window and a row that was chosen close the
            // menu; the window it is drawn in goes with it.
            onClosed: window.visible = false

            // The menu is drawn *in* this window, not in a window of its own: a
            // menu popup that is a window takes the keys into that window, and
            // on Wayland nothing there ever gets the keyboard - Esc, the arrows
            // and Enter reached nothing (T62's rework). Drawn in the window, the
            // menu itself holds the focus, and Qt Quick Controls' Menu walks its
            // own rows: Up/Down, Enter, Right/Left and Esc.
            popupType: Popup.Item
            focus: true

            // A submenu is a Menu added inside its parent (Qt 6.8's MenuItem has
            // a read-only subMenu), and Qt builds the row for it from this
            // delegate - so it has to be the same row as every other one.
            delegate: DesktopMenuItem {}

            background: Rectangle {
                color: MenuStyle.background(Style.family, Style.dark)
                border.width: 1
                border.color: MenuStyle.border(Style.family, Style.dark)
            }
        }
    }
}
