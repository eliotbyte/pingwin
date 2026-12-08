/*
    SPDX-FileCopyrightText: 2026 eliotbyte <eliotbyte@proton.me>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

import org.aeroshell.style

// The menu of the desktop's own icons (T52), in the face the desktop menu
// already has (MENU-TRASH, T06): one menu per icon, its rows made when it
// opens, because "Empty Recycle Bin" is grey while the bin is empty.
DesktopSubmenu {
    id: menu

    /// "trash" or "computer".
    property string kind: "trash"
    /// Whether the Recycle Bin holds anything: Windows greys the row if not.
    property bool trashEmpty: true

    signal openRequested()
    signal emptyTrashRequested()
    signal createShortcutRequested()
    signal renameRequested()
    signal propertiesRequested()

    property Component rowComponent: Component {
        DesktopMenuItem {}
    }

    property Component separatorComponent: Component {
        DesktopMenuSeparator {}
    }

    function separatorIn(parentMenu) {
        parentMenu.addItem(separatorComponent.createObject(null));
    }

    function rowIn(parentMenu, text, options) {
        const row = rowComponent.createObject(null);
        row.text = text;
        if (options) {
            if (options.bold !== undefined) {
                row.boldText = options.bold;
            }
            if (options.enabled !== undefined) {
                row.enabled = options.enabled;
            }
            if (options.trigger) {
                row.triggered.connect(options.trigger);
            }
        }
        parentMenu.addItem(row);
        return row;
    }

    function build() {
        while (menu.count > 0) {
            menu.removeItem(menu.itemAt(0));
        }

        // MENU-002: the action of a double click is the one in bold.
        rowIn(menu, i18n("Open"), {bold: true, trigger: () => menu.openRequested()});

        if (menu.kind === "trash") {
            separatorIn(menu);
            rowIn(menu, i18n("Empty Recycle Bin"), {enabled: !menu.trashEmpty,
                                                  trigger: () => menu.emptyTrashRequested()});
        } else {
            // Windows' "Manage" (Управление) opens Computer Management. It is
            // here while the system has a window that answers it.
            if (menu.manageAvailable) {
                rowIn(menu, i18n("Manage"), {trigger: () => menu.manageRequested()});
            }
            // "Map network drive…" is not here: nothing on this system makes
            // one (the task allows leaving it out).
        }

        // MENU-TRASH's own group, and Windows' of the computer: a shortcut to
        // the icon and its name, which the desktop keeps in its settings
        // (DesktopIcons.qml) - Windows renames the two icons the same way.
        separatorIn(menu);
        rowIn(menu, i18n("Create shortcut"), {trigger: () => menu.createShortcutRequested()});
        rowIn(menu, i18n("Rename"), {trigger: () => menu.renameRequested()});

        separatorIn(menu);
        rowIn(menu, i18n("Properties"), {trigger: () => menu.propertiesRequested()});
    }

    /// Whether the system has a window for "Manage".
    property bool manageAvailable: false
    signal manageRequested()
}
