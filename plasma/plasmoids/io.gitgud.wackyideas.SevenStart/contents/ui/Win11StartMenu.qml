// SPDX-License-Identifier: GPL-2.0-or-later

// The Windows 11 Start menu (T10): the search field at the top, the grid of
// pinned applications, the recommendations of recently opened documents, and
// the strip with the user and the power button at the bottom. "All apps"
// replaces the grid and the recommendations with the alphabetical list.
//
// The numbers are the ones of the reference Windows 11 the stand was measured
// against (research/vm/win11/scenes/reference/start.png, 1024x768): the window
// is 640 wide and 665 high over a 48 px taskbar (40 px from the top, 15 above
// the taskbar), a 32 px margin at its sides, a 32 px search pill under a 30 px
// gap, the pinned cell 96x84 with a 32 px icon, the rows 36 px high, the strip
// 64 px. The window is centred on the screen and opens with a 12 px gap above
// the taskbar, as the menu does in Windows 11. They all live here, not in the
// places that draw with them.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.private.kicker as Kicker
import org.kde.plasma.private.sessions as Sessions
import org.kde.kirigami as Kirigami
import org.kde.coreaddons as KCoreAddons
import org.aeroshell.style

PlasmaCore.Dialog {
    id: menu

    required property var plasmoidItem
    required property var favorites
    required property Item button

    // ---- the numbers and colours of Windows 11 (light theme, the only one 11
    // has): the window, the margins, the cells, the rows ----
    readonly property int windowWidth: 640
    readonly property int windowMaximumHeight: 720
    readonly property int windowGap: 12
    readonly property int sideMargin: 32
    readonly property int searchHeight: 32
    readonly property int headerHeight: 28
    readonly property int pinnedColumns: 6
    readonly property int pinnedRows: 3
    readonly property int pinnedCellWidth: 96
    readonly property int pinnedCellHeight: 84
    readonly property int recommendedColumns: 2
    readonly property int recommendedRows: 3
    readonly property int recommendedCellHeight: 56
    readonly property int iconSize: menu.plasmoidItem.startLargeIcons ? 32 : 24
    readonly property int rowIconSize: menu.plasmoidItem.startLargeIcons ? 24 : 16
    readonly property int recentLimit: menu.plasmoidItem.startRecentCount
    readonly property string powerActionLabel: menu.plasmoidItem.startPowerActionLabel
    readonly property int rowHeight: 44
    readonly property int stripHeight: 64
    readonly property int cornerRadius: 8

    // ---- the colours of the menu, from the style's colour inputs and
    // formulas (ST-017, COL-003): styles/*.json describes the "start.eleven.*"
    // colours, so this layout is drawn in the colours of whatever style is
    // applied, and none of them is written here ----
    readonly property color windowColor: Style.colours["start.eleven.window"]
    readonly property color borderColor: Style.colours["start.eleven.border"]
    readonly property color cardColor: Style.colours["start.eleven.card"]
    readonly property color stripColor: Style.colours["start.eleven.strip"]
    readonly property color flyoutColor: Style.colours["start.eleven.flyout"]
    readonly property color textColor: Style.colours["start.eleven.text"]
    readonly property color mutedColor: Style.colours["start.eleven.muted"]
    readonly property color hoverColor: Style.colours["start.eleven.hover"]
    readonly property color selectedColor: Style.colours["start.eleven.selected"]
    readonly property color accentColor: Style.colours["start.eleven.accent"]

    readonly property int labelFontSize: 12
    readonly property int headerFontSize: 12
    readonly property int smallFontSize: 11

    readonly property bool searching: searchField.text.length > 0
    // "All apps": the alphabetical list in place of the grid and the
    // recommendations.
    property bool allAppsView: false
    property int resultIndex: 0
    // Which flyout is open: "", "power", "user".
    property string flyout: ""

    location: PlasmaCore.Types.Floating
    flags: Qt.WindowStaysOnTopHint
    hideOnWindowDeactivate: true
    appletInterface: plasmoidItem
    backgroundHints: PlasmaCore.Types.NoBackground
    title: "aeroshell-win11-start"
    width: windowWidth
    height: windowMaximumHeight

    // Windows 11 centres Start on the screen, not over its button: the window
    // sits in the middle with a gap above the taskbar, however wide the panel
    // is and wherever the Start button is (11 centres it, TB-014).
    function place() {
        // At creation the applet's objects (and the button) are not there yet:
        // onHeightChanged already runs then.
        if (!plasmoidItem || !button) {
            return;
        }
        const edge = plasmoidItem.Plasmoid.location;
        const vertical = edge === PlasmaCore.Types.LeftEdge || edge === PlasmaCore.Types.RightEdge;
        // The panel's thickness is the button's own side across the panel
        // (`Plasmoid.containment.thickness` comes back undefined here).
        const thickness = vertical ? button.width : button.height;
        const scrW = button.Screen ? button.Screen.width : 1366;
        const scrH = button.Screen ? button.Screen.height : 768;
        const available = Math.max(320, scrH - (vertical ? 0 : thickness) - 2 * windowGap);
        const target = Math.min(windowMaximumHeight, available);
        if (height !== target) {
            height = target;
        }
        x = Math.round((scrW - width) / 2);
        if (edge === PlasmaCore.Types.TopEdge) {
            y = thickness + windowGap;
        } else if (edge === PlasmaCore.Types.BottomEdge) {
            y = scrH - thickness - windowGap - height;
        } else {
            y = Math.max(windowGap, Math.round((scrH - height) / 2));
        }
    }
    function toggle() {
        if (visible) {
            closeAnimated();
        } else {
            visible = true;
        }
    }

    // ANIM-003: Windows 11's flyouts and Start slide up from below as they
    // appear and slide down as they go (Microsoft, "Motion in Windows"):
    // 24 px and a fade over 200 ms here. The switch stops both at once.
    readonly property int slideDistance: 24
    function closeAnimated() {
        if (!visible) {
            return;
        }
        if (!Style.animations) {
            visible = false;
            return;
        }
        closingAnimation.restart();
    }
    onVisibleChanged: {
        if (visible) {
            // A place's cascade keeps this menu up while it is open
            // (PlacesMenu.qml sets this to false and puts it back).
            hideOnWindowDeactivate = true;
            // The program menu of a right click (T54) is drawn in this menu's
            // flyout colours and closes with it.
            plasmoidItem.startMenuWindow = menu;
            plasmoidItem.startMenuColors = ({
                background: menu.flyoutColor,
                text: menu.textColor,
                separator: menu.borderColor,
                highlight: menu.hoverColor,
                highlightText: menu.textColor,
                border: menu.borderColor
            });
            allAppsView = false;
            flyout = "";
            resultIndex = 0;
            searchField.text = "";
            if (plasmoidItem) {
                plasmoidItem.refreshUpdates();
            }
            place();
            requestActivate();
            searchField.forceActiveFocus();
            if (Style.animations) {
                openingAnimation.restart();
            }
        } else {
            allAppsView = false;
            flyout = "";
            searchField.text = "";
        }
    }
    onHeightChanged: place()

    // Typing replaces the menu with the results of the search; the first of
    // them is selected, Enter starts it (ST-002).
    onSearchingChanged: if (searching) resultIndex = 0

    function runResult(index) {
        const results = runnerResults();
        if (results && index < results.count) {
            results.trigger(index, "", null);
            menu.closeAnimated();
        }
    }
    function runnerResults() {
        return runnerModel.count > 0 ? runnerModel.modelForRow(0) : null;
    }

    // ---- the row of folders in the strip (ST-018, T30) ----
    // Windows 11's own "Folders" switch: the icons beside the power button, one
    // per place, each a link or a menu of the folder (PlacesMenu.qml). Off by
    // default - 11's Start has no such row until it is asked for.
    readonly property var places: {
        const places = [];
        const list = plasmoidItem.startPlaceList;
        for (let i = 0; i < list.length; ++i) {
            const mode = plasmoidItem.startPlaceMode(list[i].id);
            // The row is Windows 11's "Folders": folders only, no commands.
            if (mode !== "hidden" && list[i].kind === "folder") {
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
        const level = placeMenuComponent.createObject(menu);
        level.folderUrl = place.target;
        level.theme = ({
            background: menu.flyoutColor,
            text: menu.textColor,
            separator: menu.borderColor,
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
        Qt.openUrlExternally(place.target);
        menu.closeAnimated();
    }

    // Esc steps back one thing at a time, as in Windows: the search, the "all
    // apps" list, then the window.
    function stepBack() {
        if (searching) {
            searchField.text = "";
        } else if (allAppsView) {
            allAppsView = false;
        } else if (flyout !== "") {
            flyout = "";
        } else {
            menu.closeAnimated();
        }
    }

    mainItem: Rectangle {
        id: body
        width: menu.width
        height: menu.height
        radius: menu.cornerRadius
        color: menu.windowColor
        border { color: menu.borderColor; width: 1 }

        // ANIM-003: Windows 11's flyouts and Start slide up from below as they
        // appear and slide down as they go (Microsoft, "Motion in Windows"):
        // 24 px and a fade over 200 ms here. The switch stops both at once.
        // The animations live in the mainItem: a Dialog's own children are its
        // items, not animations.
        SequentialAnimation {
            id: closingAnimation
            ParallelAnimation {
                NumberAnimation {
                    target: body
                    property: "y"
                    to: menu.slideDistance
                    duration: Style.animations ? 150 : 0
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.35, 0, 0, 1, 1, 1]
                }
                NumberAnimation {
                    target: body
                    property: "opacity"
                    to: 0
                    duration: Style.animations ? 150 : 0
                    easing.type: Easing.Linear
                }
            }
            ScriptAction {
                script: {
                    menu.visible = false;
                    body.opacity = 1;
                    body.y = 0;
                }
            }
        }
        SequentialAnimation {
            id: openingAnimation
            ParallelAnimation {
                NumberAnimation {
                    target: body
                    property: "y"
                    from: menu.slideDistance
                    to: 0
                    duration: Style.animations ? 200 : 0
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0, 0, 0, 1, 1, 1]
                }
                NumberAnimation {
                    target: body
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: Style.animations ? 150 : 0
                    easing.type: Easing.Linear
                }
            }
        }

        // The models live inside the mainItem: a PlasmaCore.Dialog's default
        // property takes only items.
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
            Component.onCompleted: refresh()
        }

        // The window of a place shown as a menu (T30); its rows come from
        // PlacesMenu.qml, one level at a time.
        Component {
            id: placeMenuComponent
            PlacesMenu {}
        }

        // "Recommended": what was opened recently. `AppsAndDocs` is the closest
        // the model offers to Windows 11, which recommends recently added apps
        // as well as files; `OnlyDocs` showed nothing at all on the stand.
        Kicker.RecentUsageModel {
            id: recentDocs
            favoritesModel: menu.favorites
            shownItems: Kicker.RecentUsageModel.AppsAndDocs
            ordering: Kicker.RecentUsageModel.Recent
        }
        Kicker.RunnerModel {
            id: runnerModel
            appletInterface: menu.plasmoidItem
            favoritesModel: menu.favorites
            mergeResults: true
            query: searchField.text
        }
        Sessions.SessionManagement { id: session }
        KCoreAddons.KUser { id: kuser }

        // ---- the search: a pill with a magnifier, ready for typing ----
        Rectangle {
            id: searchBox
            x: menu.sideMargin
            y: menu.sideMargin
            width: parent.width - 2 * menu.sideMargin
            height: menu.searchHeight
            radius: height / 2
            color: menu.cardColor
            border { color: menu.borderColor; width: 1 }

            Kirigami.Icon {
                id: searchIcon
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 16
                source: "search"
                color: menu.mutedColor
            }
            TextInput {
                id: searchField
                anchors { left: searchIcon.right; leftMargin: 10; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                height: parent.height
                verticalAlignment: TextInput.AlignVCenter
                color: menu.textColor
                font.pixelSize: menu.labelFontSize + 1
                selectByMouse: true
                clip: true
                focus: true
                onTextChanged: menu.resultIndex = 0
                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    visible: searchField.text.length === 0 && !searchField.preeditText.length
                    text: i18n("Search for apps, settings, and documents")
                    color: menu.mutedColor
                    font: searchField.font
                    elide: Text.ElideRight
                }
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) {
                        menu.stepBack();
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        if (menu.searching) {
                            menu.runResult(menu.resultIndex);
                        }
                    } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
                        const results = menu.runnerResults();
                        if (menu.searching && results && results.count > 0) {
                            menu.resultIndex = (menu.resultIndex
                                                + (event.key === Qt.Key_Down ? 1 : results.count - 1))
                                               % results.count;
                        }
                    } else {
                        return;
                    }
                    event.accepted = true;
                }
            }
        }

        // ---- "Pinned" and "Recommended", what the menu shows by default ----
        Item {
            id: pinnedArea
            visible: !menu.searching && !menu.allAppsView
            x: menu.sideMargin
            y: searchBox.y + searchBox.height + 24
            width: body.width - 2 * menu.sideMargin
            height: body.height - y - menu.stripHeight - 12

            Text {
                id: pinnedHeader
                anchors { left: parent.left; top: parent.top }
                height: menu.headerHeight
                verticalAlignment: Text.AlignVCenter
                text: i18n("Pinned")
                visible: menu.plasmoidItem.startShowFavorites
                color: menu.textColor
                font { pixelSize: menu.headerFontSize; bold: true }
            }
            HeaderButton {
                id: allAppsButton
                anchors { right: parent.right; top: parent.top }
                height: menu.headerHeight
                text: i18n("All apps") + "  ›"
                visible: menu.plasmoidItem.startShowAllApps
                onClicked: menu.allAppsView = true
            }

            GridView {
                id: pinnedGrid
                anchors { left: parent.left; right: parent.right; top: pinnedHeader.bottom; topMargin: 8 }
                height: menu.plasmoidItem.startShowFavorites
                        ? Math.min(menu.pinnedRows, Math.ceil(count / menu.pinnedColumns)) * menu.pinnedCellHeight : 0
                cellWidth: parent.width / menu.pinnedColumns
                cellHeight: menu.pinnedCellHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: menu.favorites

                delegate: Item {
                    id: pinnedCell
                    required property int index
                    required property var model

                    width: menu.pinnedCellWidth
                    height: menu.pinnedCellHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 4
                        color: pinnedMouse.containsMouse ? menu.hoverColor : "transparent"
                    }
                    Kirigami.Icon {
                        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 8 }
                        width: menu.iconSize
                        height: menu.iconSize
                        source: model.decoration
                    }
                    Text {
                        anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 48; leftMargin: 4; rightMargin: 4 }
                        text: model.display
                        color: menu.textColor
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        font.pixelSize: menu.labelFontSize
                    }
                    MouseArea {
                        id: pinnedMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouseEv => {
                            // T54: Windows' right click on a pinned program.
                            if (mouseEv.button === Qt.RightButton) {
                                const pos = pinnedCell.mapToGlobal(mouseEv.x, mouseEv.y);
                                menu.plasmoidItem.openProgramMenu(pinnedCell, pos.x, pos.y, {
                                    favoriteId: model.favoriteId,
                                    url: model.url,
                                    name: model.display,
                                    icon: model.decoration,
                                    launch: function() { menu.favorites.trigger(index, "", null); },
                                    frequent: false
                                });
                                return;
                            }
                            // The delegate's `model` is the row's roles, not the
                            // QAbstractItemModel: the invokable `trigger` lives on
                            // the model the window holds (T10).
                            menu.favorites.trigger(index, "", null);
                            menu.closeAnimated();
                        }
                    }
                }
            }

            Text {
                id: recommendedHeader
                anchors { left: parent.left; top: pinnedGrid.bottom; topMargin: 20 }
                height: menu.headerHeight
                verticalAlignment: Text.AlignVCenter
                visible: recentDocs.count > 0 && menu.recentLimit > 0 && menu.plasmoidItem.startShowRecent
                text: i18n("Recommended")
                color: menu.textColor
                font { pixelSize: menu.headerFontSize; bold: true }
            }
            HeaderButton {
                anchors { right: parent.right; top: pinnedGrid.bottom; topMargin: 20 }
                height: menu.headerHeight
                visible: recentDocs.count > 0 && menu.recentLimit > 0 && menu.plasmoidItem.startShowRecent
                text: i18n("More") + "  ›"
                // Windows' "More" opens the whole history of recent files; the
                // KIO "recentlyused" place is the same list.
                onClicked: {
                    Qt.openUrlExternally("recentlyused:/");
                    menu.closeAnimated();
                }
            }

            GridView {
                id: recommendedGrid
                anchors { left: parent.left; right: parent.right; top: recommendedHeader.bottom; topMargin: 8 }
                height: visible ? Math.min(menu.recommendedRows,
                                           Math.ceil(Math.min(count, menu.recentLimit) / menu.recommendedColumns)) * menu.recommendedCellHeight : 0
                visible: recentDocs.count > 0 && menu.recentLimit > 0 && menu.plasmoidItem.startShowRecent
                cellWidth: parent.width / menu.recommendedColumns
                cellHeight: menu.recommendedCellHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: recentDocs

                delegate: Item {
                    id: recentCell
                    required property int index
                    required property var model

                    width: recommendedGrid.cellWidth
                    height: menu.recommendedCellHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 4
                        color: recentMouse.containsMouse ? menu.hoverColor : "transparent"
                    }
                    Kirigami.Icon {
                        id: recentIcon
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: menu.iconSize
                        height: menu.iconSize
                        source: model.decoration
                    }
                    Text {
                        anchors { left: recentIcon.right; leftMargin: 12; right: parent.right; rightMargin: 8; top: parent.top; topMargin: 10 }
                        text: model.display
                        color: menu.textColor
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        font.pixelSize: menu.labelFontSize
                    }
                    Text {
                        anchors { left: recentIcon.right; leftMargin: 12; right: parent.right; rightMargin: 8; top: parent.top; topMargin: 27 }
                        // Kicker keeps no "when it was opened" in the model; the
                        // row says what Windows says for a file opened today.
                        text: model.description ? model.description : i18n("Recently")
                        color: menu.mutedColor
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        font.pixelSize: menu.smallFontSize
                    }
                    MouseArea {
                        id: recentMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouseEv => {
                            if (mouseEv.button === Qt.RightButton) {
                                const pos = recentCell.mapToGlobal(mouseEv.x, mouseEv.y);
                                menu.plasmoidItem.openProgramMenu(recentCell, pos.x, pos.y, {
                                    favoriteId: model.favoriteId,
                                    url: model.url,
                                    name: model.display,
                                    icon: model.decoration,
                                    launch: function() { recentDocs.trigger(index, "", null); },
                                    frequent: false
                                });
                                return;
                            }
                            recentDocs.trigger(index, "", null);
                            menu.closeAnimated();
                        }
                    }
                }
            }
        }

        // ---- "All apps": the alphabetical list with its letters ----
        Item {
            id: allAppsArea
            visible: menu.allAppsView && !menu.searching && menu.plasmoidItem.startShowAllApps
            x: menu.sideMargin
            y: searchBox.y + searchBox.height + 16
            width: body.width - 2 * menu.sideMargin
            height: body.height - y - menu.stripHeight - 12

            Text {
                id: allAppsTitle
                anchors { left: parent.left; top: parent.top }
                height: menu.headerHeight
                verticalAlignment: Text.AlignVCenter
                text: i18n("All apps")
                color: menu.textColor
                font { pixelSize: menu.headerFontSize; bold: true }
            }
            HeaderButton {
                anchors { right: parent.right; top: parent.top }
                height: menu.headerHeight
                text: "‹  " + i18n("Back")
                onClicked: menu.allAppsView = false
            }

            ListView {
                id: appsList
                anchors { left: parent.left; right: parent.right; top: allAppsTitle.bottom; topMargin: 8; bottom: parent.bottom }
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: allApps.count > 0 ? allApps.modelForRow(0) : null
                section.property: "display"
                section.criteria: ViewSection.FirstCharacter
                section.delegate: Item {
                    required property string section
                    width: appsList.width
                    height: 28
                    Text {
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: section
                        color: menu.mutedColor
                        font { pixelSize: menu.smallFontSize; bold: true }
                    }
                }
                delegate: Item {
                    id: allAppsRow
                    required property int index
                    required property var model

                    width: appsList.width
                    height: menu.rowHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 1
                        radius: 4
                        color: appMouse.containsMouse ? menu.hoverColor : "transparent"
                    }
                    Kirigami.Icon {
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        width: menu.rowIconSize
                        height: menu.rowIconSize
                        source: model.decoration
                    }
                    Text {
                        anchors { left: parent.left; leftMargin: 48; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        text: model.display
                        color: menu.textColor
                        font.pixelSize: menu.labelFontSize
                        elide: Text.ElideRight
                    }
                    MouseArea {
                        id: appMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouseEv => {
                            if (mouseEv.button === Qt.RightButton) {
                                const pos = allAppsRow.mapToGlobal(mouseEv.x, mouseEv.y);
                                menu.plasmoidItem.openProgramMenu(allAppsRow, pos.x, pos.y, {
                                    favoriteId: model.favoriteId,
                                    url: model.url,
                                    name: model.display,
                                    icon: model.decoration,
                                    launch: function() { allApps.modelForRow(0).trigger(index, "", null); },
                                    frequent: false
                                });
                                return;
                            }
                            allApps.modelForRow(0).trigger(index, "", null);
                            menu.closeAnimated();
                        }
                    }
                }
                PlasmaComponents.ScrollBar.vertical: PlasmaComponents.ScrollBar {}
            }
        }

        // ---- the search results, in place of the grid: the first row is
        // selected, Enter starts it ----
        Item {
            id: resultsArea
            visible: menu.searching
            x: menu.sideMargin
            y: searchBox.y + searchBox.height + 16
            width: body.width - 2 * menu.sideMargin
            height: body.height - y - menu.stripHeight - 12

            ListView {
                id: resultsList
                anchors.fill: parent
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: menu.searching ? menu.runnerResults() : null
                delegate: Item {
                    id: resultRow
                    required property int index
                    required property var model

                    readonly property bool selected: index === menu.resultIndex

                    width: resultsList.width
                    height: menu.rowHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 1
                        radius: 4
                        color: resultRow.selected ? menu.selectedColor
                                                  : (resultMouse.containsMouse ? menu.hoverColor : "transparent")
                    }
                    // Windows 11 marks the selected row with an accent bar on
                    // its left edge.
                    Rectangle {
                        visible: resultRow.selected
                        anchors { left: parent.left; leftMargin: 2; top: parent.top; topMargin: 8; bottom: parent.bottom; bottomMargin: 8 }
                        width: 3
                        radius: 1.5
                        color: menu.accentColor
                    }
                    Kirigami.Icon {
                        x: 16
                        anchors.verticalCenter: parent.verticalCenter
                        width: menu.rowIconSize
                        height: menu.rowIconSize
                        source: resultRow.model.decoration
                    }
                    Column {
                        anchors { left: parent.left; leftMargin: 52; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        spacing: 1

                        Text {
                            width: parent.width
                            text: resultRow.model.display
                            color: menu.textColor
                            font.pixelSize: menu.labelFontSize
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            visible: text.length > 0
                            text: resultRow.model.description ? resultRow.model.description : ""
                            color: menu.mutedColor
                            font.pixelSize: menu.smallFontSize
                            elide: Text.ElideRight
                        }
                    }
                    MouseArea {
                        id: resultMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            menu.resultIndex = resultRow.index;
                            menu.runResult(resultRow.index);
                        }
                    }
                }
                PlasmaComponents.ScrollBar.vertical: PlasmaComponents.ScrollBar {}
            }
        }

        // ---- the strip: the user, the name and the power button ----
        Item {
            id: strip
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: menu.stripHeight

            Rectangle {
                anchors.fill: parent
                radius: menu.cornerRadius
                color: menu.stripColor
            }
            // The strip's own top corners are square: only its bottom ones are
            // the window's.
            Rectangle {
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: parent.height - menu.cornerRadius
                color: menu.stripColor
            }
            Rectangle {
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: 1
                color: menu.borderColor
            }

            Item {
                id: userButton
                x: menu.sideMargin
                anchors.verticalCenter: parent.verticalCenter
                width: 240
                height: parent.height

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 8
                    radius: 4
                    color: userMouse.containsMouse ? menu.hoverColor : "transparent"
                }
                Image {
                    id: avatar
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32
                    height: 32
                    source: kuser.faceIconUrl.toString().length > 0 ? kuser.faceIconUrl : ""
                    fillMode: Image.PreserveAspectFit
                    visible: source.toString().length > 0
                }
                Kirigami.Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 8
                    width: 32
                    height: 32
                    visible: kuser.faceIconUrl.toString().length === 0
                    source: "user-identity"
                }
                Text {
                    anchors { left: avatar.right; leftMargin: 12; right: parent.right; verticalCenter: parent.verticalCenter }
                    text: kuser.fullName || kuser.loginName
                    color: menu.textColor
                    font.pixelSize: menu.labelFontSize
                    elide: Text.ElideRight
                }
                MouseArea {
                    id: userMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: menu.flyout = menu.flyout === "user" ? "" : "user"
                }
            }

            Item {
                id: powerButton
                anchors { right: parent.right; rightMargin: menu.sideMargin - 8; verticalCenter: parent.verticalCenter }
                width: 40
                height: 40

                Rectangle {
                    anchors.fill: parent
                    radius: 4
                    color: powerMouse.containsMouse ? menu.hoverColor : "transparent"
                }
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    source: "system-shutdown"
                    color: menu.textColor
                }
                MouseArea {
                    id: powerMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: { menu.closeAnimated(); menu.plasmoidItem.runPowerAction(); }
                }
            }

            // The arrow of Windows' power button: the other actions, in the
            // flyout above the strip. The button itself does what the settings'
            // "Power button action" says (ST-018).
            Item {
                id: powerMore
                anchors { right: powerButton.left; rightMargin: 2; verticalCenter: powerButton.verticalCenter }
                width: 20
                height: 40

                Rectangle {
                    anchors.fill: parent
                    radius: 4
                    color: moreMouse.containsMouse || menu.flyout === "power" ? menu.hoverColor : "transparent"
                }
                Text {
                    anchors.centerIn: parent
                    text: "›"
                    color: menu.textColor
                    font.pixelSize: 15
                }
                MouseArea {
                    id: moreMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: menu.flyout = menu.flyout === "power" ? "" : "power"
                }
            }

            // The row of folders beside the power button (ST-018, T30): only
            // the places the settings show, nothing until one is asked for.
            Row {
                id: folderRow
                anchors { right: powerMore.left; rightMargin: 8; verticalCenter: powerButton.verticalCenter }
                spacing: 4
                visible: menu.places.length > 0

                Repeater {
                    model: menu.places
                    delegate: Item {
                        id: folderButton
                        required property var modelData

                        width: 40
                        height: 40

                        Rectangle {
                            anchors.fill: parent
                            radius: 4
                            color: folderMouse.containsMouse ? menu.hoverColor : "transparent"
                        }
                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            source: folderButton.modelData.icon
                            color: menu.textColor
                        }
                        MouseArea {
                            id: folderMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: menu.openPlace(folderButton.modelData, folderButton)
                        }
                    }
                }
            }
        }

        // ---- the flyouts of the strip: power and the user, inside the window
        // so that no second dialog takes the focus away ----
        Rectangle {
            id: powerMenu
            visible: menu.flyout === "power"
            z: 3
            width: 220
            height: powerColumn.implicitHeight + 8
            x: body.width - menu.sideMargin + 8 - width
            y: body.height - menu.stripHeight - height - 4
            radius: 8
            color: menu.flyoutColor
            border { color: menu.borderColor; width: 1 }

            Column {
                id: powerColumn
                x: 4
                y: 4
                width: parent.width - 8

                MenuRow {
                    width: parent.width
                    text: i18n("Sleep")
                    visible: session.canSuspend
                    onClicked: { menu.closeAnimated(); session.requestSuspend(); }
                }
                MenuRow {
                    width: parent.width
                    text: i18n("Shut down")
                    visible: session.canShutdown
                    onClicked: { menu.closeAnimated(); session.requestShutdown(); }
                }
                MenuRow {
                    width: parent.width
                    text: i18n("Restart")
                    visible: session.canReboot
                    onClicked: { menu.closeAnimated(); session.requestReboot(); }
                }
                // T23: the two items that install the updates waiting for the
                // next boot, then shut down or restart (UPD-002). Windows 11
                // lists them at the foot of the power flyout; they are there
                // only while there are such updates.
                MenuRow {
                    width: parent.width
                    text: i18n("Update and shut down")
                    visible: menu.plasmoidItem.updatesReady && session.canShutdown
                    onClicked: { menu.closeAnimated(); menu.plasmoidItem.updateThenPower(false); }
                }
                MenuRow {
                    width: parent.width
                    text: i18n("Update and restart")
                    visible: menu.plasmoidItem.updatesReady && session.canReboot
                    onClicked: { menu.closeAnimated(); menu.plasmoidItem.updateThenPower(true); }
                }
            }
        }

        Rectangle {
            id: userMenu
            visible: menu.flyout === "user"
            z: 3
            width: 220
            height: userColumn.implicitHeight + 8
            x: menu.sideMargin - 8
            y: body.height - menu.stripHeight - height - 4
            radius: 8
            color: menu.flyoutColor
            border { color: menu.borderColor; width: 1 }

            Column {
                id: userColumn
                x: 4
                y: 4
                width: parent.width - 8

                MenuRow {
                    width: parent.width
                    text: i18n("Lock")
                    onClicked: { menu.closeAnimated(); session.requestLock(); }
                }
                MenuRow {
                    width: parent.width
                    text: i18n("Sign out")
                    visible: session.canLogout
                    onClicked: { menu.closeAnimated(); session.requestLogout(); }
                }
            }
        }

        // A click anywhere else closes an open flyout, as in Windows.
        MouseArea {
            anchors.fill: parent
            z: 1
            visible: menu.flyout !== ""
            onClicked: menu.flyout = ""
        }

        // ---- the rows and buttons ----

        // Windows' light flat button: 4 px corners, grey under the pointer,
        // 9 pt. Used for "All apps", "More" and "Back".
        component HeaderButton: Item {
            id: headerButton

            property string text: ""
            signal clicked

            width: headerLabel.implicitWidth + 20

            Rectangle {
                anchors.fill: parent
                radius: 4
                color: headerMouse.containsMouse ? menu.hoverColor : "transparent"
            }
            Text {
                id: headerLabel
                anchors.centerIn: parent
                text: headerButton.text
                color: menu.textColor
                font.pixelSize: menu.smallFontSize
            }
            MouseArea {
                id: headerMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: headerButton.clicked()
            }
        }

        // One line of a flyout: grey under the pointer.
        component MenuRow: Item {
            id: menuRow

            property string text: ""
            signal clicked

            height: 32

            Rectangle {
                anchors.fill: parent
                radius: 4
                color: menuMouse.containsMouse ? menu.hoverColor : "transparent"
            }
            Text {
                anchors { left: parent.left; leftMargin: 12; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                text: menuRow.text
                color: menu.textColor
                font.pixelSize: menu.labelFontSize
                elide: Text.ElideRight
            }
            MouseArea {
                id: menuMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: menuRow.clicked()
            }
        }
    }
}
