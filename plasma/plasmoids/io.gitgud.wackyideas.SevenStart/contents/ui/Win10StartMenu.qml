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

    // ---- the numbers and colours of the Windows 10 the stand was measured
    // against; all of them live here, not in the places that draw with them ----
    readonly property int stripWidth: 48
    readonly property int stripExpandedWidth: 256
    readonly property int listWidth: 272
    readonly property int tileSize: 100
    readonly property int tileGap: 4
    readonly property int tileColumns: 3
    readonly property int rowHeight: 36
    readonly property int iconSize: 24
    readonly property int iconBox: 32
    readonly property real acrylic: 0.9

    readonly property color acrylicColor: Qt.rgba(0.12, 0.12, 0.12, acrylic)
    readonly property color stripColor: "#1a1a1a"
    readonly property color textColor: "#ffffff"
    readonly property color mutedColor: "#a0a0a0"
    readonly property color accentColor: "#0078d7"
    readonly property color hoverColor: "#2affffff"
    readonly property color tileHoverColor: "#ff1a8ad4"

    readonly property int listFontSize: 9
    readonly property int headerFontSize: 9

    readonly property bool searching: query.length > 0
    property string query: ""

    // The strip: only icons until it is opened by the "≡" button or a hover.
    property bool expanded: false

    // Which flyout of the strip is open: "", "power", "user".
    property string flyout: ""
    property int resultIndex: 0

    location: PlasmaCore.Types.Floating
    flags: Qt.WindowStaysOnTopHint
    hideOnWindowDeactivate: true
    appletInterface: plasmoidItem
    backgroundHints: PlasmaCore.Types.NoBackground
    title: "aeroshell-win10-start"

    width: 648
    height: 600

    Component.onCompleted: backgroundHints = 2

    // Windows 10 opens the menu at the screen's left edge, its bottom on the
    // taskbar: left of Start's own button, which is the panel's first item.
    function place() {
        const pos = button.mapToGlobal(0, 0);
        x = Math.max(0, pos.x);
        y = Math.max(0, pos.y - height);
    }
    function toggle() {
        visible = !visible;
    }

    onVisibleChanged: {
        if (visible) {
            query = "";
            flyout = "";
            expanded = false;
            runnerModel.query = "";
            resultIndex = 0;
            place();
            requestActivate();
            body.forceActiveFocus();
        } else {
            query = "";
            flyout = "";
            expanded = false;
            runnerModel.query = "";
        }
    }
    onHeightChanged: place()

    function run(command) {
        executable.connectSource(command);
        menu.visible = false;
    }
    function openFolder(location) {
        Qt.openUrlExternally(location);
        menu.visible = false;
    }

    // One keystroke at a time: printing starts the search (the menu has no field
    // of its own), Esc closes the search or the menu, Enter starts the first
    // result, the arrows walk the list (ST-002).
    function handleKey(event) {
        if (event.key === Qt.Key_Escape) {
            if (searching) {
                query = "";
                runnerModel.query = "";
            } else if (flyout !== "") {
                flyout = "";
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
                runnerModel.query = query;
            }
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
            if (searching && body.results && body.results.count > 0) {
                resultIndex = (resultIndex + (event.key === Qt.Key_Down ? 1 : body.results.count - 1)) % body.results.count;
            }
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (searching && body.results && resultIndex < body.results.count) {
                body.results.trigger(resultIndex, "", null);
                menu.visible = false;
            }
            event.accepted = true;
            return;
        }
        if (event.text.length === 1 && event.text.charCodeAt(0) >= 32) {
            query += event.text;
            runnerModel.query = query;
            event.accepted = true;
        }
    }

    mainItem: FocusScope {
        id: body

        width: 648
        height: 600
        focus: true

        Keys.onPressed: event => menu.handleKey(event)

        Rectangle {
            width: body.width
            height: body.height
            color: menu.acrylicColor
        }

        // The applications, the places and the tiles. They live inside the
        // mainItem: a PlasmaCore.Dialog's default property takes only items.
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
        }
        Kicker.RecentUsageModel {
            id: oftenUsed
            favoritesModel: menu.favorites
            shownItems: Kicker.RecentUsageModel.OnlyApps
            ordering: Kicker.RecentUsageModel.Popular
        }
        Kicker.RunnerModel {
            id: runnerModel
            appletInterface: menu.plasmoidItem
            favoritesModel: menu.favorites
            mergeResults: true
        }
        Sessions.SessionManagement { id: session }
        KCoreAddons.KUser { id: kuser }
        Plasma5Support.DataSource {
            id: executable
            engine: "executable"
            connectedSources: []
            onNewData: sourceName => disconnectSource(sourceName)
        }

        // What the search list shows: the merged results of KRunner, one group.
        property var results: runnerModel.count > 0 ? runnerModel.modelForRow(0) : null
        onResultsChanged: menu.resultIndex = 0
        Connections {
            target: runnerModel
            function onCountChanged() { menu.resultIndex = 0; }
        }

        // ---- the list of applications, 272 px ----
        Item {
            id: appList
            x: menu.stripWidth
            width: menu.listWidth
            height: body.height

            Column {
                anchors { fill: parent; topMargin: 8; bottomMargin: 8 }

                Text {
                    x: 12
                    width: parent.width - 24
                    visible: Plasmoid.configuration.startShowRecent && newApps.count > 0
                    text: i18n("Недавно добавленные")
                    color: menu.mutedColor
                    font.pixelSize: menu.headerFontSize
                    elide: Text.ElideRight
                }
                ListView {
                    width: parent.width
                    height: visible ? Math.min(3, newApps.count) * menu.rowHeight : 0
                    visible: Plasmoid.configuration.startShowRecent && newApps.count > 0
                    interactive: false
                    clip: true
                    model: newApps
                    delegate: AppRow { width: appList.width - 8; x: 4 }
                }

                Item { width: 1; height: Plasmoid.configuration.startShowRecent && newApps.count > 0 ? 10 : 0 }

                Text {
                    x: 12
                    width: parent.width - 24
                    visible: Plasmoid.configuration.startShowRecent && oftenUsed.count > 0
                    text: i18n("Часто используемые")
                    color: menu.mutedColor
                    font.pixelSize: menu.headerFontSize
                    elide: Text.ElideRight
                }
                ListView {
                    width: parent.width
                    height: visible ? Math.min(6, oftenUsed.count) * menu.rowHeight : 0
                    visible: Plasmoid.configuration.startShowRecent && oftenUsed.count > 0
                    interactive: false
                    clip: true
                    model: oftenUsed
                    delegate: AppRow { width: appList.width - 8; x: 4 }
                }

                Item { width: 1; height: Plasmoid.configuration.startShowRecent && oftenUsed.count > 0 ? 10 : 0 }

                // All programs, alphabetically, with a heading for each letter
                // (Windows 10 keeps them in one flat alphabetical list).
                ListView {
                    id: appsList
                    width: parent.width
                    height: parent.height - y
                    visible: Plasmoid.configuration.startShowAllApps
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: allApps.modelForRow(0)
                    section.property: "display"
                    section.criteria: ViewSection.FirstCharacter
                    section.delegate: Item {
                        required property string section
                        width: appsList.width
                        height: 24
                        Text {
                            x: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: section
                            color: menu.textColor
                            font.pixelSize: 11
                            font.bold: true
                        }
                    }
                    delegate: AppRow {
                        width: appsList.width - 8
                        x: 4
                    }
                    PlasmaComponents.ScrollBar.vertical: PlasmaComponents.ScrollBar {}
                }
            }
        }

        // ---- the Start screen's tiles, the rest of the window ----
        Item {
            id: tiles
            x: appList.x + appList.width
            width: body.width - x - Kirigami.Units.smallSpacing
            height: body.height
            visible: Plasmoid.configuration.startShowFavorites

            Text {
                id: tilesHeader
                x: 8
                y: 8
                width: parent.width - 16
                text: i18n("Начальный экран")
                color: menu.mutedColor
                font.pixelSize: menu.headerFontSize
                elide: Text.ElideRight
            }
            GridView {
                id: tilesGrid
                anchors { top: tilesHeader.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; topMargin: 8; leftMargin: 8; rightMargin: 8; bottomMargin: 8 }
                cellWidth: menu.tileSize + menu.tileGap
                cellHeight: menu.tileSize + menu.tileGap
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: menu.favorites

                delegate: Item {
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
                        font.pixelSize: menu.listFontSize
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
                                tileMenu.favoriteId = model.favoriteId;
                                tileMenu.favoriteName = model.display;
                                tileMenu.openAt(index);
                            } else {
                                if (model.trigger) model.trigger(index, "", null);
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
                border { color: Qt.rgba(1, 1, 1, 0.06); width: 1 }
            }

            // Hovering the strip opens it after half a second, as Windows does:
            // every row restarts the timer on the way in.
            Timer {
                id: expandTimer
                interval: 500
                onTriggered: if (!menu.searching) menu.expanded = true
            }

            StripRow {
                id: expandRow
                y: 0
                glyph: "≡"
                label: ""
                onClicked: menu.expanded = !menu.expanded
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
                StripRow {
                    icon: "folder-documents"
                    label: i18n("Документы")
                    onClicked: menu.openFolder(StandardPaths.writableLocation(StandardPaths.DocumentsLocation))
                }
                StripRow {
                    icon: "folder-pictures"
                    label: i18n("Изображения")
                    onClicked: menu.openFolder(StandardPaths.writableLocation(StandardPaths.PicturesLocation))
                }
                StripRow {
                    icon: "preferences-system"
                    label: i18n("Параметры")
                    onClicked: menu.run("systemsettings")
                }
                StripRow {
                    id: powerRow
                    icon: "system-shutdown"
                    label: i18n("Завершение работы")
                    onClicked: menu.flyout = menu.flyout === "power" ? "" : "power"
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
            width: 200
            height: powerColumn.implicitHeight + 8

            Rectangle {
                anchors.fill: parent
                color: "#f22b2b2b"
                border { color: Qt.rgba(1, 1, 1, 0.12); width: 1 }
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
                color: "#f22b2b2b"
                border { color: Qt.rgba(1, 1, 1, 0.12); width: 1 }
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
        Item {
            id: tileMenu
            visible: false
            z: 3
            width: 240
            height: tileColumn.implicitHeight + 8
            property string favoriteId: ""
            property string favoriteName: ""

            function openAt(index) {
                // Above the tile, inside the window, like Windows' own menu.
                visible = true;
                x = Math.min(body.width - width - 4, tilesGrid.x + (index % menu.tileColumns) * (menu.tileSize + menu.tileGap) + tiles.x);
                y = Math.max(4, tilesHeader.height + 8 + Math.floor(index / menu.tileColumns) * (menu.tileSize + menu.tileGap) - height);
            }

            Rectangle {
                anchors.fill: parent
                color: "#f22b2b2b"
                border { color: Qt.rgba(1, 1, 1, 0.12); width: 1 }
            }
            Column {
                id: tileColumn
                x: 4
                y: 4
                width: parent.width - 8

                StartMenuRow {
                    width: parent.width
                    text: i18n("Открепить от начального экрана")
                    onClicked: {
                        tileMenu.visible = false;
                        if (tileMenu.favoriteId) {
                            menu.favorites.removeFavorite(tileMenu.favoriteId);
                        }
                    }
                }
            }
        }

        // A click outside any flyout closes it, as in Windows.
        MouseArea {
            anchors.fill: parent
            z: 1
            visible: menu.flyout !== "" || tileMenu.visible
            onClicked: { menu.flyout = ""; tileMenu.visible = false; }
        }

        // ---- the search: results in place of the menu, first row selected ----
        Rectangle {
            id: searchOverlay
            visible: menu.searching
            z: 4
            width: body.width
            height: body.height
            color: "#1f1f1f"

            Rectangle {
                id: searchBox
                x: 12
                y: 12
                width: parent.width - 24
                height: 34
                color: "#14ffffff"
                border { color: Qt.rgba(1, 1, 1, 0.25); width: 1 }

                Text {
                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                    verticalAlignment: Text.AlignVCenter
                    text: menu.query
                    color: menu.textColor
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
            }
            Text {
                id: resultsHeader
                x: 12
                y: searchBox.y + searchBox.height + 10
                text: i18n("Лучшее соответствие")
                color: menu.mutedColor
                font.pixelSize: menu.headerFontSize
            }
            ListView {
                id: resultsList
                anchors { top: resultsHeader.bottom; topMargin: 4; left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 4; rightMargin: 4; bottomMargin: 4 }
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: menu.searching ? body.results : null
                currentIndex: menu.resultIndex
                delegate: Item {
                    required property int index
                    required property var model

                    width: resultsList.width
                    height: menu.rowHeight
                    Rectangle {
                        anchors.fill: parent
                        color: index === menu.resultIndex ? Qt.rgba(1, 1, 1, 0.14) : (resMouse.containsMouse ? menu.hoverColor : "transparent")
                    }
                    Kirigami.Icon {
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: menu.iconSize
                        height: menu.iconSize
                        source: model.decoration
                    }
                    Text {
                        anchors { left: parent.left; leftMargin: menu.iconBox + 8; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        text: model.display
                        color: menu.textColor
                        font.pixelSize: menu.listFontSize + 2
                        elide: Text.ElideRight
                    }
                    MouseArea {
                        id: resMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            menu.resultIndex = index;
                            if (model.trigger) model.trigger(index, "", null);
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

            height: menu.rowHeight

            Rectangle {
                anchors.fill: parent
                color: appMouse.containsMouse ? menu.hoverColor : "transparent"
            }
            Kirigami.Icon {
                x: 8
                anchors.verticalCenter: parent.verticalCenter
                width: menu.iconSize
                height: menu.iconSize
                source: appRow.model ? appRow.model.decoration : ""
            }
            Text {
                anchors { left: parent.left; leftMargin: menu.iconBox + 8; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                text: appRow.model ? appRow.model.display : ""
                color: menu.textColor
                font.pixelSize: menu.listFontSize
                elide: Text.ElideRight
            }
            MouseArea {
                id: appMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    if (appRow.model && appRow.model.trigger) appRow.model.trigger(appRow.index, "", null);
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
            signal clicked

            width: menu.expanded ? menu.stripExpandedWidth : menu.stripWidth
            height: menu.stripWidth

            Rectangle {
                anchors.fill: parent
                color: stripMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
            }
            Kirigami.Icon {
                visible: !stripRow.image && stripRow.glyph === ""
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
                onEntered: expandTimer.restart()
                onExited: expandTimer.stop()
                onClicked: {
                    stripRow.clicked();
                    // A click on a place closes the open strip, as in Windows.
                    if (stripRow.glyph === "") menu.expanded = false;
                }
            }
        }
    }
}
