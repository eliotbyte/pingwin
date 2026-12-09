// SPDX-License-Identifier: GPL-2.0-or-later

// The Windows 10 Start menu: the narrow strip of places on the left, the list
// of applications in the middle with its letter headings, and the tiles of the
// Start screen on the right. It opens on the screen's left edge over the
// taskbar, opaque acrylic, no rounding, and it has no search field of its own:
// the taskbar carries the search, and typing while it is open replaces the menu
// with the results (ST-002, ST-003).
//
// The numbers are from the Windows 10 the stand was measured against: the strip
// is 48 px (256 expanded), the list 272 px, a medium tile 100x100 with a 4 px
// gap, three tiles to a column, the rows 36 px high, the window up to 600 px at
// 768 (2/3 of the screen with the taskbar).
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtCore
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.private.kicker as Kicker
import org.kde.plasma.private.sessions as Sessions
import org.kde.kirigami as Kirigami
import org.kde.kitemmodels as KItemModels
import org.kde.coreaddons as KCoreAddons
import org.aeroshell.style

PlasmaCore.Dialog {
    id: menu

    required property var plasmoidItem
    required property var favorites
    required property Item button

    // ---- the numbers of the Windows 10 the stand was measured against; all
    // of them live here, not in the places that draw with them ----
    readonly property int stripWidth: 48
    readonly property int stripExpandedWidth: 256
    readonly property int listWidth: 272
    readonly property int tileSize: 100
    readonly property int tileGap: 4
    readonly property int tileColumns: 3
    readonly property int rowHeight: 36
    // ST-018: large or small icons, and how many recent programs to list.
    readonly property int iconSize: menu.plasmoidItem.startLargeIcons ? 24 : 16
    readonly property int iconBox: 32
    readonly property int recentLimit: menu.plasmoidItem.startRecentCount
    readonly property string powerActionLabel: menu.plasmoidItem.startPowerActionLabel

    // ---- the colours come from the style's colour inputs and formulas
    // (styles/10.json "colour", COL-002/003): no colour of the style lives
    // here. A change of an input recolours the menu at once (COL-004).
    readonly property color acrylicColor: Style.colours["start.background"]
    readonly property color stripColor: Style.colours["start.strip"]
    readonly property color textColor: Style.colours["start.text"]
    readonly property color mutedColor: Style.colours["start.muted"]
    readonly property color accentColor: Style.colours["start.tile"]
    readonly property color hoverColor: Style.colours["start.hover"]
    readonly property color tileHoverColor: Style.colours["start.tileHover"]
    readonly property color rowSelectedColor: Style.colours["start.rowSelected"]
    readonly property color flyoutColor: Style.colours["start.flyout"]
    readonly property color flyoutBorderColor: Style.colours["start.flyoutBorder"]
    readonly property color searchColor: Style.colours["start.search"]
    readonly property color searchBoxColor: Style.colours["start.searchBox"]
    readonly property color searchBorderColor: Style.colours["start.searchBorder"]
    readonly property color stripHoverColor: Style.colours["start.stripHover"]
    readonly property color stripBorderColor: Style.colours["start.stripBorder"]

    // Windows 10's Segoe UI numbers: a row's name 12 px, a group's caption
    // 11 px and a tile's label 10 px (the reference start.png; T64).
    readonly property int listFontSize: 12
    readonly property int headerFontSize: 11
    readonly property int tileFontSize: 10
    readonly property int sectionFontSize: 12

    readonly property bool searching: query.length > 0
    property string query: ""

    // The panel's own search takes the text unless it is only an icon or a
    // label (T64); the applet is told which one it has by the panel.
    readonly property bool ownSearchField: plasmoidItem.searchHost !== "box"

    // The two blocks over "Все программы", as the settings show them (ST-018).
    readonly property bool recentShown: plasmoidItem.startShowRecent && newApps.count > 0
    readonly property bool frequentShown: plasmoidItem.startShowRecent && recentLimit > 0
                                          && oftenUsedVisible.count > 0

    // The groups of the search results, Windows 10's own group names in Russian
    // in its order, and the runner ids that fill each of them. A runner that is
    // not installed or not enabled simply yields no rows; an unknown one is in
    // "Другое". The list is ids, never runner names: those are English strings
    // ("System Settings", "RecentDocuments") that a Russian system shows as is.
    readonly property var searchGroups: [
        { title: i18n("Приложения"), ids: ["krunner_services"] },
        { title: i18n("Параметры"), ids: ["krunner_systemsettings", "kcms"] },
        { title: i18n("Документы"), ids: ["krunner_recentdocuments", "baloosearch"] },
        { title: i18n("Папки"), ids: ["locations", "krunner_placesrunner"] },
        { title: i18n("Интернет"), ids: ["krunner_webshortcuts", "browserhistory", "browsertabs",
                                         "krunner_bookmarksrunner"] },
        { title: i18n("Калькулятор"), ids: ["krunner_calculator", "unitconverter"] },
        { title: i18n("Окна"), ids: ["windows"] },
        { title: i18n("Другое"), ids: ["krunner_appstream", "krunner_colors", "krunner_dictionary",
                                      "krunner_katesessions", "krunner_keys", "krunner_kill",
                                      "krunner_konsoleprofiles", "krunner_kwin",
                                      "krunner_plasma-desktop", "krunner_powerdevil",
                                      "krunner_sessions", "krunner_shell", "krunner_spellcheck",
                                      "helprunner", "org.kde.datetime"] }
    ]

    // What the search list shows: headers and rows in display order, and the
    // rows alone, for the arrows and Enter. Windows shows at most five rows in
    // a group and one under "Лучшее соответствие".
    property var searchRows: []
    property var searchResults: []
    readonly property int maxRowsPerGroup: 5

    // The strip: only icons until it is opened by a hover or pinned open by
    // the "≡" button. A hover folds it back 300 ms after the pointer leaves
    // the strip, wherever it goes (Windows 10's rail does the same); pinned,
    // it stays until the button is pressed again, the menu is clicked away
    // from, or Esc folds it (T64, reviewer's round 2).
    property bool expanded: false
    property bool pinned: false
    // Set when the strip was just folded by a click or by Esc while the
    // pointer is still on it: a hover must not open it again until the
    // pointer has left the strip (no flicker on the rail and its rows).
    property bool hoverSuppressed: false
    function foldStrip(suppress) {
        pinned = false;
        expanded = false;
        expandTimer.stop();
        collapseTimer.stop();
        // Only a pointer still on the rail would open it again at once.
        if (suppress && stripHover.hovered) hoverSuppressed = true;
    }
    function unfoldStrip(fromHover) {
        expandTimer.stop();
        collapseTimer.stop();
        expanded = true;
        if (!fromHover) pinned = true;
    }

    // The white line art of the strip (T64): the folder, the pictures, the
    // gear and the power symbol are Windows 10's own drawing, ours in
    // pics/strip-*.svg. A place with no drawing of ours keeps the theme's
    // icon, as the strips of the places the person adds do.
    function stripArt(icon) {
        const art = {
            "folder-documents": "folder",
            "folder-pictures": "pictures",
            "folder-music": "folder",
            "folder-download": "folder",
            "folder-network": "folder",
            "preferences-system": "settings",
            "system-shutdown": "power",
            "user-identity": "user"
        };
        return art[icon] ? Qt.resolvedUrl("../pics/strip-" + art[icon] + ".svg") : "";
    }

    // Which flyout of the strip is open: "", "power", "user".
    property string flyout: ""
    property int resultIndex: 0

    location: PlasmaCore.Types.Floating
    flags: Qt.WindowStaysOnTopHint
    hideOnWindowDeactivate: true
    appletInterface: plasmoidItem
    // NoBackground, not the solid one: the solid variant is the Plasma theme's
    // panel background (light in style 10) and it brings its 4 px margins, which
    // showed up as a light frame around the dark menu. The menu paints its own
    // acrylic edge to edge (T09 rework).
    backgroundHints: PlasmaCore.Types.NoBackground
    title: "pingwin-win10-start"

    // Windows 10's own window at 768: 648 x 640, flush over the taskbar
    // (the reference start.png), so the list has a row more of height (T64).
    width: 648
    height: 640

    // Windows 10 opens the menu out of the panel, wherever the panel is
    // (TB-012): above it at the screen's left edge for a bottom panel, below it
    // for a top one, and beside it at the top of the screen for a panel on
    // either side - measured on the reference Windows 10, whose menu opens at
    // x = 48, y = 0 from a left taskbar and at the taskbar's left edge, y = 0
    // from a right one.
    function place() {
        const pos = button.mapToGlobal(0, 0);
        const edge = plasmoidItem.Plasmoid.location;
        // The panel's thickness is the button's own side across the panel
        // (`Plasmoid.containment.thickness` comes back undefined here, and a
        // NaN x left the menu to KWin, which clamped it to the screen's edge).
        const thickness = (edge === PlasmaCore.Types.LeftEdge || edge === PlasmaCore.Types.RightEdge)
                          ? button.width : button.height;
        if (edge === PlasmaCore.Types.TopEdge) {
            x = Math.max(0, pos.x);
            y = pos.y + thickness;
        } else if (edge === PlasmaCore.Types.LeftEdge) {
            x = pos.x + thickness;
            y = 0;
        } else if (edge === PlasmaCore.Types.RightEdge) {
            x = pos.x - width;
            y = 0;
        } else {
            x = Math.max(0, pos.x);
            y = Math.max(0, pos.y - height);
        }
    }
    function toggle() {
        visible = !visible;
    }

    onVisibleChanged: {
        if (visible) {
            // A place's cascade keeps this menu up while it is open
            // (PlacesMenu.qml sets this to false and puts it back).
            hideOnWindowDeactivate = true;
            // The program menu of a right click (T54) is drawn in this menu's
            // own flyout colours and closes with it.
            plasmoidItem.startMenuWindow = menu;
            plasmoidItem.startMenuColors = ({
                background: menu.flyoutColor,
                text: menu.textColor,
                separator: menu.flyoutBorderColor,
                highlight: menu.hoverColor,
                highlightText: menu.textColor,
                border: menu.flyoutBorderColor
            });
            query = "";
            flyout = "";
            expanded = false;
            pinned = false;
            hoverSuppressed = false;
            expandTimer.stop();
            collapseTimer.stop();
            resultIndex = 0;
            // Windows opens Start at its first row, never where the list was
            // left the last time (T64).
            appsList.positionViewAtBeginning();
            rebuildSearch();
            if (plasmoidItem) {
                plasmoidItem.refreshUpdates();
            }
            place();
            requestActivate();
            body.forceActiveFocus();
        } else {
            query = "";
            flyout = "";
            expanded = false;
            pinned = false;
            hoverSuppressed = false;
            expandTimer.stop();
            collapseTimer.stop();
            searchRows = [];
            searchResults = [];
        }
    }
    onHeightChanged: place()

    onQueryChanged: rebuildSearch()

    // Windows 10 keeps "Best match" apart and puts the rest under a heading for
    // each kind of thing: the applications, the settings, the documents, the
    // folders, the web, the calculator, the windows, the rest (ST-003). The best
    // match is the first row of the first group that has any: it is the same
    // match, repeated above the groups as Windows repeats it.
    function rebuildSearch() {
        const rows = [];
        const results = [];

        function addGroup(title, models) {
            const groupRows = [];
            for (let g = 0; g < models.length && groupRows.length < menu.maxRowsPerGroup; g++) {
                const model = models[g];
                if (!model) continue;
                for (let i = 0; i < model.count && groupRows.length < menu.maxRowsPerGroup; i++) {
                    groupRows.push({ kind: "result", model: model, index: i });
                }
            }
            if (groupRows.length === 0) return;
            rows.push({ kind: "header", title: title });
            for (const row of groupRows) {
                results.push(row);
                rows.push(row);
            }
        }

        for (let g = 0; g < searchGroups.length; g++) {
            const model = groupModels.objectAt(g);
            if (!model) continue;
            const models = [];
            for (let r = 0; r < model.count; r++) models.push(model.modelForRow(r));
            addGroup(searchGroups[g].title, models);
        }

        if (results.length > 0) {
            const best = { kind: "result", model: results[0].model, index: results[0].index };
            rows.unshift(best);
            rows.unshift({ kind: "header", title: i18n("Лучшее соответствие") });
            results.unshift(best);
        }
        for (let i = 0; i < results.length; i++) {
            results[i].result = i;
        }

        searchRows = rows;
        searchResults = results;
        if (resultIndex >= results.length) resultIndex = 0;
    }

    function run(command) {
        executable.connectSource(command);
        menu.visible = false;
    }
    function openFolder(location) {
        Qt.openUrlExternally(location);
        menu.visible = false;
    }

    // ---- the places of the strip (ST-018, T30) ----
    // The folders and the settings of the strip are the applet's places, as
    // Windows 10's "Choose which folders appear on Start" sets them: shown,
    // opened as a menu of the folder (PlacesMenu.qml) or not shown. A place the
    // setting never touched keeps 10's own strip - its two folders and its
    // settings - so the strip looks as before.
    readonly property var places: {
        const places = [];
        const list = plasmoidItem.startPlaceList;
        for (let i = 0; i < list.length; ++i) {
            const mode = plasmoidItem.startPlaceMode(list[i].id);
            if (mode !== "hidden") {
                places.push({
                    id: list[i].id,
                    label: list[i].label,
                    icon: list[i].icon,
                    kind: list[i].kind,
                    target: list[i].target,
                    mode: mode
                });
            }
        }
        return places;
    }
    property var placeMenu: null

    function openPlaceMenu(place, rowItem) {
        if (placeMenu) {
            placeMenu.closeAll();
            placeMenu = null;
        }
        const level = placeMenuComponent.createObject(null);
        level.folderUrl = place.target;
        level.theme = ({
            background: menu.flyoutColor,
            text: menu.textColor,
            separator: menu.flyoutBorderColor,
            highlight: menu.hoverColor,
            highlightText: menu.textColor
        });
        level.owner = menu;
        level.rowHeight = 26;
        level.iconSize = 16;
        level.anchorItem = rowItem;
        // The level shows itself when its folder is listed (PlacesMenu.qml).
        level.revealIfListed();
        placeMenu = level;
    }

    function openPlace(place, rowItem) {
        if (place.mode === "menu" && place.kind === "folder") {
            openPlaceMenu(place, rowItem);
            return;
        }
        if (place.kind === "run") {
            run(place.target);
        } else {
            openFolder(place.target);
        }
    }

    // One keystroke at a time: printing starts the search (the menu has no field
    // of its own), Esc closes the search or the menu, Enter starts the first
    // result, the arrows walk the list (ST-002).
    function handleKey(event) {
        if (event.key === Qt.Key_Escape) {
            if (searching) {
                query = "";
            } else if (flyout !== "") {
                flyout = "";
            } else if (menu.pinned || menu.expanded) {
                // Esc folds the strip, as the "≡" button does, and the menu
                // stays open; another Esc closes it (T64).
                menu.foldStrip(true);
            } else {
                menu.visible = false;
            }
            event.accepted = true;
            return;
        }
        if (flyout !== "") {
            return; // the flyout is open: let the click or Esc close it
        }
        if (event.key === Qt.Key_Backspace) {
            if (query.length > 0) {
                query = query.slice(0, -1);
            }
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
            const count = searchResults.length;
            if (searching && count > 0) {
                resultIndex = (resultIndex + (event.key === Qt.Key_Down ? 1 : count - 1)) % count;
            }
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (searching && resultIndex < searchResults.length) {
                const row = searchResults[resultIndex];
                row.model.trigger(row.index, "", null);
                menu.visible = false;
            }
            event.accepted = true;
            return;
        }
        if (event.text.length === 1 && event.text.charCodeAt(0) >= 32) {
            query += event.text;
            event.accepted = true;
        }
    }

    mainItem: FocusScope {
        id: body

        width: 648
        height: 640
        focus: true

        Keys.onPressed: event => menu.handleKey(event)

        Rectangle {
            width: body.width
            height: body.height
            color: menu.acrylicColor
        }

        // The applications, the places and the tiles. They live inside the
        // mainItem: a PlasmaCore.Dialog's default property takes only items.
    // The window of a place shown as a menu (T30); its rows come from
    // PlacesMenu.qml, one level at a time.
    Component {
        id: placeMenuComponent
        PlacesMenu {}
    }

        Kicker.RootModel {
            id: allApps
            appletInterface: menu.plasmoidItem
            flat: true
            sorted: true
            showSeparators: false
            showAllApps: true
            showRecentApps: false
            showRecentDocs: false
            showPowerSession: false
            highlightNewlyInstalledApps: true
            Component.onCompleted: refresh()
        }
        // Recently installed applications for "Недавно добавленные": the same
        // model, only the entries Kicker tracks as newly installed.
        KItemModels.KSortFilterProxyModel {
            id: newApps
            sourceModel: allApps

            function isNew(sourceRow, sourceParent) {
                const role = sourceModel.KItemModels.KRoleNames.role("isNewlyInstalled");
                return sourceModel.data(sourceModel.index(sourceRow, 0, sourceParent), role) === true;
            }
            filterRowCallback: (sourceRow, sourceParent) => isNew(sourceRow, sourceParent)

            // A proxy row is not a source row: a mapping is what makes the
            // rows launch (the same as MenuRepresentation.qml's FilteredModel).
            function trigger(index, actionId, argument) {
                const sourceRow = mapToSource(this.index(index, 0)).row;
                allApps.trigger(sourceRow, actionId, argument);
            }
        }
        Kicker.RecentUsageModel {
            id: oftenUsed
            favoritesModel: menu.favorites
            shownItems: Kicker.RecentUsageModel.OnlyApps
            ordering: Kicker.RecentUsageModel.Popular
        }
        // The same list without the programs the person took out of it with
        // "Удалить из этого списка" (T54): the usage statistics cannot forget a
        // program, so the shell remembers the choice and leaves the row out.
        KItemModels.KSortFilterProxyModel {
            id: oftenUsedVisible
            sourceModel: oftenUsed

            function isHidden(sourceRow, sourceParent) {
                const role = sourceModel.KItemModels.KRoleNames.role("favoriteId");
                const id = sourceModel.data(sourceModel.index(sourceRow, 0, sourceParent), role);
                return !!id && menu.plasmoidItem.isProgramHidden(id);
            }
            filterRowCallback: (sourceRow, sourceParent) => !isHidden(sourceRow, sourceParent)

            // A proxy row is not a source row (the same as newApps above).
            function trigger(index, actionId, argument) {
                oftenUsed.trigger(mapToSource(this.index(index, 0)).row, actionId, argument);
            }
        }
        Connections {
            target: menu.plasmoidItem
            function onHiddenApplicationsListChanged() { oftenUsedVisible.invalidateFilter(); }
        }
        // The groups, one RunnerModel per group, each asking for the runners of
        // that group by their ids: a runner's name is an English string
        // ("System Settings", "RecentDocuments") and cannot be matched against,
        // while a model built with `runners` holds exactly those runners' rows.
        Instantiator {
            id: groupModels
            model: menu.searchGroups

            delegate: Kicker.RunnerModel {
                required property var modelData
                appletInterface: menu.plasmoidItem
                favoritesModel: menu.favorites
                mergeResults: false
                runners: modelData.ids
                query: menu.query
            }
            onObjectAdded: (index, object) => object.countChanged.connect(menu.rebuildSearch)
        }
        Sessions.SessionManagement { id: session }
        KCoreAddons.KUser { id: kuser }
        Plasma5Support.DataSource {
            id: executable
            engine: "executable"
            connectedSources: []
            onNewData: sourceName => disconnectSource(sourceName)
        }

        // ---- the list of applications, 272 px ----
        Item {
            id: appList
            x: menu.stripWidth
            width: menu.listWidth
            height: body.height

            Item {
                anchors { fill: parent; topMargin: 8; bottomMargin: 8 }

                // Windows 10's list is one scroller: "Недавно добавленные" and
                // "Часто используемые" are its first rows and go up with "Все
                // программы" when the person wheels the list, instead of
                // standing still over a list that scrolls under them (T64).
                ListView {
                    id: appsList
                    width: parent.width
                    height: parent.height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: menu.plasmoidItem.startShowAllApps ? allApps.modelForRow(0) : null
                    section.property: "display"
                    section.criteria: ViewSection.FirstCharacter
                    section.delegate: Item {
                        required property string section
                        width: appsList.width
                        height: 24
                        Text {
                            x: 22
                            anchors.verticalCenter: parent.verticalCenter
                            text: section
                            color: menu.textColor
                            font.pixelSize: menu.sectionFontSize
                        }
                    }
                    delegate: AppRow {
                        width: appsList.width - 8
                        x: 4
                        triggerModel: allApps.modelForRow(0)
                    }
                    // Windows 10's scrollbar is a faint line that shows while the
                    // list moves; a standing one made the menu look plain (T64).
                    PlasmaComponents.ScrollBar.vertical: PlasmaComponents.ScrollBar {
                        opacity: appsList.moving ? 0.6 : 0
                        Behavior on opacity { NumberAnimation { duration: 200 } }
                    }

                    header: Item {
                        // The header keeps its own height: a Column would take
                        // its children's implicit heights, and a ListView has
                        // none (T64, the trap of T05's dialog).
                        readonly property int recentHeight: menu.recentShown
                            ? 14 + Math.min(3, newApps.count) * menu.rowHeight : 0
                        readonly property int frequentHeight: menu.frequentShown
                            ? 14 + Math.min(menu.recentLimit, oftenUsedVisible.count) * menu.rowHeight : 0

                        width: appsList.width
                        height: (recentHeight > 0 ? recentHeight + 10 : 0)
                                + (frequentHeight > 0 ? frequentHeight + 10 : 0)

                        Text {
                            x: 22
                            y: 0
                            width: parent.width - 24
                            height: 14
                            visible: menu.recentShown
                            text: i18n("Недавно добавленные")
                            color: menu.mutedColor
                            font.pixelSize: menu.headerFontSize
                            elide: Text.ElideRight
                        }
                        ListView {
                            y: 14
                            width: parent.width
                            height: visible ? Math.min(3, newApps.count) * menu.rowHeight : 0
                            visible: menu.recentShown
                            interactive: false
                            clip: true
                            model: newApps
                            delegate: AppRow { width: appsList.width - 8; x: 4; triggerModel: newApps }
                        }

                        Text {
                            x: 22
                            y: parent.recentHeight > 0 ? parent.recentHeight + 10 : 0
                            width: parent.width - 24
                            height: 14
                            visible: menu.frequentShown
                            text: i18n("Frequent")
                            color: menu.mutedColor
                            font.pixelSize: menu.headerFontSize
                            elide: Text.ElideRight
                        }
                        ListView {
                            y: (parent.recentHeight > 0 ? parent.recentHeight + 10 : 0) + 14
                            width: parent.width
                            height: visible ? Math.min(menu.recentLimit, oftenUsedVisible.count) * menu.rowHeight : 0
                            visible: menu.frequentShown
                            interactive: false
                            clip: true
                            model: oftenUsedVisible
                            delegate: AppRow {
                                width: appsList.width - 8
                                x: 4
                                triggerModel: oftenUsedVisible
                                frequent: true
                            }
                        }
                    }
                }
            }
        }

        // ---- the Start screen's tiles, the rest of the window ----
        Item {
            id: tiles
            x: appList.x + appList.width
            width: body.width - x - Kirigami.Units.smallSpacing
            height: body.height
            visible: menu.plasmoidItem.startShowFavorites

            Text {
                id: tilesHeader
                x: 8
                y: 20
                width: parent.width - 16
                text: i18n("Start screen")
                color: menu.mutedColor
                font.pixelSize: menu.headerFontSize
                elide: Text.ElideRight
            }
            GridView {
                id: tilesGrid
                anchors { top: tilesHeader.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; topMargin: 6; leftMargin: 4; rightMargin: 8; bottomMargin: 8 }
                cellWidth: menu.tileSize + menu.tileGap
                cellHeight: menu.tileSize + menu.tileGap
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: menu.favorites

                delegate: Item {
                    id: tile
                    required property int index
                    required property var model

                    width: menu.tileSize
                    height: menu.tileSize

                    Rectangle {
                        anchors.fill: parent
                        color: mouse.containsMouse ? menu.tileHoverColor : menu.accentColor
                    }
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 48
                        height: 48
                        source: model.decoration
                    }
                    Text {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 6 }
                        text: model.display
                        color: menu.textColor
                        font.pixelSize: menu.tileFontSize
                        elide: Text.ElideRight
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouseEv => {
                            if (mouseEv.button === Qt.RightButton) {
                                menu.flyout = "";
                                const pos = tile.mapToGlobal(mouseEv.x, mouseEv.y);
                                menu.plasmoidItem.openProgramMenu(tile, pos.x, pos.y, {
                                    favoriteId: model.favoriteId,
                                    url: model.url,
                                    name: model.display,
                                    icon: model.decoration,
                                    launch: function() {
                                        menu.favorites.trigger(index, "", null);
                                    },
                                    frequent: false
                                });
                            } else {
                                // The delegate's `model` is the tile's roles, not
                                // the model: `trigger` lives on the favourites
                                // model itself (AGENTS.md, "Windows 11 Start menu").
                                menu.favorites.trigger(index, "", null);
                                menu.visible = false;
                            }
                        }
                    }
                }
            }
        }

        // ---- the strip of places, 48 px, over the list when it is open ----
        Item {
            id: strip
            width: menu.expanded ? menu.stripExpandedWidth : menu.stripWidth
            height: body.height
            z: 2

            Rectangle {
                anchors.fill: parent
                color: menu.stripColor
                border { color: menu.stripBorderColor; width: 1 }
            }

            // Hovering the strip opens it after half a second, as Windows does,
            // and a hover ends 300 ms after the pointer leaves the whole strip
            // (rows and empty rail alike): one HoverHandler for the strip sees
            // the pointer over its rows too, so moving from a row to the next
            // does not look like leaving (T64).
            Timer {
                id: expandTimer
                interval: 500
                onTriggered: if (!menu.searching) menu.unfoldStrip(true)
            }
            Timer {
                id: collapseTimer
                interval: 300
                // A strip that holds an open flyout or a folder's cascade
                // stays: those hang off the rail's full width (PlacesMenu.qml
                // sets hideOnWindowDeactivate false while a level is open).
                onTriggered: if (!menu.pinned && menu.flyout === "" && menu.hideOnWindowDeactivate) menu.foldStrip(false)
            }

            HoverHandler {
                id: stripHover
                onHoveredChanged: {
                    if (hovered) {
                        collapseTimer.stop();
                        if (!menu.expanded && !menu.pinned && !menu.hoverSuppressed) {
                            expandTimer.restart();
                        }
                    } else {
                        expandTimer.stop();
                        menu.hoverSuppressed = false;
                        if (menu.expanded && !menu.pinned) collapseTimer.restart();
                    }
                }
            }

            StripRow {
                id: expandRow
                y: 0
                glyph: "≡"
                label: ""
                onClicked: {
                    if (menu.pinned || menu.expanded) {
                        menu.foldStrip(true);
                    } else {
                        menu.unfoldStrip(false);
                    }
                }
            }

            Column {
                anchors { left: parent.left; bottom: parent.bottom }
                spacing: 0

                StripRow {
                    id: userRow
                    image: kuser.faceIconUrl.toString().length > 0
                    icon: userRow.image ? kuser.faceIconUrl.toString() : "user-identity"
                    label: kuser.fullName || kuser.loginName
                    onClicked: menu.flyout = menu.flyout === "user" ? "" : "user"
                }
                // The folder places of the strip, as Windows 10's own setting
                // lists them (T30): each one shown, opened as a menu or not
                // shown at all.
                Repeater {
                    model: menu.places
                    delegate: StripRow {
                        required property var modelData
                        icon: modelData.icon
                        label: modelData.label
                        keepOpen: modelData.mode === "menu"
                        onClicked: menu.openPlace(modelData, this)
                    }
                }
                // The main power button does what the settings' "Power button
                // action" says (ST-018); the arrow beside it opens the list of
                // the other actions, as Windows 7 shows them.
                Row {
                    id: powerRowBox
                    width: menu.expanded ? menu.stripExpandedWidth : menu.stripWidth

                    StripRow {
                        id: powerRow
                        width: powerRowBox.width - 16
                        icon: "system-shutdown"
                        label: menu.powerActionLabel
                        onClicked: { menu.visible = false; menu.plasmoidItem.runPowerAction(); }
                    }
                    Item {
                        width: 16
                        height: menu.stripWidth

                        Rectangle {
                            anchors.fill: parent
                            color: powerMoreMouse.containsMouse || menu.flyout === "power"
                                   ? menu.stripHoverColor : "transparent"
                        }
                        Text {
                            anchors.centerIn: parent
                            // Windows shows the arrow of the power row only
                            // while the rail is open (T64).
                            visible: menu.expanded
                            text: "›"
                            color: menu.textColor
                            font.pixelSize: 15
                        }
                        MouseArea {
                            id: powerMoreMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: menu.flyout = menu.flyout === "power" ? "" : "power"
                        }
                    }
                }
            }
        }

        // ---- the flyouts of the strip: power and the user, inside the window
        // so that no second dialog takes the focus from the menu ----
        Item {
            id: powerMenu
            visible: menu.flyout === "power"
            z: 3
            x: 8
            // Above the power button, its bottom on the button's top edge.
            y: body.height - menu.stripWidth - height
            // Wide enough for T23's "Обновить и завершить работу" in full.
            width: 240
            height: powerColumn.implicitHeight + 8

            Rectangle {
                anchors.fill: parent
                color: menu.flyoutColor
                border { color: menu.flyoutBorderColor; width: 1 }
            }
            Column {
                id: powerColumn
                x: 4
                y: 4
                width: parent.width - 8

                StartMenuRow {
                    width: parent.width
                    text: i18n("Спящий режим")
                    visible: session.canSuspend
                    onClicked: { menu.visible = false; session.requestSuspend(); }
                }
                StartMenuRow {
                    width: parent.width
                    text: i18n("Завершение работы")
                    visible: session.canShutdown
                    onClicked: { menu.visible = false; session.requestShutdown(); }
                }
                StartMenuRow {
                    width: parent.width
                    text: i18n("Перезагрузка")
                    visible: session.canReboot
                    onClicked: { menu.visible = false; session.requestReboot(); }
                }
                // T23: Windows 10's two items that install the updates waiting
                // for the next boot, then shut down or restart (UPD-002). They
                // are here only while there are such updates.
                StartMenuRow {
                    width: parent.width
                    text: i18n("Update and shut down")
                    visible: menu.plasmoidItem.updatesReady && session.canShutdown
                    onClicked: { menu.visible = false; menu.plasmoidItem.updateThenPower(false); }
                }
                StartMenuRow {
                    width: parent.width
                    text: i18n("Update and restart")
                    visible: menu.plasmoidItem.updatesReady && session.canReboot
                    onClicked: { menu.visible = false; menu.plasmoidItem.updateThenPower(true); }
                }
            }
        }
        Item {
            id: userMenu
            visible: menu.flyout === "user"
            z: 3
            x: 8
            // Above the avatar: it is the fifth row of the strip from the bottom.
            y: body.height - 5 * menu.stripWidth - height
            width: 200
            height: userColumn.implicitHeight + 8

            Rectangle {
                anchors.fill: parent
                color: menu.flyoutColor
                border { color: menu.flyoutBorderColor; width: 1 }
            }
            Column {
                id: userColumn
                x: 4
                y: 4
                width: parent.width - 8

                StartMenuRow {
                    width: parent.width
                    text: i18n("Заблокировать")
                    onClicked: { menu.visible = false; session.requestLock(); }
                }
                StartMenuRow {
                    width: parent.width
                    text: i18n("Выход")
                    visible: session.canLogout
                    onClicked: { menu.visible = false; session.requestLogout(); }
                }
            }
        }
        // A click outside any flyout closes it, as in Windows.
        MouseArea {
            anchors.fill: parent
            z: 1
            visible: menu.flyout !== ""
            onClicked: menu.flyout = ""
        }

        // ---- the search: results in place of the menu, first row selected ----
        Rectangle {
            id: searchOverlay
            visible: menu.searching
            z: 4
            width: body.width
            height: body.height
            color: menu.searchColor

            // Windows 10 has no search field of its own in the Start menu: the
            // text is typed in the taskbar's box, which keeps it while the
            // menu shows the results. The field is drawn only when the panel
            // has none (its icon or label), so that a search always shows
            // somewhere what was typed (T64).
            Rectangle {
                id: searchBox
                visible: menu.ownSearchField
                x: 12
                y: 12
                width: parent.width - 24
                height: 34
                color: menu.searchBoxColor
                border { color: menu.searchBorderColor; width: 1 }

                Text {
                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                    verticalAlignment: Text.AlignVCenter
                    text: menu.query
                    color: menu.textColor
                    font.pixelSize: menu.listFontSize
                    elide: Text.ElideRight
                }
            }
            ListView {
                id: resultsList
                anchors.top: menu.ownSearchField ? searchBox.bottom : parent.top
                anchors.topMargin: menu.ownSearchField ? 6 : 8
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 4; rightMargin: 4; bottomMargin: 4 }
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: menu.searching ? menu.searchRows : null
                delegate: Item {
                    id: resultRow
                    required property var modelData

                    readonly property bool header: modelData.kind === "header"
                    readonly property var source: header ? null : modelData.model
                    readonly property bool selected: !header && modelData.result === menu.resultIndex

                    width: resultsList.width
                    height: header ? 26 : menu.rowHeight

                    Text {
                        visible: resultRow.header
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: resultRow.header ? resultRow.modelData.title : ""
                        color: menu.mutedColor
                        font.pixelSize: menu.headerFontSize
                    }
                    Rectangle {
                        visible: !resultRow.header
                        anchors.fill: parent
                        color: resultRow.selected ? menu.rowSelectedColor
                                                  : (resMouse.containsMouse ? menu.hoverColor : "transparent")
                    }
                    Kirigami.Icon {
                        visible: !resultRow.header
                        x: 20
                        anchors.verticalCenter: parent.verticalCenter
                        width: menu.iconSize
                        height: menu.iconSize
                        source: resultRow.source ? resultRow.source.data(resultRow.source.index(resultRow.modelData.index, 0), Qt.DecorationRole) : ""
                    }
                    Text {
                        visible: !resultRow.header
                        anchors { left: parent.left; leftMargin: menu.iconBox + 16; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        text: resultRow.source ? resultRow.source.data(resultRow.source.index(resultRow.modelData.index, 0), Qt.DisplayRole) : ""
                        color: menu.textColor
                        font.pixelSize: menu.listFontSize
                        elide: Text.ElideRight
                    }
                    MouseArea {
                        id: resMouse
                        anchors.fill: parent
                        hoverEnabled: !resultRow.header
                        enabled: !resultRow.header
                        onClicked: {
                            menu.resultIndex = resultRow.modelData.result;
                            resultRow.source.trigger(resultRow.modelData.index, "", null);
                            menu.visible = false;
                        }
                    }
                }
                PlasmaComponents.ScrollBar.vertical: PlasmaComponents.ScrollBar {}
            }
        }

        // ---- the rows ----

        // One line of a list: icon 24 in a 32 px square, white 9 pt.
        component AppRow: Item {
            id: appRow

            required property int index
            required property var model
            // The model that launches the row: inside a delegate `model` is the
            // row's roles and has no `trigger` (AGENTS.md, "Windows 11 Start
            // menu"), so every list passes its own model here.
            property var triggerModel
            // The row comes from the "frequently used" list (T54): its menu
            // can take it out of that list.
            property bool frequent: false

            height: menu.rowHeight

            Rectangle {
                anchors.fill: parent
                color: appMouse.containsMouse ? menu.hoverColor : "transparent"
            }
            Kirigami.Icon {
                x: 20
                anchors.verticalCenter: parent.verticalCenter
                width: menu.iconSize
                height: menu.iconSize
                source: appRow.model ? appRow.model.decoration : ""
            }
            Text {
                anchors { left: parent.left; leftMargin: menu.iconBox + 16; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                text: appRow.model ? appRow.model.display : ""
                color: menu.textColor
                font.pixelSize: menu.listFontSize
                elide: Text.ElideRight
            }
            MouseArea {
                id: appMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouseEv => {
                    // T54: Windows' right click on a program of the list.
                    if (mouseEv.button === Qt.RightButton) {
                        const pos = appRow.mapToGlobal(mouseEv.x, mouseEv.y);
                        menu.plasmoidItem.openProgramMenu(appRow, pos.x, pos.y, {
                            favoriteId: appRow.model.favoriteId,
                            url: appRow.model.url,
                            name: appRow.model.display,
                            icon: appRow.model.decoration,
                            launch: function() {
                                if (appRow.triggerModel && appRow.triggerModel.trigger) {
                                    appRow.triggerModel.trigger(appRow.index, "", null);
                                }
                            },
                            frequent: appRow.frequent
                        });
                        return;
                    }
                    if (appRow.triggerModel && appRow.triggerModel.trigger) {
                        appRow.triggerModel.trigger(appRow.index, "", null);
                    }
                    menu.visible = false;
                }
            }
        }

        // One line of the strip: only the 48 px icon until the strip is open,
        // then the icon and its label, as Windows 10 shows them.
        component StripRow: Item {
            id: stripRow

            property string icon: ""
            property string glyph: ""
            property bool image: false
            property string label: ""
            // Our own white drawing of the place (T64), if it has one.
            property string art: menu.stripArt(icon)
            // A place shown as a menu keeps the strip open: its cascade is put
            // beside the strip's full width, and closing it would put the
            // level over the list (T30).
            property bool keepOpen: false
            signal clicked

            width: menu.expanded ? menu.stripExpandedWidth : menu.stripWidth
            height: menu.stripWidth

            Rectangle {
                anchors.fill: parent
                color: stripMouse.containsMouse ? menu.stripHoverColor : "transparent"
            }
            // White line art, as Windows 10 draws the strip whatever the
            // colour scheme says (T64). The icon theme's pictures are in colour
            // (T73) and its "-symbolic" files are colour pictures too, so the
            // four places Windows draws itself are ours (pics/strip-*.svg).
            Image {
                visible: !stripRow.image && stripRow.glyph === "" && stripRow.art !== ""
                anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 12 }
                width: menu.iconSize
                height: menu.iconSize
                sourceSize { width: menu.iconSize * 2; height: menu.iconSize * 2 }
                fillMode: Image.PreserveAspectFit
                source: stripRow.art
            }
            Kirigami.Icon {
                visible: !stripRow.image && stripRow.glyph === "" && stripRow.art === ""
                anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 12 }
                width: menu.iconSize
                height: menu.iconSize
                source: stripRow.icon
            }
            Image {
                visible: stripRow.image
                anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 12 }
                width: menu.iconSize
                height: menu.iconSize
                fillMode: Image.PreserveAspectFit
                source: stripRow.image ? stripRow.icon : ""
            }
            Text {
                visible: stripRow.glyph !== ""
                anchors.centerIn: parent
                text: stripRow.glyph
                color: menu.textColor
                font.pixelSize: 22
            }
            Text {
                visible: menu.expanded && stripRow.label !== ""
                anchors { left: parent.left; leftMargin: menu.iconBox + 12; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                text: stripRow.label
                color: menu.textColor
                font.pixelSize: 11
                elide: Text.ElideRight
            }
            MouseArea {
                id: stripMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    stripRow.clicked();
                    // A click on a place folds the open strip, as in Windows;
                    // the pointer is still on the rail, so a hover must not
                    // open it again until it has left it.
                    if (stripRow.glyph === "" && !stripRow.keepOpen) menu.foldStrip(true);
                }
            }
        }
    }
}
