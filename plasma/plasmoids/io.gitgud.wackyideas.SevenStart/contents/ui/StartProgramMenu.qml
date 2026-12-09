// SPDX-License-Identifier: GPL-2.0-or-later

// The menu of a right click on a program in the Start menu (ST-008, T54), the
// same in every layout: StartProgramMenu is opened from the row that was
// clicked, with what that row knows about itself, and asks the applet
// (main.qml) to do what the item says. The items and their wording per style
// are code/programmenu.js; this file draws them.
//
// Like PlacesMenu.qml it is a window of its own - a menu drawn inside the Start
// menu's window is cut off by that window - and it keeps the Start menu it came
// out of from taking the menu's appearance for a click outside itself
// (`owner.hideOnWindowDeactivate`).
//
// "Дополнительно" opens its rows in a second column that the window makes room
// for when it appears: a Wayland window keeps the size it appeared with, so a
// window that grew on the click would stay as it was (the same trap as the
// cascades of PlacesMenu.qml).
pragma ComponentBehavior: Bound

import QtQuick

import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.aeroshell.style

import "code/programmenu.js" as ProgramMenu

PlasmaCore.Dialog {
    id: menu

    // The Start menu window this menu came out of.
    property var owner: null
    // The row of the Start menu the click was on.
    property var anchorItem: null
    // SevenStart itself (main.qml): the pinning of the taskbar, the frequent
    // list's "Удалить из этого списка", "Удалить" and the program's folder.
    property var host: null
    // The Start menu's favourites model (Kicker.AppsModel).
    property var favoritesModel: null

    // What the clicked row is: {favoriteId, url, name, icon, launch, favorite,
    // pinStart, pinTask, pinnedToTaskbar, frequent, location, uninstall}.
    property var info: ({})
    property var rows: []

    // The colours of the menu that opened this one - the Start menu's own, so a
    // popup looks like the menu it belongs to: {background, text, separator,
    // highlight, highlightText, border}.
    property var theme: ({
        background: Kirigami.Theme.backgroundColor,
        text: Kirigami.Theme.textColor,
        separator: Kirigami.Theme.disabledTextColor,
        highlight: Kirigami.Theme.highlightColor,
        highlightText: Kirigami.Theme.highlightedTextColor,
        border: Kirigami.Theme.disabledTextColor
    })

    readonly property string family: Style.family
    readonly property bool xp: family === "xp"
    readonly property bool windows10: family === "10" || family === "11"
    readonly property int rowHeight: windows10 ? 30 : (xp ? 22 : 24)
    readonly property int frameMargin: 3
    // The room a row's text has beside its 8 px inset and in front of the
    // submenu's arrow, and the frame on both sides.
    readonly property int minWidth: windows10 ? 220 : 180

    // XP's menus are Tahoma, the later ones the desktop's own font; a
    // PlasmaCore.Dialog has no font of its own, so every row takes this one.
    readonly property font menuFont: xp ? Qt.font({ family: "Tahoma", pixelSize: 11 })
                                        : Qt.font({ family: Kirigami.Theme.defaultFont.family,
                                                    pixelSize: Kirigami.Theme.defaultFont.pixelSize })

    // At the pointer. A Start menu that is a window of its own (see openFor)
    // gets the menu made a window of its window instead, and PlasmaQuick puts
    // it beside the row.
    location: PlasmaCore.Types.Floating
    flags: Qt.WindowStaysOnTopHint
    backgroundHints: PlasmaCore.Types.NoBackground
    // The menu must not take the row's click: a click outside it closes the
    // Start menu, as Windows' menus do, and the owner is told below.
    hideOnWindowDeactivate: false
    title: "pingwin-start-program-menu"

    readonly property real screenWidth: Screen.width
    readonly property real screenHeight: Screen.height

    // The row whose submenu is open, if any (its index).
    property int openSubIndex: -1
    // The row the arrows are on (Windows' menus are walked with the keys).
    property int currentIndex: -1
    readonly property var subRow: openSubIndex >= 0 && openSubIndex < rows.length ? rows[openSubIndex] : null
    readonly property bool hasSubmenu: {
        for (const row of rows) {
            if (row.submenu && row.submenu.length > 0) {
                return true;
            }
        }
        return false;
    }

    // The size of the window is taken before it is shown: a Wayland window
    // keeps the size it appeared with.
    function measuredWidth() {
        let widest = 0;
        for (const row of rows) {
            if (row.type === "separator" || !row.text) {
                continue;
            }
            metrics.text = row.text;
            widest = Math.max(widest, metrics.advanceWidth);
        }
        return Math.max(minWidth, Math.ceil(widest) + 8 + 20 + 2 * frameMargin + 8);
    }

    function submenuWidth() {
        let widest = 0;
        for (const row of rows) {
            if (!row.submenu) {
                continue;
            }
            for (const sub of row.submenu) {
                if (!sub.text) {
                    continue;
                }
                metrics.text = sub.text;
                widest = Math.max(widest, metrics.advanceWidth);
            }
        }
        return Math.max(minWidth, Math.ceil(widest) + 2 * frameMargin + 8);
    }

    // The y of a row of the item column, from the top of the window: the
    // submenu's column is put at its own row's top.
    function rowTop(index) {
        let y = frameMargin;
        for (let i = 0; i < index && i < rows.length; ++i) {
            y += rows[i].type === "separator" ? 7 : rowHeight;
        }
        return y;
    }

    function measuredHeight() {
        let height = 2 * frameMargin;
        for (const row of rows) {
            height += row.type === "separator" ? 7 : rowHeight;
        }
        return height;
    }

    function submenuHeight() {
        let height = 2 * frameMargin;
        for (const sub of (subRow ? subRow.submenu : [])) {
            height += sub.type === "separator" ? 7 : rowHeight;
        }
        return height;
    }

    // The width of the item column and of the "Дополнительно" column, taken
    // once per opening: they are measured, so they cannot be bound - the
    // measurement writes the metrics' text, and a binding over that loops.
    property int columnWidth: minWidth
    property int submenuColumnWidth: minWidth

    function placeAt(gx, gy) {
        columnWidth = measuredWidth();
        submenuColumnWidth = hasSubmenu ? submenuWidth() : 0;
        // The window makes room for the submenu's column whether it is open or
        // not: it cannot grow after it has appeared.
        width = columnWidth + (hasSubmenu ? submenuColumnWidth + 2 : 0);
        height = measuredHeight();
        x = (gx + width <= screenWidth) ? gx : Math.max(0, gx - width);
        y = (gy + height <= screenHeight) ? gy : Math.max(0, gy - height);
    }

    // The items of this menu for a row of the Start menu (code/programmenu.js).
    function openFor(newInfo, anchor, gx, gy) {
        info = newInfo;
        // Which style's items these are (code/programmenu.js): the style in
        // force, whatever layout of the Start menu is drawn in it.
        info.family = family;
        anchorItem = anchor;
        openSubIndex = -1;
        currentIndex = -1;
        rows = ProgramMenu.items(i18n, info);
        placeAt(gx, gy);

        if (owner && ("hideOnWindowDeactivate" in owner)) {
            // The Start menu stays up while its menu is open, as Windows' does.
            owner.hideOnWindowDeactivate = false;
        }
        // A Start menu that is a window of its own and keeps raising itself
        // (7's dash) would cover the menu: then the menu is made a window of
        // that menu's window, and PlasmaQuick puts it beside its row.
        visualParent = (owner && owner.forceMenuAbove === true) ? anchorItem : null;
        visible = true;
        // Over the Start menu it came out of, whatever that menu does with its
        // own window: a menu of 7's dash lands below the dash otherwise (both
        // ask for "on top", and KWin keeps the menu that raised itself last).
        raise();
        requestActivate();
        body.forceActiveFocus();
    }

    // The whole menu, and the Start menu it came out of - a command of a Start
    // menu's popup with the menu: Windows' Start menu closes on the click.
    function closeAll() {
        if (owner && ("hideOnWindowDeactivate" in owner)) {
            // Nothing of the menu is open any more: it hides again as a click
            // outside it closes the Start menu.
            owner.hideOnWindowDeactivate = true;
        }
        visible = false;
        if (owner && ("visible" in owner)) {
            owner.visible = false;
        }
    }

    // This menu goes away and the Start menu it came out of stays open: what
    // "Закрепить на начальном экране" does in Windows 10, where the tile
    // appears in the open menu (T64).
    function closeMenuOnly() {
        if (owner && ("hideOnWindowDeactivate" in owner)) {
            owner.hideOnWindowDeactivate = true;
        }
        visible = false;
        if (owner && typeof owner.requestActivate === "function") {
            owner.requestActivate();
        }
    }

    // One item was chosen. The Start menu closes with it, as in Windows.
    function activate(row) {
        const app = info;
        const startMenu = owner;

        switch (row.id) {
        case "open":
            closeAll();
            if (app.launch) {
                app.launch();
            }
            return;
        case "more":
            openSubIndex = (openSubIndex === rows.indexOf(row)) ? -1 : rows.indexOf(row);
            return;
        case "pinStart":
            if (favoritesModel) {
                if (app.favorite) {
                    favoritesModel.removeFavorite(app.favoriteId);
                } else {
                    favoritesModel.addFavorite(app.favoriteId);
                }
            }
            // The Start menu stays up: the tile (or its absence) is seen at
            // once, as in Windows 10 (T64).
            closeMenuOnly();
            return;
        case "pinTask":
            if (host) {
                host.setPinnedToTaskbar("applications:" + app.favoriteId, !app.pinnedToTaskbar);
            }
            break;
        case "removeFromList":
            if (host) {
                host.hideFromFrequentList("applications:" + app.favoriteId);
            }
            break;
        case "openLocation":
            if (host) {
                host.showFileLocation(app.url);
            }
            break;
        case "uninstall":
            if (host) {
                host.uninstallProgram(app.favoriteId, app.name, app.url);
            }
            break;
        case "properties":
            if (host) {
                host.showProgramProperties(app.favoriteId, app.name, app.url, app.icon, startMenu);
            }
            break;
        default:
            break;
        }
        closeAll();
    }

    // The arrows, Enter and Right: a menu is walked with the keys too.
    function step(delta) {
        if (rows.length === 0) {
            return;
        }
        let index = currentIndex;
        for (let i = 0; i < rows.length; ++i) {
            index = (index + delta + rows.length) % rows.length;
            if (rows[index].type !== "separator") {
                currentIndex = index;
                return;
            }
        }
    }

    mainItem: Item {
        id: body
        width: menu.width
        height: menu.height

        focus: true
        Keys.onEscapePressed: menu.closeAll()
        Keys.onDownPressed: menu.step(1)
        Keys.onUpPressed: menu.step(-1)
        Keys.onReturnPressed: if (menu.currentIndex >= 0) menu.activate(menu.rows[menu.currentIndex])
        Keys.onEnterPressed: if (menu.currentIndex >= 0) menu.activate(menu.rows[menu.currentIndex])
        Keys.onRightPressed: {
            if (menu.currentIndex >= 0 && menu.rows[menu.currentIndex].submenu) {
                menu.openSubIndex = menu.currentIndex;
            }
        }
        Keys.onLeftPressed: menu.openSubIndex = -1

        // A Dialog's default property is its mainItem: the measurements go in
        // here (AGENTS.md).
        TextMetrics {
            id: metrics
            font: menu.menuFont
        }

        // The Start menu this menu belongs to closes it with itself: it may be
        // closed by Esc, by a click on the desktop or by another menu, and a
        // popup that outlived it would float over the desktop.
        Connections {
            target: menu.owner
            enabled: menu.owner !== null
            function onVisibleChanged() {
                if (!menu.owner.visible) {
                    menu.visible = false;
                }
            }
        }

        // ---- the column of items ----
        Rectangle {
            id: mainColumn
            width: menu.columnWidth
            height: menu.height

            color: menu.theme.background
            border { width: 1; color: menu.theme.border }

            Column {
                id: rowColumn
                anchors { fill: parent; margins: menu.frameMargin }
                spacing: 0

                Repeater {
                    model: menu.rows
                    delegate: Item {
                        id: rowItem
                        required property var modelData
                        required property int index

                        readonly property bool separator: modelData.type === "separator"
                        readonly property bool submenu: !!modelData.submenu
                        readonly property bool open: menu.openSubIndex === index
                        readonly property bool current: menu.currentIndex === index

                        width: rowColumn.width
                        height: rowItem.separator ? 7 : menu.rowHeight

                        Rectangle {
                            visible: rowItem.separator
                            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                                      leftMargin: 6; rightMargin: 6 }
                            height: 1
                            color: menu.theme.separator
                        }

                        Rectangle {
                            anchors.fill: parent
                            visible: !rowItem.separator && (rowMouse.containsMouse || rowItem.open || rowItem.current)
                            color: menu.theme.highlight
                        }

                        Text {
                            id: label
                            visible: !rowItem.separator
                            anchors {
                                left: parent.left
                                leftMargin: 8
                                right: arrow.left
                                rightMargin: 4
                                verticalCenter: parent.verticalCenter
                            }
                            text: rowItem.separator ? "" : rowItem.modelData.text
                            color: (rowMouse.containsMouse || rowItem.open || rowItem.current) ? menu.theme.highlightText : menu.theme.text
                            font: menu.menuFont
                            elide: Text.ElideRight
                        }

                        Text {
                            id: arrow
                            visible: !rowItem.separator && rowItem.submenu
                            anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                            text: "▸"
                            color: (rowMouse.containsMouse || rowItem.open) ? menu.theme.highlightText : menu.theme.text
                            font.family: menu.menuFont.family
                            font.pixelSize: Math.max(8, menu.menuFont.pixelSize - 1)
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !rowItem.separator
                            onClicked: menu.activate(rowItem.modelData)
                            onEntered: {
                                if (rowItem.submenu) {
                                    subOpenTimer.restart();
                                } else {
                                    // Windows closes an open submenu when the
                                    // pointer goes to another row.
                                    menu.openSubIndex = -1;
                                }
                            }
                            onExited: subOpenTimer.stop()

                            Timer {
                                id: subOpenTimer
                                interval: 300
                                onTriggered: menu.openSubIndex = rowItem.index
                            }
                        }
                    }
                }
            }
        }

        // ---- "Дополнительно": the second column, beside its row ----
        Rectangle {
            id: subColumn
            x: menu.columnWidth + 2
            y: menu.openSubIndex >= 0 ? menu.rowTop(menu.openSubIndex) : 0
            width: menu.width - menu.columnWidth - 2
            height: subRowsColumn.implicitHeight + 2 * menu.frameMargin
            visible: menu.subRow !== null

            color: menu.theme.background
            border { width: 1; color: menu.theme.border }

            Column {
                id: subRowsColumn
                x: menu.frameMargin
                y: menu.frameMargin
                width: parent.width - 2 * menu.frameMargin

                Repeater {
                    model: menu.subRow !== null ? menu.subRow.submenu : []
                    delegate: Item {
                        id: subItem
                        required property var modelData

                        readonly property bool separator: modelData.type === "separator"

                        width: subRowsColumn.width
                        height: subItem.separator ? 7 : menu.rowHeight

                        Rectangle {
                            visible: subItem.separator
                            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                                      leftMargin: 6; rightMargin: 6 }
                            height: 1
                            color: menu.theme.separator
                        }
                        Rectangle {
                            anchors.fill: parent
                            visible: !subItem.separator && subMouse.containsMouse
                            color: menu.theme.highlight
                        }
                        Text {
                            visible: !subItem.separator
                            anchors { left: parent.left; leftMargin: 8; right: parent.right; rightMargin: 8
                                      verticalCenter: parent.verticalCenter }
                            text: subItem.separator ? "" : subItem.modelData.text
                            color: subMouse.containsMouse ? menu.theme.highlightText : menu.theme.text
                            font: menu.menuFont
                            elide: Text.ElideRight
                        }
                        MouseArea {
                            id: subMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !subItem.separator
                            onClicked: menu.activate(subItem.modelData)
                        }
                    }
                }
            }
        }
    }
}
