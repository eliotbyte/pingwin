// SPDX-License-Identifier: GPL-2.0-or-later

// The Windows XP Start menu (Luna Blue): user header, programs on white,
// places on light blue, Log Off / Turn Off at the bottom. Sizes and colours
// from docs/research/xp-luna.md; everything is drawn here.
pragma ComponentBehavior: Bound

import QtQuick
import QtCore
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.private.kicker as Kicker
import org.kde.plasma.private.sessions as Sessions
import org.kde.coreaddons as KCoreAddons
import org.kde.kirigami as Kirigami
import org.aeroshell.style

PlasmaCore.Dialog {
    id: menu

    required property var plasmoidItem
    required property var favorites
    required property Item button

    property bool allPrograms: false
    property bool searching: searchField.text.length > 0

    readonly property string uiFont: "Tahoma"

    // The colours of this layout, from the style (ST-017, COL-003): every
    // styles/*.json describes the two-column menu's own colours as
    // "start.xp.*", so XP's menu in another style is drawn in that style's
    // colours and no colour of a style lives in this file. In the XP style
    // they are the measured Luna ones (light and dark).
    readonly property var theme: ({
        body: Style.colours["start.xp.body"],
        header: [Style.colours["start.xp.header0"], Style.colours["start.xp.header1"],
                 Style.colours["start.xp.header2"], Style.colours["start.xp.header3"],
                 Style.colours["start.xp.header4"], Style.colours["start.xp.header5"]],
        headerText: Style.colours["start.xp.headerText"],
        avatarFrame: Style.colours["start.xp.avatarFrame"],
        separator: Style.colours["start.xp.separator"],
        shadow: Style.colours["start.xp.shadow"],
        panelBg: Style.colours["start.xp.panel"],
        fieldBg: Style.colours["start.xp.field"],
        fieldBorder: Style.colours["start.xp.fieldBorder"],
        itemText: Style.colours["start.xp.text"],
        hover: Style.colours["start.xp.hover"],
        hoverText: Style.colours["start.xp.hoverText"],
        arrow: Style.colours["start.xp.arrow"],
        placesBg: Style.colours["start.xp.places"],
        placesDivider: Style.colours["start.xp.placesDivider"],
        placesLine: Style.colours["start.xp.placesLine"],
        placesText: Style.colours["start.xp.placesText"],
        footer: [Style.colours["start.xp.footer0"], Style.colours["start.xp.footer1"],
                 Style.colours["start.xp.footer2"]],
        footerText: Style.colours["start.xp.footerText"],
        accentLine: Style.colours["start.xp.accentLine"]
    })

    location: PlasmaCore.Types.Floating
    flags: Qt.WindowStaysOnTopHint
    hideOnWindowDeactivate: true
    appletInterface: plasmoidItem
    backgroundHints: PlasmaCore.Types.NoBackground
    title: "aeroshell-menurepresentation"

    function place() {
        const pos = button.mapToGlobal(0, 0);
        x = pos.x;
        y = pos.y - height;
    }

    onVisibleChanged: {
        if (visible) {
            // The program menu of a right click (T54) is drawn in this menu's
            // colours and closes with it.
            plasmoidItem.startMenuWindow = menu;
            plasmoidItem.startMenuColors = ({
                background: menu.theme.panelBg,
                text: menu.theme.itemText,
                separator: menu.theme.placesDivider,
                highlight: menu.theme.hover,
                highlightText: menu.theme.hoverText,
                border: menu.theme.placesLine
            });
            // A cascade of a place keeps this menu up while it is open
            // (PlacesMenu.qml sets this to false and puts it back when the
            // cascade goes).
            hideOnWindowDeactivate = true;
            allPrograms = false;
            searchField.text = "";
            if (plasmoidItem) {
                plasmoidItem.refreshUpdates();
            }
            place();
            requestActivate();
            searchField.forceActiveFocus();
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

    // ---- the places of this column (ST-018, T30) ----
    // Which of them the column draws and how, from the applet
    // (main.qml's startPlaceMode): as a link, as a menu of the folder's own
    // contents (PlacesMenu.qml) or not at all. A place the settings never
    // touched keeps this layout's own set, so the column looks as before.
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
    // The folders first (XP's bold rows), then the commands of the second
    // group; a separator between them only when both have rows.
    readonly property var folderPlaces: {
        const out = [];
        for (const place of places) {
            if (place.kind === "folder") {
                out.push(place);
            }
        }
        return out;
    }
    readonly property var commandPlaces: {
        const out = [];
        for (const place of places) {
            // "Run..." keeps Windows XP's own place at the foot of the column.
            if (place.kind !== "folder" && place.id !== "run") {
                out.push(place);
            }
        }
        return out;
    }
    // "Выполнить...", the column's last row, and whether the places' setting
    // still lets it be there.
    readonly property var runPlace: {
        for (const place of places) {
            if (place.id === "run") {
                return place;
            }
        }
        return null;
    }

    // The open menu of a place, if any: the column's own, one at a time.
    property var placeMenu: null

    function openPlaceMenu(place, rowItem) {
        if (placeMenu) {
            placeMenu.closeAll();
            placeMenu = null;
        }
        const level = placeMenuComponent.createObject(menu);
        level.folderUrl = place.target;
        level.theme = ({
            background: menu.theme.panelBg,
            text: menu.theme.itemText,
            separator: menu.theme.placesLine,
            highlight: menu.theme.hover,
            highlightText: menu.theme.hoverText
        });
        level.owner = menu;
        level.rowHeight = 26;
        level.iconSize = 16;
        level.anchorItem = rowItem;
        // The level shows itself when its folder is listed (PlacesMenu.qml).
        level.revealIfListed();
        placeMenu = level;
    }

    // Windows XP names the user's own folders its own way ("Мои документы").
    function placeLabel(place) {
        switch (place.id) {
        case "documents":
            return i18n("My Documents");
        case "pictures":
            return i18n("My Pictures");
        case "music":
            return i18n("My Music");
        case "computer":
            return i18n("My Computer");
        default:
            return place.label;
        }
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

    // T23: with updates prepared for the next boot, "Выключение" opens Windows
    // XP's own "Выключить компьютер" window, where the update is installed and
    // the computer turned off (XpTurnOff.qml); without them the button does
    // what it always did. XP's footer keeps its two buttons either way.
    function openTurnOff() {
        if (plasmoidItem.updatesReady) {
            turnOff.open();
        } else {
            plasmoidItem.runPowerAction();
        }
    }

    mainItem: Rectangle {
        id: body
        width: 380
        height: 478
        color: menu.theme.body
        topLeftRadius: 8
        topRightRadius: 8

        focus: true
        Keys.onEscapePressed: menu.visible = false

        KCoreAddons.KUser { id: kuser }

        // The window of a place shown as a menu (T30); its rows come from
        // PlacesMenu.qml, one level at a time.
        Component {
            id: placeMenuComponent
            PlacesMenu {}
        }
        Sessions.SessionManagement { id: session }
        // T23: XP's "Выключить компьютер" window, shown by the footer's Turn
        // Off button while updates are ready for the next boot.
        XpTurnOff {
            id: turnOff
            plasmoidItem: menu.plasmoidItem
        }
        Plasma5Support.DataSource {
            id: executable
            engine: "executable"
            connectedSources: []
            onNewData: sourceName => disconnectSource(sourceName)
        }
        Kicker.RootModel {
            id: programs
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
        Kicker.RunnerModel {
            id: runnerModel
            appletInterface: menu.plasmoidItem
            favoritesModel: menu.favorites
            mergeResults: true
        }

        // ---- user header ----
        Rectangle {
            id: header
            x: 0
            width: parent.width
            height: 64
            topLeftRadius: 8
            topRightRadius: 8
            gradient: Gradient {
                GradientStop { position: 0.0; color: menu.theme.header[0] }
                GradientStop { position: 0.03; color: menu.theme.header[1] }
                GradientStop { position: 0.07; color: menu.theme.header[2] }
                GradientStop { position: 0.2; color: menu.theme.header[3] }
                GradientStop { position: 0.55; color: menu.theme.header[4] }
                GradientStop { position: 1.0; color: menu.theme.header[5] }
            }

            Rectangle {
                x: 7; y: 7
                width: 52; height: 52
                radius: 3
                color: menu.theme.avatarFrame
                border { color: menu.theme.headerText; width: 2 }
                Image {
                    id: face
                    anchors { fill: parent; margins: 2 }
                    source: kuser.faceIconUrl
                    sourceSize: Qt.size(48, 48)
                    visible: status === Image.Ready
                }
                Kirigami.Icon {
                    anchors { fill: parent; margins: 2 }
                    source: "user-identity"
                    visible: !face.visible
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                x: 68
                width: parent.width - x - 8
                elide: Text.ElideRight
                text: kuser.fullName || kuser.loginName
                color: menu.theme.headerText
                style: Text.Raised
                styleColor: menu.theme.shadow
                font { family: "Franklin Gothic Medium"; pixelSize: 19; bold: true }
            }
        }

        // The orange line under the header.
        Rectangle {
            id: accent
            anchors.top: header.bottom
            x: 2
            width: parent.width - 4
            height: 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: menu.theme.separator }
                GradientStop { position: 0.5; color: menu.theme.accentLine }
                GradientStop { position: 1.0; color: menu.theme.separator }
            }
        }

        // ---- programs ----
        Rectangle {
            id: left
            anchors { top: accent.bottom; bottom: footer.top }
            x: 2
            width: 188
            color: menu.theme.panelBg

            PlasmaComponents.TextField {
                id: searchField
                visible: Plasmoid.configuration.showSearch
                anchors { top: parent.top; left: parent.left; right: parent.right; margins: 4 }
                height: visible ? 24 : 0
                placeholderText: i18n("Search programs and files")
                font { family: menu.uiFont; pixelSize: 12 }
                background: Rectangle {
                    color: menu.theme.fieldBg
                    border { color: menu.theme.fieldBorder; width: 1 }
                }
                onTextChanged: {
                    runnerModel.query = text;
                }
            }
            ListView {
                anchors { top: searchField.visible ? searchField.bottom : parent.top; left: parent.left; right: parent.right; bottom: menu.searching ? parent.bottom : allRow.top; margins: 4 }
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: menu.searching ? (runnerModel.count > 0 ? runnerModel.modelForRow(0) : null)
                                      : (menu.allPrograms ? (programs.count > 0 ? programs.modelForRow(0) : null) : menu.favorites)
                PlasmaComponents.ScrollBar.vertical: PlasmaComponents.ScrollBar {}

                delegate: XpStartItem {
                    id: programRow
                    required property int index
                    required property var model
                    width: ListView.view.width
                    height: menu.searching ? 32 : (menu.allPrograms ? 24 : (menu.plasmoidItem.startLargeIcons ? 40 : 24))
                    iconSize: menu.searching ? 24 : (menu.allPrograms ? 16 : (menu.plasmoidItem.startLargeIcons ? 32 : 16))
                    icon: model.decoration
                    text: model.display
                    textColor: menu.theme.itemText
                    // The list the row launches from: a search result comes out
                    // of the runner, a program out of the list's own model.
                    readonly property var launchModel: menu.searching
                        ? (runnerModel.count > 0 ? runnerModel.modelForRow(0) : null)
                        : ListView.view.model
                    function launch() {
                        if (launchModel && launchModel.trigger) {
                            launchModel.trigger(index, "", null);
                        }
                        menu.visible = false;
                    }
                    onClicked: launch()
                    // T54: Windows' right click on a program of this menu.
                    onRightClicked: mouse => {
                        const pos = programRow.mapToGlobal(mouse.x, mouse.y);
                        kicker.openProgramMenu(programRow, pos.x, pos.y, {
                            favoriteId: model.favoriteId,
                            url: model.url,
                            name: model.display,
                            icon: model.decoration,
                            launch: launch,
                            frequent: false
                        });
                    }
                }
            }

            Rectangle {
                anchors { bottom: allRow.top; horizontalCenter: parent.horizontalCenter }
                width: parent.width - 16
                height: 1
                color: menu.theme.placesDivider
            }
            XpStartItem {
                id: allRow
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 4 }
                visible: !menu.searching
                height: 30
                centered: true
                bold: true
                textColor: menu.theme.itemText
                text: menu.allPrograms ? i18n("Back") : i18n("All Programs")
                arrow: menu.allPrograms ? "◀" : "▶"
                onClicked: menu.allPrograms = !menu.allPrograms
            }
        }

        // ---- places ----
        Rectangle {
            anchors { top: accent.bottom; bottom: footer.top; left: left.right; right: parent.right; rightMargin: 2 }
            color: menu.theme.placesBg
            Rectangle { width: 1; height: parent.height; color: menu.theme.placesLine }

            Column {
                anchors { fill: parent; margins: 4 }

                component Place: XpStartItem {
                    width: parent.width
                    height: 30
                    iconSize: 24
                    textColor: menu.theme.placesText
                }
                component Separator: Item {
                    width: parent.width
                    height: 8
                    Rectangle { anchors.centerIn: parent; width: parent.width - 20; height: 1; color: menu.theme.placesLine }
                }

                // The folders, then the commands (T30): the rows are the places
                // the settings let this column show, and a place set to open as
                // a menu carries Windows' arrow.
                Repeater {
                    model: menu.folderPlaces
                    delegate: Place {
                        required property var modelData
                        bold: true
                        icon: modelData.icon
                        text: menu.placeLabel(modelData)
                        arrow: modelData.mode === "menu" ? "▶" : ""
                        onClicked: menu.openPlace(modelData, this)
                    }
                }
                Separator { visible: menu.folderPlaces.length > 0 && menu.commandPlaces.length > 0 }
                Repeater {
                    model: menu.commandPlaces
                    delegate: Place {
                        required property var modelData
                        icon: modelData.icon
                        text: modelData.label
                        onClicked: menu.openPlace(modelData, this)
                    }
                }
                Place { icon: "printer"; text: i18n("Printers and Faxes"); onClicked: menu.run("systemsettings kcm_printer_manager") }
                Separator {}
                Place { icon: "help-browser"; text: i18n("Help and Support"); onClicked: menu.openFolder("https://docs.kde.org/") }
                Place {
                    visible: menu.runPlace !== null
                    icon: "system-run"
                    text: i18n("Run...")
                    onClicked: menu.openPlace(menu.runPlace, this)
                }
            }
        }

        // ---- log off / turn off ----
        Rectangle {
            id: footer
            anchors.bottom: parent.bottom
            width: parent.width
            height: 41
            gradient: Gradient {
                GradientStop { position: 0.0; color: menu.theme.footer[0] }
                GradientStop { position: 0.45; color: menu.theme.footer[1] }
                GradientStop { position: 1.0; color: menu.theme.footer[2] }
            }

            component PowerButton: XpStartItem {
                // T23: Windows XP marks the Turn Off button with the update's
                // shield while updates wait for the next boot.
                property bool badge: false

                height: 30
                width: implicitWidth
                iconSize: 24
                textColor: menu.theme.footerText

                Kirigami.Icon {
                    anchors { right: parent.right; top: parent.top }
                    visible: parent.badge
                    width: 12
                    height: 12
                    source: "security-high"
                }
            }

            Row {
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                spacing: 10
                PowerButton { icon: "system-log-out"; text: i18n("Log Off"); onClicked: { menu.visible = false; session.requestLogout(); } }
                PowerButton {
                    icon: "system-shutdown"
                    text: i18n("Turn Off Computer")
                    badge: plasmoidItem.updatesReady
                    // The window shows before the menu goes: a window of the
                    // menu's own (XpTurnOff.qml) has the menu as its parent on
                    // Wayland, and one whose parent is already hidden never maps.
                    onClicked: { menu.openTurnOff(); menu.visible = false; }
                }
            }
        }
    }
}
