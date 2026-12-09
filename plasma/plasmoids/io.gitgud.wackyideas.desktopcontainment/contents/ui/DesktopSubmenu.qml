/*
    SPDX-FileCopyrightText: 2026 eliotbyte <eliotbyte@proton.me>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls

import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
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

    /// The submenu this menu has open, if any: a window of its own.
    property var openSubmenu: null

    /// The menu this one was opened from as its submenu, or null for a menu of
    /// the desktop itself. A submenu takes its menu down with it when one of
    /// its rows is chosen.
    property var owner: null

    /// The menu this one stands beside, as a rectangle in screen pixels; empty
    /// when it opened at a click. A submenu stands at its menu's edge and not
    /// at a point.
    property rect parentRect: Qt.rect(0, 0, 0, 0)

    /// True while this submenu is taken down and its menu stays.
    property bool dismissing: false

    /// A submenu of this menu: a menu of its own, and a window of its own -
    /// a menu drawn inside this window is cut off by it.
    ///
    /// A window of **ours**, since T77, and not one Qt opens: Qt puts a
    /// cascading submenu's top at its row's top and a popup window's place is
    /// the compositor's, which cuts the rows that do not fit above the work
    /// area. Here `openBeside()` puts it at the row's top and lifts it whole
    /// when its last row would go under the panel, as Windows does.
    function addSubmenu(title) {
        if (!submenuWindowComponent) {
            submenuWindowComponent = Qt.createComponent(Qt.resolvedUrl("DesktopSubmenu.qml"));
        }
        const sub = submenuWindowComponent.createObject(null);
        sub.owner = window;
        sub.title = title;
        return sub;
    }

    /// The window a submenu is made from; made once and kept.
    property Component submenuWindowComponent: null

    /// Opens the submenu of `row`, if it is not open already: at the row's top,
    /// against this menu's edge.
    function showSubmenuOf(row, keyboard) {
        const sub = row.submenuWindow;
        hoverDelay.stop();
        if (!sub || (window.openSubmenu === sub && sub.visible)) {
            return;
        }
        window.hideSubmenus();
        window.openSubmenu = sub;
        const p = row.mapToGlobal(0, 0);
        sub.openBeside(Qt.rect(window.x, window.y, window.width, window.height), Math.round(p.y));
        if (keyboard) {
            // From the keyboard the first row comes up lit, as in Windows.
            sub.menu.currentIndex = 0;
        }
    }

    /// The pointer came to a row or left it. Windows waits a moment before a
    /// submenu comes or goes, so the pointer may cut a corner on its way in.
    function rowHovered(row, hovered) {
        if (hovered) {
            hoverDelay.row = row;
            hoverDelay.restart();
        } else if (hoverDelay.row === row) { // the next row may have come first
            hoverDelay.stop();
        }
    }

    /// Takes the submenu this menu has open down; the menu itself stays.
    function hideSubmenus() {
        const sub = window.openSubmenu;
        window.openSubmenu = null;
        if (sub) {
            sub.dismiss();
        }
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

    // The screen without the panel: what a submenu is lifted above, so that its
    // last row is not under the taskbar. Qt Quick's `desktopAvailableHeight` is
    // the screen on Wayland (which has no work area), so it is the applet's own
    // available rectangle that says where the panel is (T77).
    readonly property int workBottom: Plasmoid.availableScreenRect.y
                                      + Plasmoid.availableScreenRect.height

    /// The point the menu was opened at, in screen pixels: the menu turns away
    /// from an edge around it.
    property point anchor: Qt.point(0, 0)

    /// Puts the window at the point (`gx`, `gy` are screen pixels) and shows
    /// the rows: a menu that would run off the right or the bottom edge turns
    /// back the other way, as Windows' does.
    function openAt(gx, gy) {
        window.parentRect = Qt.rect(0, 0, 0, 0);
        window.anchor = Qt.point(gx, gy);

        // The size of the rows is only known once the menu has laid them out,
        // so the window comes up at the point with a first guess and is given
        // its real size and place as soon as the menu has it (fit()).
        width = Math.ceil(menu.implicitWidth);
        height = Math.ceil(menu.implicitHeight);
        window.x = gx;
        window.y = gy;

        window.present();
    }

    /// Shows this menu as the submenu of `rect` (screen pixels), at the row
    /// whose top is `rowTop`: at that menu's right edge, lifted whole above the
    /// panel when its last row would go under it (T77).
    function openBeside(rect, rowTop) {
        window.parentRect = rect;
        window.anchor = Qt.point(rect.x + rect.width, rowTop);

        width = Math.ceil(menu.implicitWidth);
        height = Math.ceil(menu.implicitHeight);
        window.x = window.anchor.x;
        window.y = rowTop;

        window.present();
    }

    /// Brings the window up, gives it the keys and lights no row: the way a
    /// menu comes up in Windows.
    function present() {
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
        const parent = window.parentRect;
        let x = window.anchor.x;
        let y = window.anchor.y;

        if (parent.width > 0) {
            // A submenu: at its menu's right edge, or at its left one when it
            // would run off that way, and lifted whole so that its last row is
            // not under the panel - it may overlap the menu it came from, as
            // in Windows.
            if (x + w > area.x + area.width) {
                x = parent.x - w;
            }
            if (y + h > window.workBottom) {
                y = Math.max(area.y, window.workBottom - h);
            }
        } else {
            if (x + w > area.x + area.width) {
                x = Math.max(area.x, window.anchor.x - w);
            }
            if (y + h > area.y + area.height) {
                y = Math.max(area.y, window.anchor.y - h);
            }
        }
        window.x = x;
        window.y = y;
    }

    /// Takes the submenu of this menu and, unless the menu itself is going
    /// down, its own menu with it: a row of a submenu was chosen, so the whole
    /// menu closes as it does in Windows.
    function close() {
        if (!visible && !menu.visible) {
            window.dismissing = false;
            return;
        }
        const parent = window.owner;
        window.hideSubmenus();
        menu.close();
        visible = false;
        if (parent && !window.dismissing) {
            parent.close();
        }
        window.dismissing = false;
    }

    /// Takes this menu down and leaves the menu it belongs to open: the
    /// pointer has left it, or another row has taken its place.
    function dismiss() {
        window.dismissing = true;
        close();
        if (window.owner) {
            window.owner.raise();
            window.owner.requestActivate();
            window.owner.menu.forceActiveFocus();
        }
    }

    // A menu is a window of its own, and so is each submenu: a click moves the
    // active window between them, which is not a click on something else. So
    // the dialog does not hide itself on deactivation; `checkDeactivated()`
    // tells the other window of the menu from everything else (T77).
    hideOnWindowDeactivate: false
    flags: Qt.WindowStaysOnTopHint
    backgroundHints: PlasmaCore.Types.NoBackground
    location: PlasmaCore.Types.Floating
    title: "aeroshell-desktop-menu"

    onActiveChanged: {
        if (!active) {
            deactivateCheck.restart();
        }
    }

    // Wayland makes the other window of the menu active a moment after this one
    // loses it, so the check waits (the Timer in the host item below) and then
    // looks at both windows.

    /// Nothing is active any more: close the menu, unless the other window of
    /// this menu has the active window - the submenu this one has open, or the
    /// menu a submenu came from. A click on anything else closes it.
    function checkDeactivated() {
        if (active) {
            return;
        }
        const other = window.owner ? window.owner : window.openSubmenu;
        if (other && other.active) {
            return;
        }
        close();
    }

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

        Timer {
            id: hoverDelay

            property var row: null

            interval: 200
            onTriggered: {
                if (!row || !window.visible) {
                    return;
                }
                if (row.submenuWindow) {
                    window.showSubmenuOf(row, false);
                } else if (window.openSubmenu) {
                    window.hideSubmenus();
                }
            }
        }

        // Esc takes one level down, Left leaves a submenu.
        Shortcut {
            sequence: "Esc"
            onActivated: window.owner ? window.owner.hideSubmenus() : window.close()
        }
        Shortcut {
            sequence: "Left"
            enabled: window.owner !== null
            onActivated: window.owner.hideSubmenus()
        }

        Timer {
            id: deactivateCheck

            interval: 150
            onTriggered: window.checkDeactivated()
        }

        Connections {
            target: menu
            function onImplicitWidthChanged() { window.fit(); }
            function onImplicitHeightChanged() { window.fit(); }
        }


        Menu {
            id: menu

            padding: 2
            closePolicy: Popup.NoAutoClose // Esc: the shortcut above

            // Esc, a click on another window and a row that was chosen close the
            // menu; the window it is drawn in goes with it, and the menu it came
            // from when it was a submenu.
            onClosed: {
                if (window.visible) {
                    window.close();
                }
            }

            // The menu is drawn *in* this window, not in a window of its own: a
            // menu popup that is a window takes the keys into that window, and
            // on Wayland nothing there ever gets the keyboard - Esc, the arrows
            // and Enter reached nothing (T62's rework). Drawn in the window, the
            // menu itself holds the focus, and Qt Quick Controls' Menu walks its
            // own rows: Up/Down, Enter, Right/Left and Esc.
            popupType: Popup.Item
            focus: true

            // A submenu is a window of its own since T77 (addSubmenu() below),
            // whose rows are made the same way as this menu's, so the delegate
            // is the same row as every other one.
            delegate: DesktopMenuItem {}

            background: Rectangle {
                color: MenuStyle.background(Style.family, Style.dark)
                border.width: 1
                border.color: MenuStyle.border(Style.family, Style.dark)
            }
        }
    }
}
