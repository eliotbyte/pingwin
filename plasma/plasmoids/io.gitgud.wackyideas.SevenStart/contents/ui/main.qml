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

    Sessions.SessionManagement { id: appletSession }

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
                property string text: model.favoriteId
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
