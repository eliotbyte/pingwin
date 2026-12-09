/***************************************************************************
 *   Copyright (C) 2014-2015 by Eike Hein <hein@kde.org>                   *
 *                                                                         *
 *   This program is free software; you can redistribute it and/or modify  *
 *   it under the terms of the GNU General Public License as published by  *
 *   the Free Software Foundation; either version 2 of the License, or     *
 *   (at your option) any later version.                                   *
 *                                                                         *
 *   This program is distributed in the hope that it will be useful,       *
 *   but WITHOUT ANY WARRANTY; without even the implied warranty of        *
 *   MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the         *
 *   GNU General Public License for more details.                          *
 *                                                                         *
 *   You should have received a copy of the GNU General Public License     *
 *   along with this program; if not, write to the                         *
 *   Free Software Foundation, Inc.,                                       *
 *   51 Franklin Street, Fifth Floor, Boston, MA  02110-1301  USA .        *
 ***************************************************************************/
pragma ComponentBehavior: Bound
import QtQuick 2.0
import QtCore
import QtQuick.Layouts 1.1
import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.private.kicker 0.1 as Kicker
import org.kde.kquickcontrolsaddons as KQuickControlsAddons
import org.kde.ksvg as KSvg
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.private.sessions as Sessions
import org.aeroshell.style

