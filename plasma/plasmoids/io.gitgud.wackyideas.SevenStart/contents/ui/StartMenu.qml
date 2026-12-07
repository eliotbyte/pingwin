/*
 *    SPDX-FileCopyrightText: 2026 eliotbyte <eliotbyte@proton.me>
 *
 *    SPDX-License-Identifier: GPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.aeroshell.style

/*
 * Windows' right click on Start: the menu of system tools (MENU-START), the one
 * Win+X opens too. Windows 10's list, in its order, and only the items that have
 * a real counterpart here - an item whose program is missing is left out rather
 * than shown greyed or pointing at nothing (T05). XP and 7 get the same menu:
 * their own right click menu is only "Open, Explore, Search, Properties".
 *
 * A PlasmaCore.Dialog, not a QML Menu: a popup of an item inside the panel
 * window is clipped to the panel there (40 px high), so the menu has to be a
 * window of its own, as Plasma's own dialogs are. The rows are ours
 * (StartMenuRow), so it is a flat Windows list with separators; the power items
 * open in a second column beside the arrow, inside the same window - a second
 * dialog would take the focus from the first one and close it.
 */
Item {
    id: startMenu

    // The applet (main.qml): runCommand() starts a program, showMenu() opens
    // Start, availablePrograms says what is installed. The session the power
    // items ask for a log out, a restart and the like (SessionManagement).
    required property QtObject appletRoot
    required property QtObject session

    // What Windows 10 and 11 call the same items differently (glossary.md):
    // 10 says "Apps and Features" and "Command Prompt", 11 "Installed apps"
    // and "Terminal", and XP and 7 keep 11's wording for the first one.
    readonly property bool style10: Style.family === "10"
    readonly property bool styleXP7: Style.family === "xp" || Style.family === "7"

    readonly property var available: appletRoot ? appletRoot.availablePrograms : ({})
    readonly property bool powerOpen: powerDialog.visible

    // The menu's colours, from the style (COL-003): a light menu with black
    // text in the light styles, the dark one of XP's night mode. 10 and 11 are
    // light in our styles and stay light.
    readonly property color backgroundColor: Style.colours["start.menu.background"]

    // Wide enough for the longest item - "Shut down or sign out" with its arrow.
    readonly property int menuWidth: Math.max(Math.round(Kirigami.Units.gridUnit * 18),
                                              menuColumn.implicitWidth)

    function installed(name) {
        return !!(available && available[name]);
    }

    // What a column of rows needs, summed from the rows themselves. A column's
    // implicitHeight is only as fresh as its last layout pass, and a dialog
    // takes its mainItem's size once, when it is shown: a stale 0 there is a
    // 0-pixel window and "trying to show an empty dialog" in the journal, which
    // is what the first right click after a shell start got. A row's
    // implicitHeight is a plain binding, so this sum is right at any time.
    function columnHeight(column) {
        let height = 0;
        for (let i = 0; i < column.children.length; ++i) {
            const row = column.children[i];
            if (row.visible) {
                height += row.implicitHeight;
            }
        }
        return height;
    }

    // The keyboard: Windows' Win+X menu moves the highlight with the arrows,
    // Enter opens the row, Right opens "Shut down or sign out" and Left closes
    // it again (MENU-START, KEY-010). -1 is no row: nothing is highlighted
    // until a key is pressed, as in Windows.
    property int currentRow: -1
    property int powerRow: -1

    // The rows the keyboard can be on, as the column lays them out now.
    function rows(column) {
        const list = [];
        for (let i = 0; i < column.children.length; ++i) {
            const row = column.children[i];
            if (row.visible && !row.separator) {
                list.push(row);
            }
        }
        return list;
    }
    // The highlight of one row at a time; -1 leaves every row unlit.
    function markCurrent(column, index) {
        const list = rows(column);
        for (let i = 0; i < list.length; ++i) {
            list[i].current = i === index;
        }
        return list.length;
    }
    function activateCurrent(column, index) {
        const list = rows(column);
        if (index >= 0 && index < list.length) {
            list[index].clicked();
        }
    }

    // Above the Start button, its left edge where the button's is. The dialog
    // knows its height only once its column is laid out, so it is placed twice.
    property int anchorX: 0
    property int anchorY: 0
    function showAt(globalX, globalY) {
        powerDialog.visible = false;
        anchorX = globalX;
        anchorY = globalY;
        currentRow = -1;
        powerRow = -1;
        markCurrent(menuColumn, -1);
        markCurrent(powerColumn, -1);
        if (appletRoot) {
            appletRoot.refreshUpdates();
        }
        if (menuFocus.implicitHeight <= 0) {
            return; // no item has a program on this system: nothing to show
        }
        menuDialog.reposition();
        menuDialog.visible = true;
        Qt.callLater(() => menuDialog.reposition());
    }
    function hide() {
        powerDialog.visible = false;
        menuDialog.visible = false;
        menuDialog.hideOnWindowDeactivate = true;
        currentRow = -1;
        powerRow = -1;
    }

    // The four power items beside the arrow - what Windows opens from "Shut
    // down or sign out".
    function openPower() {
        if (powerDialog.visible) {
            powerDialog.visible = false;
            return;
        }
        powerRow = -1;
        markCurrent(powerColumn, -1);
        menuDialog.hideOnWindowDeactivate = false;
        powerDialog.reposition();
        powerDialog.visible = true;
        Qt.callLater(() => powerDialog.reposition());
    }

    PlasmaCore.Dialog {
        id: menuDialog

        visible: false
        flags: Qt.WindowStaysOnTopHint | Qt.Dialog
        hideOnWindowDeactivate: true
        location: PlasmaCore.Types.Floating
        // A solid background (the number TasksMenu assigns too): the menu sits
        // on the taskbar, not on a blurred desktop. PlasmaCore.Types has no name
        // for it and a plain number in a binding is no enum value.
        Component.onCompleted: backgroundHints = 2

        function reposition() {
            menuDialog.x = startMenu.anchorX;
            menuDialog.y = startMenu.anchorY - menuDialog.height;
        }
        onHeightChanged: if (visible) reposition()
        onVisibleChanged: if (!visible) startMenu.hide()

        mainItem: FocusScope {
            id: menuFocus
            focus: true

            // The menu paints its own background, as the jump list does: the
            // dialog's Plasma background and Kirigami's colours here are the
            // panel's (dark in the 7 style), not a menu's.
            implicitWidth: startMenu.menuWidth
            implicitHeight: startMenu.columnHeight(menuColumn)

            // The power column keeps the focus in this window while it is open
            // (see powerDialog below), so one handler serves both columns.
            Keys.onPressed: event => {
                const power = startMenu.powerOpen;
                const column = power ? powerColumn : menuColumn;
                const count = startMenu.rows(column).length;
                let index = power ? startMenu.powerRow : startMenu.currentRow;
                if (count === 0) {
                    return;
                }
                switch (event.key) {
                case Qt.Key_Escape:
                    event.accepted = true;
                    if (power) {
                        powerDialog.visible = false;
                    } else {
                        startMenu.hide();
                    }
                    return;
                case Qt.Key_Right:
                    event.accepted = true;
                    if (!power) {
                        startMenu.openPower();
                        startMenu.powerRow = -1;
                        startMenu.markCurrent(powerColumn, -1);
                    }
                    return;
                case Qt.Key_Left:
                    event.accepted = true;
                    if (power) {
                        powerDialog.visible = false;
                    }
                    return;
                case Qt.Key_Up:
                    index = index <= 0 ? count - 1 : index - 1;
                    break;
                case Qt.Key_Down:
                    index = index + 1 >= count ? 0 : index + 1;
                    break;
                case Qt.Key_Home:
                    index = 0;
                    break;
                case Qt.Key_End:
                    index = count - 1;
                    break;
                case Qt.Key_Return:
                case Qt.Key_Enter:
                    event.accepted = true;
                    startMenu.activateCurrent(column, index);
                    if (!startMenu.powerOpen) {
                        startMenu.currentRow = -1;
                        startMenu.markCurrent(menuColumn, -1);
                    } else if (startMenu.powerOpen !== power) {
                        // "Shut down or sign out" was the row: the power
                        // column is up now and nothing in it is chosen yet.
                        startMenu.powerRow = -1;
                        startMenu.markCurrent(powerColumn, -1);
                    }
                    return;
                default:
                    return;
                }
                event.accepted = true;
                if (startMenu.powerOpen) {
                    startMenu.powerRow = index;
                    startMenu.markCurrent(powerColumn, index);
                } else {
                    startMenu.currentRow = index;
                    startMenu.markCurrent(menuColumn, index);
                }
            }

            // Sized from the item, not `anchors.fill: parent`: a child that
            // fills a parent whose size comes from its children is the anchor
            // loop Qt warns about.
            Rectangle {
                width: menuFocus.width
                height: menuFocus.height
                color: startMenu.backgroundColor
            }

            Column {
                id: menuColumn
                width: startMenu.menuWidth
                height: menuFocus.implicitHeight

                StartMenuRow {
                    width: menuColumn.width
                    text: startMenu.style10 ? i18n("Apps and Features") : i18n("Installed apps")
                    visible: startMenu.installed("plasma-discover")
                    onClicked: {
                        startMenu.hide();
                        startMenu.appletRoot.runCommand("plasma-discover --mode Installed");
                    }
                }

                StartMenuRow {
                    width: menuColumn.width
                    text: i18n("Power Options")
                    visible: startMenu.installed("kcm_powerdevilprofilesconfig")
                    onClicked: {
                        startMenu.hide();
                        startMenu.appletRoot.runCommand("kcmshell6 kcm_powerdevilprofilesconfig");
                    }
                }

                StartMenuRow {
                    width: menuColumn.width
                    text: i18n("System")
                    visible: startMenu.installed("kinfocenter")
                    onClicked: {
                        startMenu.hide();
                        startMenu.appletRoot.runCommand("kinfocenter");
                    }
                }

                StartMenuRow {
                    width: menuColumn.width
                    text: i18n("Network Connections")
                    visible: startMenu.installed("kcm_networkmanagement")
                    onClicked: {
                        startMenu.hide();
                        startMenu.appletRoot.runCommand("kcmshell6 kcm_networkmanagement");
                    }
                }

                StartMenuRow {
                    width: menuColumn.width
                    text: i18n("Disk Management")
                    visible: startMenu.installed("partitionmanager")
                    onClicked: {
                        startMenu.hide();
                        startMenu.appletRoot.runCommand("partitionmanager");
                    }
                }

                StartMenuRow {
                    width: menuColumn.width
                    text: startMenu.style10 ? i18n("Command Prompt") : i18n("Terminal")
                    visible: startMenu.installed("konsole")
                    onClicked: {
                        startMenu.hide();
                        startMenu.appletRoot.runCommand("konsole");
                    }
                }

                StartMenuRow {
                    width: menuColumn.width
                    separator: true
                }

                StartMenuRow {
                    width: menuColumn.width
                    text: startMenu.styleXP7 ? i18n("Start Task Manager") : i18n("Task Manager")
                    visible: startMenu.installed("plasma-systemmonitor")
                    onClicked: {
                        startMenu.hide();
                        startMenu.appletRoot.runCommand("plasma-systemmonitor");
                    }
                }

                StartMenuRow {
                    width: menuColumn.width
                    text: startMenu.styleXP7 ? i18n("Control Panel") : i18n("Settings")
                    visible: startMenu.installed("systemsettings")
                    onClicked: {
                        startMenu.hide();
                        startMenu.appletRoot.runCommand("systemsettings");
                    }
                }

                StartMenuRow {
                    width: menuColumn.width
                    text: i18n("File Explorer")
                    visible: startMenu.installed("dolphin")
                    onClicked: {
                        startMenu.hide();
                        startMenu.appletRoot.runCommand("dolphin");
                    }
                }

                StartMenuRow {
                    width: menuColumn.width
                    text: i18n("Search")
                    onClicked: {
                        startMenu.hide();
                        startMenu.appletRoot.showMenu();
                    }
                }

                StartMenuRow {
                    width: menuColumn.width
                    text: i18n("Run")
                    visible: startMenu.installed("krunner")
                    onClicked: {
                        startMenu.hide();
                        startMenu.appletRoot.runCommand("krunner");
                    }
                }

                StartMenuRow {
                    width: menuColumn.width
                    separator: true
                }

                StartMenuRow {
                    id: powerItem
                    width: menuColumn.width
                    // Windows' arrow of a submenu.
                    text: i18n("Shut down or sign out") + "   ›"
                    onClicked: startMenu.openPower()
                }

                StartMenuRow {
                    width: menuColumn.width
                    text: i18n("Desktop")
                    onClicked: {
                        startMenu.hide();
                        startMenu.appletRoot.showDesktop();
                    }
                }

                StartMenuRow {
                    width: menuColumn.width
                    separator: true
                }

                // Windows' last item: the property sheet, on its Start Menu
                // tab (ST-015). XP and 7 call it "Properties", 10 and 11 have
                // no such item and we add it after their own list (CONS-009).
                StartMenuRow {
                    width: menuColumn.width
                    text: startMenu.styleXP7 ? i18n("Properties") : i18n("Start menu settings")
                    onClicked: {
                        startMenu.hide();
                        startMenu.appletRoot.openStartProperties();
                    }
                }
            }
        }
    }

    // The power items, a second window beside the arrow, its top level with the
    // item's - Windows shows them the same way. A second dialog takes the
    // focus from the first, and a dialog with hideOnWindowDeactivate closes on
    // that, so the menu stops hiding itself while the power items are open.
    PlasmaCore.Dialog {
        id: powerDialog
        visible: false
        flags: Qt.WindowStaysOnTopHint | Qt.Dialog
        hideOnWindowDeactivate: true
        location: PlasmaCore.Types.Floating
        Component.onCompleted: backgroundHints = 2

        function reposition() {
            powerDialog.x = startMenu.anchorX + startMenu.menuWidth;
            // Level with the arrow, but wholly above the panel like the menu.
            powerDialog.y = Math.min(startMenu.anchorY - menuDialog.height + powerItem.y,
                                     startMenu.anchorY - powerDialog.height);
        }
        onVisibleChanged: {
            if (!visible) {
                menuDialog.hideOnWindowDeactivate = true;
            }
        }

        mainItem: FocusScope {
            implicitWidth: startMenu.menuWidth
            implicitHeight: startMenu.columnHeight(powerColumn)

            Rectangle {
                width: parent.width
                height: parent.height
                color: startMenu.backgroundColor
            }

            Column {
                id: powerColumn
                width: startMenu.menuWidth
                height: parent.height

                StartMenuRow {
                    width: powerColumn.width
                    text: i18n("Sign out")
                    visible: startMenu.session.canLogout
                    onClicked: {
                        startMenu.hide();
                        startMenu.session.requestLogout();
                    }
                }
                StartMenuRow {
                    width: powerColumn.width
                    text: i18n("Sleep")
                    visible: startMenu.session.canSuspend
                    onClicked: {
                        startMenu.hide();
                        startMenu.session.requestSuspend();
                    }
                }
                StartMenuRow {
                    width: powerColumn.width
                    text: i18n("Shut down")
                    visible: startMenu.session.canShutdown
                    onClicked: {
                        startMenu.hide();
                        startMenu.session.requestShutdown();
                    }
                }
                StartMenuRow {
                    width: powerColumn.width
                    text: i18n("Restart")
                    visible: startMenu.session.canReboot
                    onClicked: {
                        startMenu.hide();
                        startMenu.session.requestReboot();
                    }
                }
                // T23: install the updates waiting for the next boot, then
                // shut down or restart (UPD-002), only while there are any.
                StartMenuRow {
                    width: powerColumn.width
                    text: i18n("Update and shut down")
                    visible: startMenu.appletRoot.updatesReady && startMenu.session.canShutdown
                    onClicked: {
                        startMenu.hide();
                        startMenu.appletRoot.updateThenPower(false);
                    }
                }
                StartMenuRow {
                    width: powerColumn.width
                    text: i18n("Update and restart")
                    visible: startMenu.appletRoot.updatesReady && startMenu.session.canReboot
                    onClicked: {
                        startMenu.hide();
                        startMenu.appletRoot.updateThenPower(true);
                    }
                }
            }
        }
    }
}
