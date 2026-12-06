// SPDX-License-Identifier: GPL-2.0-or-later

// "Taskbar settings" — the window behind the item of the same name in the
// panel's menu, the way Windows opens its own: right click the taskbar, choose
// Properties (XP, 7) or Taskbar settings (10, 11), get a window with the
// options.
//
// One set of settings, three presentations (T13): XP and 7 get Windows' own
// property sheet — two tabs, group boxes with their names, check boxes in a
// column, OK / Cancel / Apply — and 10 and 11 get the settings page: a big
// heading, a row per setting with a switch, drop-down lists, and every change
// applies at once. The reading and writing of the settings stays here; the two
// views only show them (TaskbarPropertiesClassic.qml, TaskbarSettingsPage.qml).
import QtQuick
import QtQuick.Window

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.shell as PlasmoidShell
import org.kde.kirigami as Kirigami
import org.aeroshell.style

Window {
    id: dialog

    // The panel's ContainmentItem.
    property var panelRoot

    // XP and 7 have Windows' property sheet, 10 and 11 the settings page.
    readonly property bool classic: Style.family === "xp" || Style.family === "7"

    flags: Qt.Dialog
    // A window title shows no mnemonics: the panel's menu item carries the "&"
    // (П&араметры), the title its own string without one.
    title: classic ? i18n("Taskbar and Start Menu Properties")
                   : i18nc("Window title of the taskbar settings window", "Taskbar settings")
    width: loader.item ? loader.item.implicitWidth : Kirigami.Units.gridUnit * 30
    height: loader.item ? loader.item.implicitHeight : Kirigami.Units.gridUnit * 26
    color: loader.item && loader.item.faceColour !== undefined ? loader.item.faceColour
                                                               : Kirigami.Theme.backgroundColor

    // Windows closes these windows with Esc; a plain Window does not.
    Shortcut {
        sequences: ["Escape"]
        onActivated: dialog.reject()
    }
    // Windows' property sheet changes tabs with Ctrl+Tab.
    Shortcut {
        sequences: ["Ctrl+Tab"]
        enabled: dialog.classic
        onActivated: {
            if (loader.item) {
                loader.item.nextTab();
            }
        }
    }

    // The settings the two views show, read from the panel and its applets.
    property bool locked: true
    property bool autohide: false
    property bool smallButtons: false
    property bool labels: false
    property bool grouping: true
    property bool search: true
    // The Start menu's own page (T27): ST-012's sections, the power button's
    // action, large or small icons and how many recent programs to list. They
    // are SevenStart's keys; the window shows and writes them, the Start menus
    // read them.
    property bool startFavorites: true
    property bool startRecent: true
    property bool startAllApps: true
    property bool startLargeIcons: true
    property int startRecentCount: 10
    // The layout of the Start menu, apart from the style (ST-016, T28): "auto"
    // is the style's own, the others name a layout.
    property string startLayout: "auto"
    property string startPowerAction: "shutdown"
    property bool startCentred: false
    property int panelHeight: 40
    property bool hideInactive: true
    property bool hiddenInline: false
    property bool showDesktopButton: true
    property int panelLocation: PlasmaCore.Types.BottomEdge

    // What the settings were when the window opened and after its last Apply:
    // Windows' Apply is live only while a setting differs from that, and dead
    // again once it has written them. A setting the view changes only writes
    // this object's property, so nothing is applied before Apply / OK (10 and
    // 11 apply at once, and have no Apply button).
    property var appliedSettings: ({})

    // Which page the window opens on: the panel's menu asks for the taskbar's,
    // the right click on Start for the Start menu's (ST-015).
    property bool startPage: false

    readonly property bool changed: {
        const was = appliedSettings;
        return was.locked !== undefined
            && (locked !== was.locked
                || autohide !== was.autohide
                || smallButtons !== was.smallButtons
                || labels !== was.labels
                || grouping !== was.grouping
                || search !== was.search
                || startFavorites !== was.startFavorites
                || startRecent !== was.startRecent
                || startAllApps !== was.startAllApps
                || startLargeIcons !== was.startLargeIcons
                || startRecentCount !== was.startRecentCount
                || startLayout !== was.startLayout
                || startPowerAction !== was.startPowerAction
                || hideInactive !== was.hideInactive
                || showDesktopButton !== was.showDesktopButton
                || panelLocation !== was.panelLocation);
    }

    function snapshot() {
        return {
            locked: locked,
            autohide: autohide,
            smallButtons: smallButtons,
            labels: labels,
            grouping: grouping,
            search: search,
            startFavorites: startFavorites,
            startRecent: startRecent,
            startAllApps: startAllApps,
            startLargeIcons: startLargeIcons,
            startRecentCount: startRecentCount,
            startLayout: startLayout,
            startPowerAction: startPowerAction,
            hideInactive: hideInactive,
            showDesktopButton: showDesktopButton,
            panelLocation: panelLocation
        };
    }

    function tabsConfig() {
        return panelRoot ? panelRoot.appletConfig("io.gitgud.wackyideas.seventasks") : null;
    }

    function startConfig() {
        return panelRoot ? panelRoot.appletConfig("io.gitgud.wackyideas.SevenStart") : null;
    }

    function trayConfig() {
        return panelRoot ? panelRoot.appletConfig("io.gitgud.wackyideas.systemtray") : null;
    }

    // Read what the panel and its applets have now. With startPage the window
    // opens on "Start Menu" (the right click on Start), else on "Taskbar".
    function reload(startPage) {
        dialog.startPage = startPage === true;
        const tasks = tabsConfig();
        const start = startConfig();
        const tray = trayConfig();
        locked = Plasmoid.configuration.locked !== false;
        // Auto-hide is the panel's own visibility, as Plasma's panel settings set it.
        autohide = panelRoot && panelRoot.panel
            ? panelRoot.panel.visibilityMode === PlasmoidShell.Panel.AutoHide : false;
        smallButtons = Plasmoid.configuration.smallButtons === true;
        labels = tasks ? tasks.showLabels === true : false;
        grouping = tasks ? tasks.groupingStrategy !== 0 : true;
        search = start ? start.showSearch !== false : true;
        startFavorites = start ? start.startShowFavorites !== false : true;
        startRecent = start ? start.startShowRecent !== false : true;
        startAllApps = start ? start.startShowAllApps !== false : true;
        startLargeIcons = start ? start.startLargeIcons !== false : true;
        const layout = start ? start.startLayout : "";
        startLayout = ["classic", "xp", "seven", "ten", "eleven"].indexOf(layout) >= 0 ? layout : "auto";
        const recent = start ? start.startRecentCount : 10;
        startRecentCount = (recent === undefined || recent === null)
            ? 10 : Math.max(0, Math.min(30, recent));
        const power = start ? start.startPowerAction : "";
        startPowerAction = ["shutdown", "reboot", "suspend", "logout", "lock"].indexOf(power) >= 0
            ? power : "shutdown";
        panelHeight = Plasmoid.configuration.panelThickness || 40;
        startCentred = Plasmoid.configuration.startCentred === true;
        // Windows' "Hide inactive icons": Plasma keeps every icon in the panel
        // unless it is told otherwise, which is this key inverted.
        hideInactive = tray ? tray.showAllItems !== true : true;
        hiddenInline = tray ? tray.hiddenArea === "panel" : false;
        showDesktopButton = Plasmoid.configuration.showDesktopButton !== false;
        panelLocation = panelRoot && panelRoot.panel ? panelRoot.panel.location : PlasmaCore.Types.BottomEdge;
        appliedSettings = snapshot();
        if (loader.item && loader.item.sync) {
            loader.item.sync();
        }
        if (loader.item && loader.item.selectTab) {
            loader.item.selectTab(dialog.startPage ? 1 : 0);
        }
    }

    // Write every setting; the views call it from Apply (XP, 7) or after each
    // change (10, 11, where there is no Apply).
    function apply() {
        const tasks = tabsConfig();
        if (tasks) {
            tasks.showLabels = labels;
            tasks.groupingStrategy = grouping ? 1 : 0;
            tasks.writeConfig();
        }
        const start = startConfig();
        if (start) {
            start.showSearch = search;
            start.startShowFavorites = startFavorites;
            start.startShowRecent = startRecent;
            start.startShowAllApps = startAllApps;
            start.startLargeIcons = startLargeIcons;
            start.startRecentCount = startRecentCount;
            start.startLayout = startLayout;
            start.startPowerAction = startPowerAction;
            start.writeConfig();
        }
        const tray = trayConfig();
        if (tray) {
            tray.showAllItems = !hideInactive;
            tray.hiddenArea = hiddenInline ? "panel" : "popup";
            tray.writeConfig();
        }
        Plasmoid.configuration.panelThickness = panelHeight;
        Plasmoid.configuration.startCentred = startCentred;
        Plasmoid.configuration.showDesktopButton = showDesktopButton;
        Plasmoid.configuration.smallButtons = smallButtons;
        Plasmoid.configuration.locked = locked;
        Plasmoid.configuration.writeConfig();
        if (panelRoot && panelRoot.panel) {
            // The thickness follows the small-buttons switch, and the panel
            // moves to the chosen edge: both at once, nothing logs out.
            panelRoot.applyThickness();
            if (panelRoot.panel.location !== panelLocation) {
                panelRoot.panel.location = panelLocation;
            }
            // Auto-hide is the panel view's own visibility, the one Plasma's
            // panel settings set; the view keeps it in appletsrc
            // ([PlasmaViews][Panel N] panelVisibility), so it survives a login
            // without a key of ours. No unlocking: PanelView::setVisibilityMode
            // does not look at immutability.
            const visibility = autohide ? PlasmoidShell.Panel.AutoHide : PlasmoidShell.Panel.NormalPanel;
            if (panelRoot.panel.visibilityMode !== visibility) {
                panelRoot.panel.visibilityMode = visibility;
            }
        }
        // "Lock the taskbar" is Plasma's immutability on the panel and on every
        // widget in it; the panel keeps that in one place.
        if (panelRoot && panelRoot.applyLock) {
            panelRoot.applyLock();
        }
        appliedSettings = snapshot();
    }

    // Windows' "Default" of the Start menu's page: every setting of it back to
    // what a fresh Windows and a fresh Plasma have. The page writes them like
    // its own controls do (10 and 11 at once; XP and 7 with Apply / OK).
    function startDefaults() {
        search = true;
        startFavorites = true;
        startRecent = true;
        startAllApps = true;
        startLargeIcons = true;
        startRecentCount = 10;
        startLayout = "auto";
        startPowerAction = "shutdown";
        if (loader.item && loader.item.sync) {
            loader.item.sync();
        }
        if (!classic) {
            apply();
        }
    }

    // Windows' OK: write and close.
    function accept() {
        apply();
        visible = false;
    }

    // Windows' Cancel, and the settings page's close button: nothing to keep
    // (10 and 11 write every change at once), only the window goes.
    function reject() {
        visible = false;
    }

    // "Customize…" / "Выберите значки…": the notification area's own window,
    // which lives with the tray applet. The tray has exactly one contextual
    // action — the one that opens it.
    function customizeNotifications() {
        const applet = panelRoot ? panelRoot.appletPlasmoid("io.gitgud.wackyideas.systemtray") : null;
        if (!applet) {
            return;
        }
        const actions = applet.contextualActions;
        if (actions && actions.length > 0) {
            actions[0].trigger();
        }
    }

    Loader {
        id: loader
        anchors.fill: parent
        source: dialog.classic ? Qt.resolvedUrl("TaskbarPropertiesClassic.qml")
                               : Qt.resolvedUrl("TaskbarSettingsPage.qml")
        onLoaded: {
            item.dialog = dialog;
            // The property sheet puts its check boxes and its picture to the
            // settings the window opened with.
            if (item.sync) {
                item.sync();
            }
            if (item.selectTab) {
                item.selectTab(dialog.startPage ? 1 : 0);
            }
        }
    }
}