PlasmoidItem {
    id: kicker

    signal reset

    property Item dragSource: null

    property alias rootModel: rootModel
    property QtObject globalFavorites: rootModel.favoritesModel
    property QtObject systemFavorites: rootModel.systemFavoritesModel
    property bool compositingEnabled: true

    Plasmoid.constraintHints: Plasmoid.CanFillArea
    activationTogglesExpanded: false

    // The Start button's right click menu opens the taskbar properties window on
    // its "Start Menu" tab (T27). The window belongs to the panel containment,
    // not to this applet; the containment hands this applet its own item when it
    // builds the applet's container (see main.qml of the panel, "---- taskbar
    // settings in the panel's own menu ----"), and the menu asks it to open it.
    property var panelSettingsHost: null
    function setPanelSettingsHost(item) {
        panelSettingsHost = item;
    }
    function openStartProperties() {
        if (panelSettingsHost && panelSettingsHost.openStartProperties) {
            panelSettingsHost.openStartProperties();
        }
    }

    // ST-018's settings, with their defaults spelled out: a key that the
    // applet's configuration group has never been written to comes back
    // undefined (not as main.xml's default), and an undefined `startLargeIcons`
    // would be false - small icons for everybody after the update.
    readonly property bool startShowFavorites: Plasmoid.configuration.startShowFavorites !== false
    readonly property bool startShowRecent: Plasmoid.configuration.startShowRecent !== false
    readonly property bool startShowAllApps: Plasmoid.configuration.startShowAllApps !== false
    readonly property bool startLargeIcons: Plasmoid.configuration.startLargeIcons !== false
    readonly property int startRecentCount: {
        const count = Plasmoid.configuration.startRecentCount;
        return (typeof count === "number" && count >= 0) ? Math.min(30, count) : 10;
    }

    // ST-018's "power button action": what every Start menu's main power button
    // does (XP's "Turn Off Computer", 7's button, 10's and 11's icon). The menu
    // of the other actions stays beside it.
    readonly property string startPowerAction: {
        const action = Plasmoid.configuration.startPowerAction;
        return ["shutdown", "reboot", "suspend", "logout", "lock"].indexOf(action) >= 0
            ? action : "shutdown";
    }
    // The action's own name, as the Start menu's power button shows it.
    readonly property string startPowerActionLabel: {
        switch (startPowerAction) {
        case "reboot":
            return i18n("Restart");
        case "suspend":
            return i18n("Sleep");
        case "logout":
            return i18n("Sign out");
        case "lock":
            return i18n("Lock");
        default:
            return i18n("Shut down");
        }
    }

    // ---- The places of the Start menu (ST-018, T30) ----
    // "Документы", "Изображения" and their like are drawn by every layout that
    // has room for them: shown as a link, opened as a menu (a cascade of the
    // folder's own contents, folders opening further menus) or not shown at
    // all. The choice lives in one key, "id=mode" entries (main.xml's
    // startPlaces); a place the key says nothing about keeps the default of the
    // style, so a profile that never touched the setting looks as before
    // (STY-022).
    readonly property var startPlaceModes: {
        const modes = ({});
        const entries = Plasmoid.configuration.startPlaces;
        if (entries) {
            for (let i = 0; i < entries.length; ++i) {
                const entry = String(entries[i]);
                const at = entry.indexOf("=");
                if (at > 0) {
                    modes[entry.slice(0, at)] = entry.slice(at + 1);
                }
            }
        }
        return modes;
    }

    // The places, in the order of ST-018. `kind` says what the mode "menu" can
    // open: only a folder has contents of its own; a command is a link or it is
    // not shown.
    readonly property var startPlaceList: [
        { id: "documents", label: i18n("Documents"), icon: "folder-documents", kind: "folder",
          target: StandardPaths.writableLocation(StandardPaths.DocumentsLocation) },
        { id: "pictures", label: i18n("Pictures"), icon: "folder-pictures", kind: "folder",
          target: StandardPaths.writableLocation(StandardPaths.PicturesLocation) },
        { id: "music", label: i18n("Music"), icon: "folder-music", kind: "folder",
          target: StandardPaths.writableLocation(StandardPaths.MusicLocation) },
        { id: "downloads", label: i18n("Downloads"), icon: "folder-download", kind: "folder",
          target: StandardPaths.writableLocation(StandardPaths.DownloadLocation) },
        { id: "computer", label: i18n("Computer"), icon: "computer", kind: "folder",
          target: "file:///" },
        { id: "controlpanel",
          label: (Style.family === "10" || Style.family === "11") ? i18n("Settings") : i18n("Control Panel"),
          icon: "preferences-system", kind: "run", target: "systemsettings" },
        { id: "network", label: i18n("Network"), icon: "folder-network", kind: "folder",
          target: "remote:/" },
        { id: "run", label: i18n("Run..."), icon: "system-run", kind: "run",
          target: Plasmoid.configuration.defaultRunnerApp }
    ];

    function startPlace(id) {
        const places = startPlaceList;
        for (let i = 0; i < places.length; ++i) {
            if (places[i].id === id) {
                return places[i];
            }
        }
        return null;
    }

    // "link", "menu" or "hidden": the key first, the style's default after it.
    function startPlaceMode(id) {
        const mode = startPlaceModes[id];
        if (mode === "link" || mode === "menu" || mode === "hidden") {
            return mode;
        }
        return startPlaceDefaultMode(id);
    }

    // What a place the key does not name shows as: the layout the style has now,
    // so nothing appears by itself that was not there before (QUIET). XP's and
    // 7's menus have always listed these few; 10's strip has its two folders and
    // its settings; 11's row of folders is off until it is asked for.
    function startPlaceDefaultMode(id) {
        switch (Style.family) {
        case "11":
            return "hidden";
        case "10":
            return ["documents", "pictures", "controlpanel"].indexOf(id) >= 0 ? "link" : "hidden";
        case "7":
            // 7's menu has no "Run..." of its own (it lives in its search box),
            // and its column never listed Downloads or Network.
            return ["documents", "pictures", "music", "computer", "controlpanel"].indexOf(id) >= 0
                ? "link" : "hidden";
        default:
            return ["documents", "pictures", "music", "computer", "controlpanel", "run"].indexOf(id) >= 0
                ? "link" : "hidden";
        }
    }

    // ST-019: the Start button's picture - the style's own, or the user's (a PNG
    // or an SVG). The key is only ever written by the settings window: the
    // applyer leaves it alone, so a style change keeps the user's picture
    // (STY-022).
    readonly property string startButtonImage: {
        const image = Plasmoid.configuration.customButtonImage;
        return (Plasmoid.configuration.useCustomButtonImage !== false && image !== undefined
                && image !== null && image.toString().length > 0) ? image.toString() : "";
    }

    // T45: the XP Start button's face. Windows' own is the green button with
    // the word on it; the narrow flag-only one is the same button for those
    // who want it (the settings window's "Start button" group writes the key).
    readonly property bool startButtonFlagOnly: Plasmoid.configuration.startButtonFace === "flag"

    Sessions.SessionManagement { id: appletSession }

    // T23: updates PackageKit has ready for the next boot. Every power menu
    // shows its two extra items while this is true and asks for a fresh
    // answer when it opens; nothing is installed or restarted without the
    // person's click (UPD-001, UPD-002).
    UpdateStatus { id: updateStatus }
    readonly property bool updatesReady: updateStatus.ready

    function refreshUpdates() {
        updateStatus.refresh();
    }

    // "Update and shut down" / "Update and restart": PackageKit's offline
    // update trigger first, then the same SessionManagement call the plain
    // items use. A refused trigger leaves the session as it is.
    function updateThenPower(reboot) {
        updateStatus.trigger(reboot ? "reboot" : "power-off", function () {
            if (reboot) {
                appletSession.requestReboot();
            } else {
                appletSession.requestShutdown();
            }
        });
    }

    function runPowerAction() {
        switch (startPowerAction) {
        case "reboot":
            appletSession.requestReboot();
            break;
        case "suspend":
            appletSession.requestSuspend();
            break;
        case "logout":
            appletSession.requestLogout();
            break;
        case "lock":
            appletSession.requestLock();
            break;
        default:
            appletSession.requestShutdown();
        }
    }

    // ---- The menu of a right click on a program (ST-008, T54) ----
    //
    // StartProgramMenu.qml draws the menu and code/programmenu.js says which
    // items each style has; what they do is here, because it belongs to the
    // applet: the taskbar's own pins, the frequent list's "Удалить из этого
    // списка", "Удалить" through Discover and "Свойства".

    // The task manager of the panel this applet sits in (seventasks), found the
    // way the menus of the 7 dash find it: the panel hands it out as
    // `sevenTasksReference` (the panel's own main.qml).
    function taskbarApplet() {
        let panel = kicker.parent;
        while (panel !== null && typeof panel.sevenTasksReference === "undefined") {
            panel = panel.parent;
        }
        return (panel && panel.sevenTasksReference) ? panel.sevenTasksReference.applet : null;
    }

    // `entry` is the launcher's id as the task manager knows it,
    // "applications:org.kde.dolphin.desktop".
    function isPinnedToTaskbar(entry) {
        const applet = taskbarApplet();
        return applet ? applet.findTask(entry) !== -1 : false;
    }

    function setPinnedToTaskbar(entry, pinned) {
        const applet = taskbarApplet();
        if (!applet) {
            return false;
        }
        if (pinned) {
            applet.pinTask(entry);
        } else {
            applet.unpinTask(entry);
        }
        return true;
    }

    // "Удалить из этого списка" of XP and 7: the program is not shown in the
    // frequently used list any more. A list the shell builds from the usage
    // statistics cannot forget a program, so the shell remembers the choice
    // (`hiddenApplications`, the key Kicker means for exactly this) and the
    // list leaves the entry out.
    readonly property var hiddenApplicationsList: {
        const entries = Plasmoid.configuration.hiddenApplications;
        return entries ? Array.from(entries) : [];
    }

    function hideFromFrequentList(entry) {
        const id = String(entry).replace(/^applications:/, "");
        const list = Array.from(hiddenApplicationsList);
        if (list.indexOf(id) === -1) {
            list.push(id);
            Plasmoid.configuration.hiddenApplications = list;
        }
    }

    function isProgramHidden(id) {
        return hiddenApplicationsList.indexOf(String(id)) !== -1;
    }

    // "Открыть расположение файла" of 10 and 11: the folder of the program's
    // launcher, in the explorer, the file selected - as Windows shows it.
    function showFileLocation(url) {
        const location = String(url);
        if (location.length === 0) {
            return;
        }
        // Dolphin takes the URL as it stands (its spaces are %20 already), so no
        // quoting is needed and none can break.
        menu_executable.exec("dolphin --select " + location);
    }

    // "Удалить" of 10 and 11: Discover's page of the program, as Windows'
    // "Uninstall" opens the installed program's page in Settings. The page's id
    // is the launcher's own name without ".desktop", which is what AppStream
    // uses for a program's package. A system without Discover has no page to
    // open, and the program is then only taken out of the Start menu's lists
    // (recorded, so it stays out).
    function uninstallProgram(favoriteId, name, url) {
        const id = String(favoriteId).replace(/\.desktop$/, "");
        if (availablePrograms["plasma-discover"] && id.length > 0) {
            menu_executable.exec("plasma-discover --application appstream://" + id);
            return;
        }
        hideFromFrequentList(favoriteId);
        Plasmoid.configuration.hiddenApplications = Array.from(hiddenApplicationsList);
    }

    // "Свойства" of XP and 7: the program's own properties window.
    property var propertiesWindow: null
    Component {
        id: programPropertiesComponent
        ProgramProperties {}
    }

    function showProgramProperties(favoriteId, name, url, icon, startMenu) {
        if (!propertiesWindow) {
            propertiesWindow = programPropertiesComponent.createObject(kicker);
        }
        propertiesWindow.programName = name;
        propertiesWindow.launcherUrl = url;
        propertiesWindow.programIcon = icon;
        propertiesWindow.visible = true;
    }

    // The menu of a right click on a program: one window for the whole applet
    // (only one menu can be open at a time), made by main.qml and told which
    // row was clicked and in which menu.
    StartProgramMenu {
        id: programMenuWindow
        host: kicker
        favoritesModel: rootModel.favoritesModel
    }

    // The Start menu window that is up, and the colours of its menu: every
    // layout sets both when it shows (or before it opens the program menu), so
    // the program menu is drawn in the colours of the menu it came out of and
    // closes with it.
    property var startMenuWindow: null
    property var startMenuColors: null
    // Which search the panel's own box is: "box", "icon" or "label", told by
    // the panel when it starts (T64). In 10 the text of a search is typed in
    // the panel's box, not in a field of the Start menu, and the menu asks
    // this before drawing a field of its own.
    property string searchHost: ""

    // `info` is what the row itself knows: {favoriteId, url, name, icon,
    // launch, frequent}. What else the menu may offer is read here, from the
    // applet and the panel: whether the program is in the Start menu's own
    // list, whether it sits on the taskbar, whether it can be pinned at all.
    function openProgramMenu(rowItem, gx, gy, info) {
        const app = info;
        app.favoriteId = app.favoriteId ? String(app.favoriteId) : "";
        app.url = app.url ? String(app.url) : "";
        app.name = app.name ? String(app.name) : "";
        app.icon = app.icon ? String(app.icon) : "";
        app.pinStart = app.favoriteId !== "";
        app.properties = app.favoriteId !== "";
        app.pinTask = taskbarApplet() !== null;
        app.location = app.url !== "";
        app.uninstall = app.favoriteId !== "";
        app.favorite = app.favoriteId !== "" && rootModel.favoritesModel.isFavorite(app.favoriteId);
        app.pinnedToTaskbar = app.favoriteId !== ""
                              && isPinnedToTaskbar("applications:" + app.favoriteId);

        programMenuWindow.owner = startMenuWindow;
        programMenuWindow.theme = startMenuColors;
        programMenuWindow.openFor(app, rowItem, gx, gy);
    }

    toolTipMainText: i18n("Start")
    toolTipSubText: ""

    // If the url is empty (default value), then use the fallback url. Otherwise, return the url path relative to
    // the location of the source code.
    function getResolvedUrl(url, fallback) {

        if (url.toString() === "" || !Plasmoid.fileExists(url)) {
            return Qt.resolvedUrl(fallback);
        }
        return url;
    }

    CompactRepresentation { id: compactRepresentation; anchors.fill: parent; appletRoot: kicker }

    // Used to run separate programs through this plasmoid.
    Plasma5Support.DataSource {
    	id: menu_executable
    	engine: "executable"
    	connectedSources: []
    	onNewData: (sourceName, data) => {
    	    var exitCode = data["exit code"]
    	    var exitStatus = data["exit status"]
    	    var stdout = data["stdout"]
    	    var stderr = data["stderr"]
    	    exited(sourceName, exitCode, exitStatus, stdout, stderr)
    	    disconnectSource(sourceName)
    	}
    	function exec(cmd) {
    	    if (cmd) {
    	        connectSource(cmd)
    	    }
    	}
    	signal exited(string cmd, int exitCode, int exitStatus, string stdout, string stderr)
    }

    Connections {
        target: menu_executable
        function onExited(cmd, exitCode, exitStatus, stdout, stderr) {
            if (cmd === kicker.programProbe) {
                kicker.readAvailable(stdout);
            }
        }
    }

    SidePanelModels {
        id: sidePanelModels
    }
    Kicker.WindowSystem {
        id: windowSystem
    }

    Item {
        id: favoritesIds

        property list<string> idList: {
            var l = [];
            for(var i = 0; i < favoritesIds.children.length; i++) {
                if(favoritesIds.children[i].text) {
                    l.push(favoritesIds.children[i].text);
                }
            }
            return l;
        }

        Repeater {
            model: globalFavorites
            delegate: Item {
                required property var model
                // With or without this prefix it is the same program.
                property string text: (model.favoriteId ?? "").replace(/^applications:/, "")
            }
        }

    }
    Kicker.RecentUsageModel {
        id: recentUsageModel
        favoritesModel: globalFavorites
        ordering: 0
        shownItems: Kicker.RecentUsageModel.OnlyApps
    }
    Kicker.RunnerModel {
        id: runnerModel

        appletInterface: kicker
        favoritesModel: globalFavorites
        mergeResults: true
    }
    Kicker.RootModel {
        id: rootModel

        autoPopulate: false

        appNameFormat: Plasmoid.configuration.appNameFormat
        flat: true
        sorted: false
        showSeparators: false
        appletInterface: kicker

        paginate: false
        pageSize: Plasmoid.configuration.numberColumns *  Plasmoid.configuration.numberRows

        showTopLevelItems: true
        showAllApps: false
        showAllAppsCategorized: false
        showRecentApps: false
        showRecentDocs: false
        highlightNewlyInstalledApps: true
        showPowerSession: false

        onFavoritesModelChanged: {
            if ("initForClient" in favoritesModel) {
                favoritesModel.initForClient("org.kde.plasma.kicker.favorites.instance-" + Plasmoid.id)

                if (!Plasmoid.configuration.favoritesPortedToKAstats) {
                    favoritesModel.portOldFavorites(Plasmoid.configuration.favoriteApps);
                    Plasmoid.configuration.favoritesPortedToKAstats = true;
                }
            } else {
                favoritesModel.favorites = Plasmoid.configuration.favoriteApps;
            }
        }

        onSystemFavoritesModelChanged: {
            systemFavoritesModel.enabled = false;
            systemFavoritesModel.favorites = Plasmoid.configuration.favoriteSystemActions;
            systemFavoritesModel.maxFavorites = 8;
        }

        Component.onCompleted: {
            if ("initForClient" in favoritesModel) {
                favoritesModel.initForClient("org.kde.plasma.kicker.favorites.instance-" + Plasmoid.id)

                if (!Plasmoid.configuration.favoritesPortedToKAstats) {
                    favoritesModel.portOldFavorites(Plasmoid.configuration.favoriteApps);
                    Plasmoid.configuration.favoritesPortedToKAstats = true;
                }
            } else {
                favoritesModel.favorites = Plasmoid.configuration.favoriteApps;
            }
        }
    }

    Connections {
        target: globalFavorites

        function onFavoritesChanged() {
            Plasmoid.configuration.favoriteApps = target.favorites;
        }
    }

    Connections {
        target: systemFavorites

        function onFavoritesChanged() {
            Plasmoid.configuration.favoriteSystemActions = target.favorites;
        }
    }

    Connections {
        target: Plasmoid.configuration

        function onFavoriteAppsChanged() {
            globalFavorites.favorites = Plasmoid.configuration.favoriteApps;
        }

        function onFavoriteSystemActionsChanged() {
            systemFavorites.favorites = Plasmoid.configuration.favoriteSystemActions;
        }
    }

    Kicker.DragHelper {
        id: dragHelper
    }

    Kicker.ProcessRunner {
        id: processRunner
    }

	// SVGs
    KSvg.FrameSvgItem {
        id : highlightItemSvg
        visible: false
        imagePath: Qt.resolvedUrl("svgs/menuitem.svg")
        prefix: "hover"
    }
    KSvg.FrameSvgItem {
        id : panelSvg
        visible: false
        imagePath: "widgets/panel-background"
    }
    KSvg.Svg {
        id: arrowsSvg
        imagePath: Qt.resolvedUrl("svgs/arrows.svgz")
        size: "16x16"
    }
    KSvg.Svg {
        id: separatorSvg
        imagePath: Qt.resolvedUrl("svgs/sidebarseparator.svg")
    }
    KSvg.Svg {
        id: lockScreenSvg
        imagePath: Qt.resolvedUrl("svgs/system-lock-screen.svg")
    }

    PlasmaComponents.Label {
        id: toolTipDelegate

        width: contentWidth
        height: contentHeight

        property Item toolTip

        text: (toolTip != null) ? toolTip.text : ""
    }

    function isValidUrl(url) {
        if(url) {
            if(url.toString().startsWith("file:///usr/share/applications") ||
               url.toString().startsWith("file:///usr/local/share/applications") ||
               url.toString().startsWith(StandardPaths.writableLocation(StandardPaths.ApplicationsLocation)))
                return true;
        }
        return false;
    }
    function convertUrl(url) {
        return "applications:" + url.toString().split("/").pop();
    }
    function resetDragSource() {
        dragSource = null;
    }
    function enableHideOnWindowDeactivate() {
        kicker.hideOnWindowDeactivate = true;
    }

    // ---- The menu of a right click on Start (T05, MENU-START) ----

    // Which of the programs behind that menu this system has. One shell run at
    // start rather than a `command -v` per item: the answer is printed as a
    // list of names, and an item whose name is not in it is not shown at all -
    // Windows' "no replacement, no item" rule. The two KCMs hang off kcmshell6
    // and a .so file, not of a program in $PATH.
    property var availablePrograms: ({})
    readonly property string programProbe: "sh -c 'for c in plasma-discover kinfocenter partitionmanager konsole plasma-systemmonitor systemsettings dolphin krunner kcmshell6; do command -v \"$c\" >/dev/null 2>&1 && printf \"%s \" \"$c\"; done; for k in kcm_powerdevilprofilesconfig kcm_networkmanagement; do ls /usr/lib/*/qt6/plugins/plasma/kcms/systemsettings/\"$k\".so >/dev/null 2>&1 && printf \"%s \" \"$k\"; done; printf \"\\n\"'"

    function runCommand(command) {
        menu_executable.exec(command);
    }

    function readAvailable(stdout) {
        const found = {};
        stdout.split(/\s+/).forEach(name => {
            if (name.length > 0) {
                found[name] = true;
            }
        });
        kicker.availablePrograms = found;
    }

    // "Search" opens Start with the cursor in its search box; the dash does that
    // by itself, the 10/11 and XP menus focus their search field when they open.
    function showMenu() {
        compactRepresentation.showMenu();
    }

    // Windows' search box on the taskbar (T42) opens the same menu at its
    // search; the panel containment calls this for its own box and icon.
    function showSearch(host) {
        searchHost = host || "";
        compactRepresentation.showSearch();
    }

    // Win+X (T53): the menu of system tools, the one a right click on Start
    // opens (T05); the panel calls this for the key.
    function showQuickLinks() {
        compactRepresentation.showQuickLinks();
    }

    // "Desktop": the same as a click on the Show Desktop button at the right end
    // of the panel, as in the panel's own menu (T03). The widgets are the
    // containment's - this applet has none of its own.
    function showDesktop() {
        const widgets = Plasmoid.containment ? Plasmoid.containment.applets : null;
        if (!widgets) {
            return;
        }
        for (let i = 0; i < widgets.length; ++i) {
            if (widgets[i].pluginName === "io.gitgud.wackyideas.win7showdesktop") {
                widgets[i].activated();
                return;
            }
        }
    }

    Component.onCompleted: {
        windowSystem.focusIn.connect(enableHideOnWindowDeactivate);
        kicker.hideOnWindowDeactivate = true;

        dragHelper.dropped.connect(resetDragSource);
        menu_executable.exec(kicker.programProbe);
    }

}
