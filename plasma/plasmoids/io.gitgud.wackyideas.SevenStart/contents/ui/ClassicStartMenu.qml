// SPDX-License-Identifier: GPL-2.0-or-later

// The classic Start menu (ST-016, T29): one narrow column, as Windows 95, 2000
// and XP's "Classic Start menu" had it. From the top: the pinned programs, a
// first separator, "Programs" / "Documents" / "Settings" (each a cascade of
// its own window, ClassicSubMenu.qml), "Find", "Help and Support", "Run...",
// a second separator, "Log Off" and "Shut Down...". A narrow band down the
// whole left side carries the style's name, as Windows' band carried its
// system's.
//
// The layout is this file's; the colours are the style's `start.menu.*` tokens
// (ST-017), so the same menu is Luna cream in XP, glass in 7 and flat in 10/11,
// light or dark. Typing while it is open searches (ST-002): the column turns
// into the list of results, as in the other layouts.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import QtCore
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.private.kicker as Kicker
import org.kde.plasma.private.sessions as Sessions
import org.kde.kirigami as Kirigami
import org.aeroshell.style

PlasmaCore.Dialog {
    id: menu

    required property var plasmoidItem
    required property var favorites
    required property Item button

    // ---- the style's colours (ST-017): start.menu.* is the classic column's
    // own set, described by every styles/*.json, and the band and the text of
    // a highlighted row are formulas over it - no colour lives here.
    readonly property var theme: ({
        face: Style.colours["start.menu.background"],
        text: Style.colours["start.menu.text"],
        separator: Style.colours["start.menu.separator"],
        highlight: Style.colours["start.menu.highlight"],
        highlightText: Style.colours["start.menu.highlightText"],
        band: Style.colours["start.menu.band"],
        bandText: Style.colours["start.menu.bandText"]
    })

    // ---- the numbers: Windows' classic menu at 96 dpi is a narrow column
    // with 16 px icons and rows some 20 px high; "large icons" (ST-018) makes
    // them 24 and the rows higher, as the other layouts do.
    readonly property int iconSize: plasmoidItem.startLargeIcons ? 24 : 16
    readonly property int rowHeight: Math.max(22, iconSize + 8)
    readonly property int bandWidth: 22
    // T23's "Обновить и завершить работу" needs 40 px more than the column's
    // 236 while the two update items are in it.
    readonly property int menuWidth: 236 + (plasmoidItem.updatesReady ? 40 : 0)

    // What the column lists below the pinned programs. A separator is drawn as
    // a line and skipped by the arrows.
    // "Documents" and the rows of "Settings" follow the places' settings
    // (ST-018, T30): a place set to "not shown" is not in the column at all.
    readonly property var items: {
        const all = [
            { key: "programs", text: i18n("Programs"), icon: "applications-other", arrow: true },
            { key: "documents", text: i18n("Documents"), icon: "folder-documents", arrow: true },
            { key: "settings", text: i18nc("Start menu item of the classic layout", "Settings"),
              icon: "preferences-system", arrow: true },
            { separator: true },
            { key: "find", text: i18n("Search"), icon: "edit-find" },
            { key: "help", text: i18n("Help and Support"), icon: "help-browser" },
            { key: "run", text: i18n("Run..."), icon: "system-run" },
            { separator: true },
            { key: "logoff", text: i18nc("Start menu item of the classic layout", "Log Off"), icon: "system-log-out" },
            { key: "shutdown", text: i18nc("Start menu item of the classic layout", "Shut Down..."),
              icon: "system-shutdown" }
        ];
        // T23: the two items that install the updates waiting for the next
        // boot, then shut down or restart (UPD-002), only while there are such
        // updates.
        if (plasmoidItem.updatesReady) {
            all.push({ key: "update-shutdown", text: i18n("Update and shut down"),
                       icon: "system-software-update" });
            all.push({ key: "update-reboot", text: i18n("Update and restart"),
                       icon: "system-software-update" });
        }
        const out = [];
        for (const item of all) {
            if (item.key === "documents" && plasmoidItem.startPlaceMode("documents") === "hidden") {
                continue;
            }
            if (item.key === "run" && plasmoidItem.startPlaceMode("run") === "hidden") {
                continue;
            }
            out.push(item);
        }
        return out;
    }

    readonly property int separatorHeight: 7
    readonly property int pinnedCount: favorites ? favorites.count : 0

    // The rows the arrows walk: the pinned programs, then every item that is
    // not a separator.
    readonly property int navCount: {
        let count = pinnedCount;
        for (const item of items) {
            if (!item.separator) {
                count++;
            }
        }
        return count;
    }

    // The navigation place of the item at `index` of `items`.
    function navOfItem(index) {
        let count = pinnedCount;
        for (let i = 0; i < index; i++) {
            if (!items[i].separator) {
                count++;
            }
        }
        return count;
    }

    readonly property int columnHeight: {
        let height = 0;
        for (const item of items) {
            height += item.separator ? separatorHeight : rowHeight;
        }
        return pinnedCount * rowHeight + height;
    }

    // ST-002: typing while the menu is open searches. The results take the
    // place of the column; the first one is selected so Enter starts it.
    property string query: ""
    readonly property bool searching: query.length > 0
    property bool searchMode: false
    property int currentIndex: -1
    property int resultIndex: 0

    // The cascades this menu has opened.
    property var childMenus: []
    // The open menu of a place ("Документы ▸", T30), one at a time.
    property var placeMenu: null

    function openPlaceMenu(url, rowItem) {
        if (placeMenu) {
            placeMenu.closeAll();
            placeMenu = null;
        }
        const level = placeMenuComponent.createObject(menu);
        level.folderUrl = url;
        level.theme = ({
            background: menu.theme.face,
            text: menu.theme.text,
            separator: menu.theme.separator,
            highlight: menu.theme.highlight,
            highlightText: menu.theme.highlightText
        });
        level.owner = menu;
        level.rowHeight = 24;
        level.iconSize = 16;
        level.anchorItem = rowItem;
        // The level shows itself when its folder is listed (PlacesMenu.qml).
        level.revealIfListed();
        placeMenu = level;
    }

    // The screen the menu is on, for the column's own place and to keep the
    // cascades on it.
    readonly property real screenWidth: Screen.width
    readonly property real screenHeight: Screen.height

    // The window's own size, as the 10 and 11 menus have it: a PlasmaCore
    // Dialog takes its size from here and gives it to its mainItem.
    width: menuWidth
    height: Math.max(1, columnHeight) + 8

    location: PlasmaCore.Types.Floating
    flags: Qt.WindowStaysOnTopHint
    hideOnWindowDeactivate: true
    appletInterface: plasmoidItem
    backgroundHints: PlasmaCore.Types.NoBackground
    title: "aeroshell-classic-start"

    // Above the button, as XP's menu: the panel is at the bottom, so the menu
    // grows upwards from the Start button's top edge.
    function place() {
        if (!button) {
            return;
        }
        const pos = button.mapToGlobal(0, 0);
        x = Math.min(Math.max(0, pos.x), Math.max(0, screenWidth - width));
        y = Math.max(0, pos.y - height);
    }
    onVisibleChanged: {
        if (visible) {
            // The program menu of a right click (T54) is drawn in this menu's
            // colours and closes with it.
            plasmoidItem.startMenuWindow = menu;
            plasmoidItem.startMenuColors = ({
                background: menu.theme.face,
                text: menu.theme.text,
                separator: menu.theme.separator,
                highlight: menu.theme.highlight,
                highlightText: menu.theme.highlightText,
                border: menu.theme.separator
            });
            query = "";
            searchMode = false;
            currentIndex = -1;
            resultIndex = 0;
            if (plasmoidItem) {
                plasmoidItem.refreshUpdates();
            }
            place();
            requestActivate();
            body.forceActiveFocus();
        } else {
            query = "";
            searchMode = false;
            closeChildren();
        }
    }
    onHeightChanged: place()

    function toggle() {
        visible = !visible;
    }

    // The last level opened, however deep: the keyboard of the window that has
    // it is handed to that level, so a cascade opened by the arrows needs no
    // focus of its own (a window that takes focus away makes the level above
    // close on Wayland).
    function deepestMenu() {
        let level = menu;
        while (level.childMenus && level.childMenus.length > 0) {
            level = level.childMenus[level.childMenus.length - 1];
        }
        return level;
    }

    function closeChildren() {
        const children = childMenus.slice();
        childMenus = [];
        for (const child of children) {
            if (child && child.closeAll) {
                child.closeAll();
            }
        }
    }

    function closeAll() {
        closeChildren();
        visible = false;
    }

    function run(command) {
        executable.connectSource(command);
    }
    function openFolder(location) {
        Qt.openUrlExternally(location);
    }
    function call(name) {
        if (name === "startProperties" && plasmoidItem.openStartProperties) {
            plasmoidItem.openStartProperties();
        }
    }

    function createSubMenu(parentDialog, rowItem, properties, takeFocus) {
        if (parentDialog.closeChildren) {
            parentDialog.closeChildren();
        }
        const window = subMenuComponent.createObject(menu);
        window.parentMenu = parentDialog;
        for (const key in properties) {
            window[key] = properties[key];
        }
        window.location = PlasmaCore.Types.RightEdge;
        if (rowItem) {
            window.visualParent = rowItem;
        }
        // Windows highlights the first row of a cascade opened from the
        // keyboard, so Enter starts right away; a menu opened by the pointer
        // waits for it to move.
        window.currentIndex = takeFocus ? 0 : -1;
        window.fitAndPlace();
        window.visible = true;
        if (parentDialog.childMenus) {
            parentDialog.childMenus.push(window);
        }
        return window;
    }

    // "Settings" opens a short list of its own, Windows XP's classic one. Its
    // first two rows are the "Control Panel" and "Network" places (ST-018,
    // T30): a place set to "not shown" is not in the list.
    function settingsEntries() {
        const entries = [];
        const controlPanel = plasmoidItem.startPlace("controlpanel");
        if (controlPanel && plasmoidItem.startPlaceMode("controlpanel") !== "hidden") {
            entries.push({ text: (Style.family === "10" || Style.family === "11") ? i18n("Settings") : i18n("Control Panel"),
                           icon: "preferences-system", run: "systemsettings" });
        }
        if (plasmoidItem.startPlaceMode("network") !== "hidden") {
            entries.push({ text: i18n("Network Connections"), icon: "network-connect",
                           run: "systemsettings kcm_networkmanagement" });
        }
        entries.push({ text: i18n("Printers and Faxes"), icon: "printer", run: "systemsettings kcm_printer_manager" });
        entries.push({ text: i18n("Taskbar and Start Menu"), icon: "preferences-system-windows",
                       call: "startProperties" });
        return entries;
    }

    // Opens the cascade of the item at a navigation place, from the row that
    // draws it (null for a row the pointer did not name: the keyboard's).
    function openItem(navIndex, rowItem, takeFocus) {
        let item = null;
        if (navIndex < pinnedCount) {
            return;
        }
        let count = pinnedCount;
        for (const candidate of items) {
            if (candidate.separator) {
                continue;
            }
            if (count === navIndex) {
                item = candidate;
                break;
            }
            count++;
        }
        if (!item) {
            return;
        }
        switch (item.key) {
        case "programs":
            createSubMenu(menu, rowItem, { model: programsTree, triggerModel: programsTree }, takeFocus);
            break;
        case "documents":
            if (plasmoidItem.startPlaceMode("documents") === "menu") {
                // "As a menu": the folder's own contents, a cascade of its own
                // (T30), instead of the files opened recently.
                openPlaceMenu(plasmoidItem.startPlace("documents").target, rowItem);
                break;
            }
            createSubMenu(menu, rowItem, {
                model: recentDocs,
                triggerModel: recentDocs,
                leadingEntries: [{ text: i18n("My Documents"), icon: "folder-documents",
                                   url: StandardPaths.writableLocation(StandardPaths.DocumentsLocation) }]
            }, takeFocus);
            break;
        case "settings":
            createSubMenu(menu, rowItem, { entries: settingsEntries() }, takeFocus);
            break;
        case "find":
            searchMode = true;
            body.forceActiveFocus();
            break;
        case "help":
            closeAll();
            openFolder("https://docs.kde.org/");
            break;
        case "run":
            closeAll();
            run("krunner");
            break;
        case "logoff":
            closeAll();
            session.requestLogout();
            break;
        case "shutdown":
            closeAll();
            plasmoidItem.runPowerAction();
            break;
        case "update-shutdown":
            closeAll();
            plasmoidItem.updateThenPower(false);
            break;
        case "update-reboot":
            closeAll();
            plasmoidItem.updateThenPower(true);
            break;
        }
    }

    // Starts the row at a navigation place (a pinned program or an item).
    function activate(navIndex, rowItem, takeFocus) {
        if (navIndex < 0 || navIndex >= navCount) {
            return;
        }
        if (navIndex < pinnedCount) {
            closeAll();
            favorites.trigger(navIndex, "", null);
            return;
        }
        openItem(navIndex, rowItem, takeFocus);
    }

    // The row's item for a navigation place: the keyboard needs it to open a
    // cascade at the right place, the pointer hands it over itself.
    function rowItem(navIndex) {
        if (navIndex < pinnedCount) {
            return pinnedRepeater.itemAt(navIndex);
        }
        let count = pinnedCount;
        for (let i = 0; i < items.length; i++) {
            if (items[i].separator) {
                continue;
            }
            if (count === navIndex) {
                return itemsRepeater.itemAt(i);
            }
            count++;
        }
        return null;
    }

    function moveSelection(delta) {
        if (searching) {
            if (resultRows.length > 0) {
                resultIndex = (resultIndex + (delta > 0 ? 1 : resultRows.length - 1)) % resultRows.length;
                resultsList.positionViewAtIndex(resultIndex, ListView.Contain);
            }
            return;
        }
        if (navCount > 0) {
            // Down from nothing selects the first row, Up the last one.
            if (currentIndex < 0) {
                currentIndex = delta > 0 ? 0 : navCount - 1;
            } else {
                currentIndex = (currentIndex + delta + navCount) % navCount;
            }
        }
    }

    // ST-002: printing starts the search; the arrows walk the results, Enter
    // starts the selected one, Esc leaves the search and then the menu.
    function handleKey(event) {
        if (deepestMenu() !== menu) {
            deepestMenu().handleKey(event);
            return;
        }
        if (event.key === Qt.Key_Escape) {
            if (childMenus.length > 0) {
                closeChildren();
            } else if (searching) {
                query = "";
                searchMode = false;
            } else if (searchMode) {
                searchMode = false;
            } else {
                closeAll();
            }
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Backspace) {
            if (searching) {
                query = query.slice(0, -1);
            }
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
            moveSelection(event.key === Qt.Key_Down ? 1 : -1);
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Right || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (searching) {
                if (resultRows.length > 0 && resultIndex < resultRows.length) {
                    const row = resultRows[resultIndex];
                    row.model.trigger(row.index, "", null);
                    closeAll();
                }
            } else if (currentIndex >= 0) {
                activate(currentIndex, rowItem(currentIndex), true);
            }
            event.accepted = true;
            return;
        }
        if (event.text.length === 1 && event.text.charCodeAt(0) >= 32) {
            query += event.text;
            searchMode = true;
            currentIndex = -1;
            event.accepted = true;
        }
    }

    // The search's result rows, for the arrows and Enter.
    readonly property var resultRows: {
        const rows = [];
        if (!searching) {
            return rows;
        }
        const results = runnerModel.count > 0 ? runnerModel.modelForRow(0) : null;
        if (!results) {
            return rows;
        }
        for (let i = 0; i < results.count; i++) {
            rows.push({ model: results, index: i });
        }
        return rows;
    }

    mainItem: FocusScope {
        id: body

        width: menu.width
        height: menu.height
        focus: true

        Keys.onPressed: event => menu.handleKey(event)

        // The next level of the menu: its own window, opened at the right end
        // of the row that asks for it and with that row as its visual parent,
        // so the menu it came from stays open when the cascade takes the
        // keyboard.
        Component {
            id: subMenuComponent
            ClassicSubMenu {
                host: menu
            }
        }

        // The window of a place shown as a menu (T30); its rows come from
        // PlacesMenu.qml, one level at a time.
        Component {
            id: placeMenuComponent
            PlacesMenu {}
        }

        Sessions.SessionManagement { id: session }
        Plasma5Support.DataSource {
            id: executable
            engine: "executable"
            connectedSources: []
            onNewData: sourceName => disconnectSource(sourceName)
        }
        // "Programs": the tree of the application menu, folders and all, in
        // alphabetical order. A folder row's child model makes its cascade.
        Kicker.RootModel {
            id: programsTree
            appletInterface: menu.plasmoidItem
            flat: false
            sorted: true
            showSeparators: false
            showAllApps: false
            showTopLevelItems: true
            showRecentApps: false
            showRecentDocs: false
            showPowerSession: false
            Component.onCompleted: refresh()
        }
        // "Documents": the files that were opened recently.
        Kicker.RecentUsageModel {
            id: recentDocs
            favoritesModel: menu.favorites
            shownItems: Kicker.RecentUsageModel.OnlyDocs
            ordering: Kicker.RecentUsageModel.Recent
        }
        Kicker.RunnerModel {
            id: runnerModel
            appletInterface: menu.plasmoidItem
            favoritesModel: menu.favorites
            mergeResults: true
            query: menu.query
        }

        Rectangle {
            anchors.fill: parent
            color: menu.theme.face
            border { width: 1; color: menu.theme.separator }
        }

        // The narrow band down the left side: Windows' system name lives here;
        // ours is the style's - "XP", "Aero", "10", "11" - never "Windows".
        Rectangle {
            id: band
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 1 }
            width: menu.bandWidth
            color: menu.theme.band

            Text {
                anchors.centerIn: parent
                rotation: -90
                text: Style.family === "7" ? "Aero" : (Style.family === "xp" ? "XP" : Style.family)
                color: menu.theme.bandText
                font.family: Kirigami.Theme.defaultFont.family
                font.pixelSize: 11
                font.bold: true
            }
        }

        // "Find" turns the column into the search: until something is typed
        // it says what to do, as the 10 menu's search box does (ST-002).
        Text {
            anchors { left: band.right; right: parent.right; top: parent.top; topMargin: 10
                      leftMargin: 8; rightMargin: 8 }
            visible: menu.searchMode && !menu.searching
            text: i18n("Type here to search")
            color: menu.theme.bandText
            elide: Text.ElideRight
            font: Kirigami.Theme.defaultFont
        }

        // ---- the column ----
        Column {
            id: column
            anchors { left: band.right; right: parent.right; top: parent.top; topMargin: 4 }
            visible: !menu.searching && !menu.searchMode
            spacing: 0

            Repeater {
                id: pinnedRepeater
                model: menu.favorites
                delegate: ClassicMenuRow {
                    id: pinnedRow
                    required property var model
                    required property int index

                    width: column.width
                    text: model.display
                    icon: model.decoration
                    rowHeight: menu.rowHeight
                    iconSize: menu.iconSize
                    textColour: menu.theme.text
                    highlightColour: menu.theme.highlight
                    highlightTextColour: menu.theme.highlightText
                    highlighted: menu.currentIndex === index
                    onActivated: menu.activate(index, null, true)
                    onHovered: menu.currentIndex = index
                    // T54: Windows' right click on a program of the column.
                    onRightClicked: mouse => {
                        const pos = pinnedRow.mapToGlobal(mouse.x, mouse.y);
                        menu.plasmoidItem.openProgramMenu(pinnedRow, pos.x, pos.y, {
                            favoriteId: model.favoriteId,
                            url: model.url,
                            name: model.display,
                            icon: model.decoration,
                            launch: function() { menu.favorites.trigger(index, "", null); },
                            frequent: false
                        });
                    }
                }
            }

            Repeater {
                id: itemsRepeater
                model: menu.items
                delegate: Item {
                    id: itemCell
                    required property var modelData
                    required property int index

                    width: column.width
                    height: modelData.separator ? menu.separatorHeight : menu.rowHeight

                    Rectangle {
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                                  leftMargin: 4; rightMargin: 4 }
                        height: 1
                        visible: modelData.separator === true
                        color: menu.theme.separator
                    }

                    ClassicMenuRow {
                        anchors.fill: parent
                        visible: modelData.separator !== true
                        text: modelData.separator ? "" : modelData.text
                        icon: modelData.separator ? "" : modelData.icon
                        arrow: modelData.arrow === true
                        rowHeight: menu.rowHeight
                        iconSize: menu.iconSize
                        textColour: menu.theme.text
                        highlightColour: menu.theme.highlight
                        highlightTextColour: menu.theme.highlightText
                        highlighted: menu.currentIndex === menu.navOfItem(index)
                        onActivated: menu.activate(menu.navOfItem(index), itemCell, true)
                        onHovered: menu.currentIndex = menu.navOfItem(index)
                        onHoverOpened: if (modelData.arrow === true) menu.openItem(menu.navOfItem(index), itemCell, false)
                    }
                }
            }
        }

        // ---- the search results, in place of the column (ST-002) ----
        ListView {
            id: resultsList
            anchors { left: band.right; right: parent.right; top: parent.top; bottom: parent.bottom
                      margins: 4; topMargin: 6 }
            visible: menu.searching
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: runnerModel.count > 0 ? runnerModel.modelForRow(0) : null
            delegate: ClassicMenuRow {
                required property var model
                required property int index

                width: resultsList.width
                text: model.display
                icon: model.decoration
                rowHeight: menu.rowHeight
                iconSize: menu.iconSize
                textColour: menu.theme.text
                highlightColour: menu.theme.highlight
                highlightTextColour: menu.theme.highlightText
                highlighted: menu.resultIndex === index
                onActivated: {
                    runnerModel.modelForRow(0).trigger(index, "", null);
                    menu.closeAll();
                }
                onHovered: menu.resultIndex = index
            }
        }
    }
}
