/*
 *    SPDX-FileCopyrightText: 2026 eliotbyte <eliotbyte@proton.me>
 *
 *    SPDX-License-Identifier: GPL-2.0-or-later
 */

import QtQuick

import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras 2.0 as PlasmaExtras
import org.kde.plasma.plasmoid

/*
 * The menu of a window, as Windows has it (MENU-WIN): "Restore, Move, Size,
 * Minimize, Maximize, Close". It is what a Shift+right click on a task button
 * shows, and the same list Windows puts behind Alt+Space and behind a click on
 * the window's icon. Items that cannot be used right now are greyed out - a
 * maximized window has no "Maximize" and cannot be moved or resized.
 *
 * Task.qml creates one per task button and gives it the task; the actions are
 * the ones Plasma's own task menu calls (taskManager.request*).
 */
PlasmaExtras.Menu {
    id: windowMenu

    // The task button this menu belongs to (Task.qml), and what it needs from
    // there: the model of the task and the task manager.
    property Item taskItem
    property var modelIndex
    property var taskManager

    readonly property var taskModel: taskItem ? taskItem.model : null

    visualParent: taskItem
    placement: {
        if (Plasmoid.location === PlasmaCore.Types.LeftEdge) {
            return PlasmaExtras.Menu.RightPosedTopAlignedPopup;
        } else if (Plasmoid.location === PlasmaCore.Types.TopEdge) {
            return PlasmaExtras.Menu.BottomPosedLeftAlignedPopup;
        } else if (Plasmoid.location === PlasmaCore.Types.RightEdge) {
            return PlasmaExtras.Menu.LeftPosedTopAlignedPopup;
        }
        return PlasmaExtras.Menu.TopPosedLeftAlignedPopup;
    }

    PlasmaExtras.MenuItem {
        // Un-maximizing and un-minimizing are both "restore"; a window that is
        // neither has nothing to restore.
        text: i18n("&Restore")
        enabled: windowMenu.taskModel
                 && (windowMenu.taskModel.IsMaximized || windowMenu.taskModel.IsMinimized)
        onClicked: {
            if (windowMenu.taskModel.IsMinimized) {
                taskManager.requestToggleMinimized(modelIndex);
            } else if (windowMenu.taskModel.IsMaximized) {
                taskManager.requestToggleMaximized(modelIndex);
            }
        }
    }

    PlasmaExtras.MenuItem {
        text: i18n("&Move")
        // A maximized window cannot be moved or sized in Windows, and its menu
        // greys both; KWin would still say the window is movable.
        enabled: windowMenu.taskModel && windowMenu.taskModel.IsMovable
                 && !windowMenu.taskModel.IsMaximized
        onClicked: taskManager.requestMove(modelIndex)
    }

    PlasmaExtras.MenuItem {
        text: i18n("&Size")
        enabled: windowMenu.taskModel && windowMenu.taskModel.IsResizable
                 && !windowMenu.taskModel.IsMaximized
        onClicked: taskManager.requestResize(modelIndex)
    }

    PlasmaExtras.MenuItem {
        text: i18n("Mi&nimize")
        enabled: windowMenu.taskModel && windowMenu.taskModel.IsMinimizable
        onClicked: taskManager.requestToggleMinimized(modelIndex)
    }

    PlasmaExtras.MenuItem {
        text: i18n("Ma&ximize")
        enabled: windowMenu.taskModel && windowMenu.taskModel.IsMaximizable
                 && !windowMenu.taskModel.IsMaximized
        onClicked: taskManager.requestToggleMaximized(modelIndex)
    }

    PlasmaExtras.MenuItem {
        separator: true
    }

    PlasmaExtras.MenuItem {
        // Windows puts the key that does the same thing next to it; a tab is
        // where a QMenu splits the text and its shortcut column.
        text: i18n("&Close") + "\tAlt+F4"
        enabled: windowMenu.taskModel && windowMenu.taskModel.IsClosable
        onClicked: taskManager.requestClose(modelIndex)
    }
}
