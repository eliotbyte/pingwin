/*
    SPDX-FileCopyrightText: 2013 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2022 Niccolò Venerandi <niccolo@venerandi.com>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import org.aeroshell.style
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support

import org.kde.plasma.core as PlasmaCore
import org.kde.ksvg as KSvg
import org.kde.plasma.components as PC3
import org.kde.plasma.shell as PanelShell
import org.kde.kquickcontrolsaddons
import org.kde.draganddrop as DragDrop
import org.kde.kirigami as Kirigami
import org.kde.plasma.workspace.dbus as DBus

import "LayoutManager.js" as LayoutManager

ContainmentItem {
    id: root
    width: 640
    height: 40
    // filled in by the shell (Panel.qml) with the plasma-workspace PanelView
    property var panel: null

    // Windows 10's taskbar is dark on a light system: its text and symbolic
    // icons (clock, tray) are white. The Win10 Plasma theme is a light one,
    // so the panel takes the theme's Complementary colours (white on dark)
    // for itself and everything in it; popups are windows of their own and
    // stay light.
    // (Only in 10: setting colorSet at all makes it win over inheritance.)
    Binding {
        target: root.Kirigami.Theme
        property: "colorSet"
        value: Kirigami.Theme.Complementary
        when: Style.family === "10"
        restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: root.Kirigami.Theme
        property: "inherit"
        value: false
        when: Style.family === "10"
        restoreMode: Binding.RestoreBindingOrValue
    }

    property int panelThickness: root.panel.thickness
    property bool panelFloating: root.panel.floating
    property bool panelFloatingApplets: root.panel.floatingApplets

    // Windows' "Use small taskbar buttons" (TB-015): a lower taskbar with
    // smaller icons, in 10 and 11. It is only a thickness - Task.qml draws
    // 16 px icons up to 30 px of height and 24 px above that, so 10's 40 -> 30
    // brings Windows' small buttons as well. It takes effect at once, on the
    // running panel; nothing logs out.
    readonly property bool smallButtons: Plasmoid.configuration.smallButtons === true
    readonly property int normalThickness: Math.max(24, Plasmoid.configuration.panelThickness || 40)
    // Windows 11's bar is 48 px and its small buttons are 40 (a -8); Windows 10
    // goes 40 -> 30 as the reference does.
    readonly property int smallThickness: Style.family === "11" ? 40 : normalThickness - 10

    function applyThickness() {
        if (!root.panel) {
            return;
        }
        root.panel.thickness = root.smallButtons ? root.smallThickness : root.normalThickness;
    }
    onSmallButtonsChanged: applyThickness()
    onNormalThicknessChanged: applyThickness()

    // A style writes the panel's height from its `apply.panel.height` (40 in 10,
    // 48 in 11) and the shell sets it on the view: with the small buttons on the
    // bar stays low, as Windows' does while that switch is on.
    Connections {
        target: root.panel
        enabled: root.smallButtons
        function onThicknessChanged() {
            if (root.panel && root.panel.thickness !== root.smallThickness) {
                root.panel.thickness = root.smallThickness;
            }
        }
    }

    onPanelThicknessChanged: {
        if(root.panel) {
            if(root.panel.userConfiguring) {
                Plasmoid.configuration.panelThickness = root.panel.thickness;
                Plasmoid.configuration.writeConfig();
            }
        }
    }
    onPanelFloatingChanged: {
        if(root.panel) {
            if(root.panel.userConfiguring) {
                Plasmoid.configuration.panelFloating = root.panel.floating;
                Plasmoid.configuration.writeConfig();
            }
        }
    }
    onPanelFloatingAppletsChanged: {
        if(root.panel) {
            if(root.panel.userConfiguring) {
                Plasmoid.configuration.panelFloatingApplets = root.panel.floatingApplets;
                Plasmoid.configuration.writeConfig();
            }
        }
    }

    onPanelChanged: {
        if(root.panel) {
            root.panel.floating = Plasmoid.configuration.panelFloating;
            root.panel.floatingApplets = Plasmoid.configuration.panelFloatingApplets;
            root.applyThickness();
            root.applyVisibility();
        }
    }

    // Windows' "Auto-hide the taskbar" is the panel view's visibility. Plasma
    // keeps the mode in the view's own config group, and a panel of our shell
    // has none (no [PlasmaViews] entry in appletsrc), so the switch lives in the
    // panel's config instead: the view's mode is mirrored there whenever it
    // changes, and put back on the view at every shell start.
    function applyVisibility() {
        if (!root.panel) {
            return;
        }
        const mode = Plasmoid.configuration.autoHide === true
            ? PanelShell.Panel.AutoHide : PanelShell.Panel.NormalPanel;
        if (root.panel.visibilityMode !== mode) {
            root.panel.visibilityMode = mode;
        }
    }
    Connections {
        target: root.panel
        function onVisibilityModeChanged() {
            const autoHide = root.panel.visibilityMode === PanelShell.Panel.AutoHide;
            if ((Plasmoid.configuration.autoHide === true) !== autoHide) {
                Plasmoid.configuration.autoHide = autoHide;
                Plasmoid.configuration.writeConfig();
            }
            if (autoHide) {
                autoHideRetry.tries = 0;
                autoHideRetry.restart();
            }
        }
    }
    // T63: PanelView makes its auto-hide screen edge when the panel window is
    // exposed. At a shell start the containment asks for AutoHide before that,
    // the edge is never made and the panel then stays out for the whole session
    // ("включено, но панель не скрывается"). restoreAutoHide() makes the edge
    // as soon as the window is up, so ask again for a moment after the switch.
    Timer {
        id: autoHideRetry
        interval: 700
        repeat: true
        property int tries: 0
        onTriggered: {
            if (++tries > 4 || !root.panel
                    || root.panel.visibilityMode !== PanelShell.Panel.AutoHide) {
                running = false;
                return;
            }
            root.panel.restoreAutoHide();
        }
    }

//BEGIN properties
    Layout.preferredWidth: fixedWidth || currentLayout.implicitWidth + currentLayout.horizontalDisplacement
    Layout.preferredHeight: fixedHeight || currentLayout.implicitHeight + currentLayout.verticalDisplacement

    property Item isShowDesktopApplet: gradientRect.updateProps, getShowDesktopApplet()

    property alias sevenTasksReference: gradientRect.applet
    function getShowDesktopApplet() {
        if(currentLayout.visibleChildren.length === 0) return null;
        var item = currentLayout.visibleChildren[currentLayout.visibleChildren.length-2];
        if(item) {
            if(typeof item.applet !== "undefined") {
                if(item.applet.Plasmoid.pluginName === "io.gitgud.wackyideas.win7showdesktop") {
                    return item;
                }
            }
        }
        return null;
    }
    property Item toolBox
    property var layoutManager: LayoutManager

    property Item configOverlay

    property bool isHorizontal: Plasmoid.formFactor !== PlasmaCore.Types.Vertical
    property int fixedWidth: 0
    property int fixedHeight: 0
    property bool hasSpacer
    // Windows 11 keeps Start and the task buttons in the middle of the
    // taskbar; XP, 7 and 10 have Start at its left. The style sets the default,
    // the taskbar settings window changes it.
    property bool startCentred: Plasmoid.configuration.startCentred === true
    // Windows' "Lock the taskbar", on by default: the panel cannot be moved or
    // configured, and neither can the widgets in it. The style sets it, the
    // panel's own menu and the taskbar settings window change it.
    readonly property bool locked: Plasmoid.configuration.locked !== false
    onLockedChanged: applyLock()
    // True when a widget is being drag and dropped within the panel.
    property bool dragAndDropping: false
    // True when e.g. the task manager is drag and dropping tasks.
    property bool appletRequestsInhibitDnD: false

    // Windows 10 and 11 carry search and the Task View button between Start
    // and the program buttons (T42). "auto" is the style's own - 10's box,
    // 11's icon - and the values are Windows' own choices. XP and 7 have
    // neither button.
    readonly property string taskbarSearchMode: {
        const value = Plasmoid.configuration.taskbarSearch;
        if (value === "hidden" || value === "icon" || value === "label" || value === "box") {
            return value;
        }
        return Style.family === "11" ? "icon" : "box";
    }
    readonly property bool taskViewShown: Plasmoid.configuration.taskViewButton !== false
    readonly property bool windowsTaskbar: Style.family === "10" || Style.family === "11"
    // The applet container of Start: the search pane follows it wherever the
    // person has put it, as Windows' search follows its Start button.
    property Item taskbarStartContainer: null

//END properties

//BEGIN functions
    function checkLastSpacer() {
        for (var i = 0; i < appletsModel.count; ++i) {
            const applet = appletsModel.get(i).applet;
            if (!applet || !applet.visible || !applet.Layout) {
                continue;
            }
            if ((isHorizontal && applet.Layout.fillWidth) ||
                (!isHorizontal && applet.Layout.fillHeight)) {
                    hasSpacer = true;
                return;
            }
        }
        hasSpacer = false;
    }

    // The applet container of Start, by its plugin name (T42). The pane of
    // search and Task View is drawn into the space the panel gives Start's
    // cell, so it needs that container, not the applet.
    function findTaskbarStartContainer() {
        for (let i = 0; i < currentLayout.children.length; ++i) {
            const child = currentLayout.children[i];
            if (child.isAppletContainer === true && child.applet
                && child.applet.Plasmoid
                && child.applet.Plasmoid.pluginName === "io.gitgud.wackyideas.SevenStart") {
                return child;
            }
        }
        return null;
    }
    function updateTaskbarStartContainer() {
        const found = findTaskbarStartContainer();
        if (taskbarStartContainer !== found) {
            taskbarStartContainer = found;
        }
    }

    // The space search and Task View take is a right margin of Start's own
    // cell: the layout then moves everything after it by exactly that much, so
    // the task buttons, the tray and the clock keep their places.
    function taskbarPaneMargin(index) {
        if (!windowsTaskbar || !isHorizontal || !taskbarStartContainer
            || index !== taskbarStartContainer.appletIndex) {
            return 0;
        }
        return taskbarPane.implicitWidth > 0
            ? (Style.family === "11"
                ? taskbarPane.implicitWidth + currentLayout.columnSpacing
                : Math.max(0, taskbarPane.implicitWidth - currentLayout.columnSpacing))
            : 0;
    }
    // Where the pane is drawn: the gap between Start and the next item.
    function taskbarPaneX() {
        const start = taskbarStartContainer;
        return currentLayout.x + start.x + start.width
            + (Style.family === "11" ? currentLayout.columnSpacing : 0);
    }

    // A click on the search box opens Start at its search (Windows 10 has no
    // field of its own in the Start menu, and typing goes there; 11's Start
    // focuses its own field). Without the Start applet nothing opens.
    function showTaskbarSearch() {
        for (let i = 0; i < appletsModel.count; ++i) {
            const item = appletsModel.get(i);
            const applet = item ? item.applet : null;
            if (applet && applet.Plasmoid
                && applet.Plasmoid.pluginName === "io.gitgud.wackyideas.SevenStart"
                && typeof applet.showSearch === "function") {
                applet.showSearch(root.taskbarSearchMode);
                return;
            }
        }
    }

    // Windows' Task View (Win+Tab) is Plasma's "Overview" effect: the windows
    // of the desktop and its neighbours with the desktops above them. KWin's
    // shortcut does it; the call is the one its own shortcut makes (the task
    // manager's "Minimize All" calls KWin the same way).
    function showTaskView() {
        DBus.SessionBus.asyncCall({
            service: "org.kde.kglobalaccel",
            path: "/component/kwin",
            iface: "org.kde.kglobalaccel.Component",
            member: "invokeShortcut",
            arguments: [new DBus.string("Overview")],
            signature: "(s)"
        });
    }

    function setTaskbarSearchMode(mode) {
        Plasmoid.configuration.taskbarSearch = mode;
        Plasmoid.configuration.writeConfig();
    }

    // ---- Windows' shell keys (T53) ----
    // The keys are held by pingwin-shortcuts, which sends the command
    // here as a D-Bus signal: the panel is the only thing that knows its Start
    // menu, its task buttons and the icons by the clock.
    function findApplet(pluginName) {
        for (let i = 0; i < appletsModel.count; ++i) {
            const item = appletsModel.get(i);
            const applet = item ? item.applet : null;
            if (applet && applet.Plasmoid && applet.Plasmoid.pluginName === pluginName) {
                return applet;
            }
        }
        return null;
    }

    // Win+X: the menu of system tools, the same one a right click on Start
    // opens (T05).
    function showQuickLinks() {
        const start = findApplet("io.gitgud.wackyideas.SevenStart");
        if (start && typeof start.showQuickLinks === "function") {
            start.showQuickLinks();
        }
    }

    // Win+T: the keyboard goes to the first task button; the arrows walk the
    // buttons, Enter opens the one under the focus. A panel does not take the
    // keyboard by itself, so its window is activated first (what Plasma's own
    // "cycle panels" shortcut does) and the task buttons get the focus a
    // moment later, once the window has it.
    function focusTaskButtons() {
        const tasks = findApplet("io.gitgud.wackyideas.seventasks");
        if (!tasks || typeof tasks.focusTaskButtons !== "function") {
            return;
        }
        // A panel is not a window that takes the keyboard by itself: Plasma's
        // own "cycle panels" shortcut is what gives it (KWin refuses to
        // activate a panel for requestActivate), so it is called here and the
        // task buttons get the focus a moment later.
        DBus.SessionBus.asyncCall({
            service: "org.kde.kglobalaccel",
            path: "/component/plasmashell",
            iface: "org.kde.kglobalaccel.Component",
            member: "invokeShortcut",
            arguments: [new DBus.string("cycle-panels")],
            signature: "(s)"
        });
        taskFocusTimer.taskApplet = tasks;
        taskFocusTimer.restart();
    }

    Timer {
        id: taskFocusTimer
        interval: 150
        property var taskApplet: null
        onTriggered: {
            if (taskApplet) {
                taskApplet.focusTaskButtons();
            }
        }
    }

    // Win+B: Windows puts the keyboard on the notification area. Plasma's tray
    // has no keyboard focus of its own, so this opens it - the nearest thing.
    function focusTray() {
        let tray = findApplet("io.gitgud.wackyideas.systemtray");
        if (!tray) {
            tray = findApplet("org.kde.plasma.systemtray");
        }
        // The tray's own state object: setting `expanded` on it is what its
        // chevron does (its root exposes the object as an alias).
        if (tray && tray.systemTrayState) {
            tray.systemTrayState.expanded = true;
        }
    }

    // Win+1…9: the taskbar button of that number - the window behind it, or
    // the pinned program to start.
    function activateTask(number) {
        const tasks = findApplet("io.gitgud.wackyideas.seventasks");
        if (tasks && typeof tasks.activateTaskAtIndex === "function") {
            tasks.activateTaskAtIndex(number - 1);
        }
    }

    // Win+A and Win+N (KEY-011, KEY-012, T56). Windows 10 has one flyout for
    // both - the action centre, with the notifications over the quick actions;
    // Windows 11 has the quick settings (Win+A) and the calendar with the
    // notifications (Win+N). XP and 7 have neither, and the keys do nothing
    // there, as in Windows.
    function showQuickSettings() {
        if (Style.family === "11") {
            notificationCenter.visible = false;
            quickSettings.toggle();
        } else if (Style.family === "10") {
            quickSettings.visible = false;
            notificationCenter.toggle();
        }
    }
    function showNotifications() {
        if (Style.family === "10" || Style.family === "11") {
            quickSettings.visible = false;
            notificationCenter.toggle();
        }
    }
    // The pencil of 11's quick settings: Windows' own "Изменить быстрые
    // настройки" leads to the page where the tiles are chosen - here the
    // taskbar settings, which carry the panel's and the Start menu's switches
    // (CONS-009: every change has a visible path).
    function openTaskbarSettings() {
        settingsDialog.reload();
        settingsDialog.visible = true;
    }

    function runWindowsKey(command, index) {
        if (command === "search") {
            showTaskbarSearch();
        } else if (command === "taskbar") {
            focusTaskButtons();
        } else if (command === "tray") {
            focusTray();
        } else if (command === "quicklinks") {
            showQuickLinks();
        } else if (command === "quicksettings") {
            showQuickSettings();
        } else if (command === "notifications") {
            showNotifications();
        } else if (command === "task") {
            activateTask(index);
        }
    }

    DBus.SignalWatcher {
        id: windowsKeys
        service: "org.pingwin.Shortcuts"
        path: "/Shortcuts"
        iface: "org.pingwin.Shortcuts"

        function dbuscmd(command, index) {
            root.runWindowsKey(String(command), Number(index));
        }
    }

    // How the strip is placed in the panel: Start and the task buttons either at
    // the left (XP, 7, 10) or in the middle (11), and in every style the tray,
    // the clock and the Show Desktop button at the right edge, as Windows has
    // them. The layout ends in one flexible spacer, so both are made by margins:
    // one on the first item, one on the first item after the task buttons, and
    // the spacer gives up exactly as much as the two take.
    readonly property var panelLayout: {
        const none = {left: 0, leftIndex: -1, right: 0, rightIndex: -1};
        if (!isHorizontal || !currentLayout || currentLayout.width <= 0) {
            return none;
        }
        // Only what the GridLayout places: applet containers and lastSpacer
        // (the Repeater is a child too, but takes no cell and no spacing).
        const children = Array.from(currentLayout.children).filter(
            c => c === lastSpacer || (c.isAppletContainer === true && c.visible));
        if (children.length < 2) {
            return none;
        }
        const nameOf = function (child) {
            return child.applet && child.applet.Plasmoid ? child.applet.Plasmoid.pluginName : "";
        };
        // The task buttons end the left part of the strip.
        let groupEnd = -1;
        for (let i = 0; i < children.length; ++i) {
            if (nameOf(children[i]) === "io.gitgud.wackyideas.seventasks") {
                groupEnd = i;
            }
        }
        if (groupEnd < 0 || groupEnd + 1 >= children.length || children[groupEnd + 1] === lastSpacer) {
            return none;
        }
        // Search and the Task View button sit between Start and the task
        // buttons (T42): they are part of the group 11 centres, and of the
        // space the layout has to place, though they are not children of it -
        // their space is a margin on Start's own cell.
        let paneExtra = 0;
        if (windowsTaskbar && taskbarStartContainer && taskbarPane.implicitWidth > 0) {
            paneExtra = Style.family === "11"
                ? taskbarPane.implicitWidth + 2 * currentLayout.columnSpacing
                : Math.max(0, taskbarPane.implicitWidth - currentLayout.columnSpacing);
        }
        // What the layout has left over, not counting the margins set here:
        // the trailing spacer is the only child that gives way.
        let used = paneExtra;
        for (let i = 0; i < children.length; ++i) {
            if (children[i] !== lastSpacer) {
                used += children[i].width;
            }
        }
        const slack = Math.round(currentLayout.width - used - Math.max(0, children.length - 1) * currentLayout.columnSpacing);
        if (slack <= 0) {
            return none;
        }
        // Windows 11 keeps Start and the task buttons in the middle; XP, 7
        // and 10 leave them at the left. Only with Start as the leftmost item:
        // with something left of it there is no Windows layout to copy.
        // Widths only, never x: the items' x already includes the margins set
        // here, and reading it feeds back (a GridLayout polish loop, the group
        // ends up half-centred and the right part is pushed off the screen).
        let left = 0;
        if (startCentred && nameOf(children[0]) === "io.gitgud.wackyideas.SevenStart") {
            let groupWidth = groupEnd * currentLayout.columnSpacing + paneExtra;
            for (let i = 0; i <= groupEnd; ++i) {
                groupWidth += children[i].width;
            }
            if (groupWidth > 0 && groupWidth < currentLayout.width) {
                left = Math.max(0, Math.min(Math.round((currentLayout.width - groupWidth) / 2), slack));
            }
        }
        // Everything after the task buttons is held to the right edge.
        // Indices in appletsModel, which is what a container knows about itself.
        return {left: left, leftIndex: children[0].appletIndex,
                right: Math.max(0, slack - left), rightIndex: children[groupEnd + 1].appletIndex};
    }

    function panelShiftFor(index) {
        const layout = root.panelLayout;
        if (index === layout.leftIndex) {
            return layout.left;
        }
        return index === layout.rightIndex ? layout.right : 0;
    }

    function plasmoidLocationString(): string {
        switch (Plasmoid.location) {
        case PlasmaCore.Types.LeftEdge:
            return "west";
        case PlasmaCore.Types.TopEdge:
            return "north";
        case PlasmaCore.Types.RightEdge:
            return "east";
        case PlasmaCore.Types.BottomEdge:
            return "south";
        }
        return "";
    }
//END functions

//BEGIN connections
    Containment.onAppletAdded: (applet, geometry) => {
        LayoutManager.addApplet(applet, geometry.x, geometry.y);
        root.checkLastSpacer();
        root.updateTaskbarStartContainer();
        // When a new preset panel is added, avoid calling save() multiple times
        Qt.callLater(LayoutManager.save);
        /*Qt.callLater(() => {
           gradientRect.applet = Qt.binding(() => { return gradientRect.findApplet(); });
           gradientRect.nextApplet = Qt.binding(() => { return gradientRect.findNextApplet(); });
        });*/
    }

    Containment.onAppletRemoved: (applet) => {
        let plasmoidItem = root.itemFor(applet);
        if (plasmoidItem) {
            appletsModel.remove(plasmoidItem.parent.index);
        }
        checkLastSpacer();
        LayoutManager.save();
    }

    Plasmoid.onUserConfiguringChanged: {
        if (!Plasmoid.userConfiguring) {
            gradientRect.updateProps = !gradientRect.updateProps
            if (root.configOverlay) {
                root.configOverlay.destroy();
                root.configOverlay = null;
            }
            return;
        }

        if (Plasmoid.immutable) {
            return;
        }

        Containment.applets.forEach(applet => applet.expanded = false);
        const component = Qt.createComponent("ConfigOverlay.qml");
        root.configOverlay = component.createObject(root, {
            "anchors.fill": dropArea,
            "anchors.rightMargin": root.isHorizontal ? toolBox.width : 0,
            "anchors.bottomMargin": !root.isHorizontal ? toolBox.height : 0,
        });
        component.destroy();
    }
//END connections

    DragDrop.DropArea {
        id: dropArea
        anchors.fill: parent

        // These are invisible and only used to read panel margins
        // Both will fallback to "standard" panel margins if the theme does not
        // define a normal or a thick margin.
        KSvg.FrameSvgItem {
            id: panelSvg
            visible: false
            imagePath: "widgets/panel-background"
            prefix: [root.plasmoidLocationString(), ""]
        }
        KSvg.FrameSvgItem {
            id: thickPanelSvg
            visible: false
            prefix: ['thick'].concat(panelSvg.prefix)
            imagePath: "widgets/panel-background"
        }
        property bool marginAreasEnabled: panelSvg.margins != thickPanelSvg.margins
        property var marginHighlightSvg: KSvg.Svg{imagePath: "widgets/margins-highlight"}
        //Margins are either the size of the margins in the SVG, unless that prevents the panel from being at least half a smallMedium icon) tall at which point we set the margin to whatever allows it to be that...or if it still won't fit, 1.
        //the size a margin should be to force a panel to be the required size above
        readonly property real spacingAtMinSize: Math.floor(Math.max(1, (isHorizontal ? root.height : root.width) - Kirigami.Units.iconSizes.smallMedium)/2)

        Component.onCompleted: {
            LayoutManager.plasmoid = root.Plasmoid;
            LayoutManager.root = root;
            LayoutManager.layout = currentLayout;
            LayoutManager.marginHighlights = [];
            LayoutManager.appletsModel = appletsModel;
            LayoutManager.restore();
            root.updateTaskbarStartContainer();

            root.Plasmoid.internalAction("configure").visible = Qt.binding(function() {
                return !root.Plasmoid.immutable;
            });
            root.Plasmoid.internalAction("configure").enabled = Qt.binding(function() {
                return !root.Plasmoid.immutable;
            });
        }

        onDragEnter: event => {
            if (Plasmoid.immutable || root.appletRequestsInhibitDnD) {
                event.ignore();
                return;
            }
            //during drag operations we disable panel auto resize
            root.fixedWidth = root.Layout.preferredWidth
            root.fixedHeight = root.Layout.preferredHeight
            appletsModel.insert(LayoutManager.indexAtCoordinates(event.x, event.y), {applet: dndSpacer})
        }

        onDragMove: event => {
            LayoutManager.move(dndSpacer.parent, LayoutManager.indexAtCoordinates(event.x, event.y));
        }

        onDragLeave: event => {
            /*
            * When reordering task items, dragLeave signal will be emitted directly
            * without dragEnter, and in this case parent.index is undefined, so also
            * check if dndSpacer is in appletsModel.
            */
            if (typeof(dndSpacer.parent.index) === "number") {
                if(dndSpacer.parent.index >= 0) appletsModel.remove(dndSpacer.parent.index);
                root.fixedWidth = root.fixedHeight = 0;
            }
        }

        onDrop: event => {
            if(dndSpacer.parent.index > 0)
            appletsModel.remove(dndSpacer.parent.index);
            root.processMimeData(event.mimeData, event.x, event.y);
            event.accept(event.proposedAction);
            root.fixedWidth = root.fixedHeight = 0;
        }

//BEGIN components
        Component {
            id: appletContainerComponent
            // This loader conditionally manages the BusyIndicator, it's not
            // loading the applet. The applet becomes a regular child item.
            Loader {
                id: container
                required property Item applet
                required property int index
                property Item dragging
                property bool isAppletContainer: true
                property bool isMarginSeparator: ((applet.plasmoid?.constraintHints & Plasmoid.MarginAreasSeparator) == Plasmoid.MarginAreasSeparator)
                property int appletIndex: index // To make sure it's always readable even inside other models

                // The applet gets this containment, so the Start button's
                // right click menu can open the settings window on its Start
                // Menu tab (T27). An applet that has no such function ignores
                // it.
                Component.onCompleted: root.registerPanelApplet(applet)
                property bool inThickArea: false
                // The Show Desktop button can be switched off in the taskbar
                // settings; the applet stays in the layout, so its place is kept.
                readonly property bool switchedOff: applet.plasmoid?.pluginName === "io.gitgud.wackyideas.win7showdesktop"
                                                    && Plasmoid.configuration.showDesktopButton === false
                visible: (applet.plasmoid?.status !== PlasmaCore.Types.HiddenStatus && !container.switchedOff)
                         || (!Plasmoid.immutable && Plasmoid.userConfiguring) || Containment.corona.editMode;

                //when the applet moves caused by its resize, don't animate.
                //this is completely heuristic, but looks way less "jumpy"
                property bool movingForResize: false

                function getMargins(side, returnAllMargins = false, overrideFillArea = null, overrideThickArea = null): real {
                    if (!applet || !applet.plasmoid) {
                        return 0;
                    }
                    //Margins are either the size of the margins in the SVG, unless that prevents the panel from being at least half a smallMedium icon + smallSpace) tall at which point we set the margin to whatever allows it to be that...or if it still won't fit, 1.
                    let fillArea = overrideFillArea === null ? applet && (applet.plasmoid.constraintHints & Plasmoid.CanFillArea) : overrideFillArea
                    let inThickArea = overrideThickArea === null ? container.inThickArea : overrideThickArea
                    var layout = {
                        top: isHorizontal, bottom: isHorizontal,
                        right: !isHorizontal, left: !isHorizontal
                    };
                    return ((layout[side] || returnAllMargins) && !fillArea) ? Math.round(Math.min(dropArea.spacingAtMinSize, (inThickArea ? thickPanelSvg.fixedMargins[side] : panelSvg.fixedMargins[side]))) : 0;
                }

                Layout.topMargin: getMargins('top')
                Layout.bottomMargin: getMargins('bottom')
                Layout.leftMargin: root.panelShiftFor(container.appletIndex)
                Layout.rightMargin: root.taskbarPaneMargin(container.appletIndex)

                // Always fill width/height, in order to still shrink the applet when there is not enough space.
                // When the applet doesn't want to expand set a Layout.maximumWidth accordingly
                // https://bugs.kde.org/show_bug.cgi?id=473420
                Layout.fillWidth: true
                Layout.fillHeight: true
                property bool wantsToFillWidth: applet?.Layout.fillWidth
                property bool wantsToFillHeight: applet?.Layout.fillHeight
                onWantsToFillWidthChanged: checkLastSpacer()
                onWantsToFillHeightChanged: checkLastSpacer()

                property int availWidth: root.width - Layout.leftMargin - Layout.rightMargin
                property int availHeight: root.height - Layout.topMargin - Layout.bottomMargin
                function findPositive(first, second) {return first > 0 ? first : second}

    // BEGIN BUG 454095: do not combine these expressions to a function or the bindings won't work
                Layout.minimumWidth: root.isHorizontal ? findPositive(applet?.Layout.minimumWidth, availHeight) : availWidth
                Layout.minimumHeight: !root.isHorizontal ? findPositive(applet?.Layout.minimumHeight, availWidth) : availHeight

                Layout.preferredWidth: root.isHorizontal ? findPositive(applet?.Layout.preferredWidth, Layout.minimumWidth) : availWidth
                Layout.preferredHeight: !root.isHorizontal ? findPositive(applet?.Layout.preferredHeight, Layout.minimumHeight) : availHeight

                Layout.maximumWidth: root.isHorizontal ? (wantsToFillWidth ? findPositive(applet?.Layout.maximumWidth, root.width) : Math.min(applet?.Layout.maximumWidth, Layout.preferredWidth)) : availWidth
                Layout.maximumHeight: !root.isHorizontal ? (wantsToFillHeight ? findPositive(applet?.Layout.maximumHeight, root.height) : Math.min(applet?.Layout.maximumHeight, Layout.preferredHeight)) : availHeight
    // END BUG 454095

                Item {
                    id: marginHighlightElements
                    anchors.fill: parent
                    // index -1 is for floating applets, which do not need a margin highlight
                    opacity: Plasmoid.containment.corona.editMode && dropArea.marginAreasEnabled && !root.dragAndDropping && index != -1 ? 1 : 0
                    Behavior on opacity {
                        NumberAnimation {
                            duration: Kirigami.Units.longDuration
                            easing.type: Easing.InOutQuad
                        }
                    }

                    component SideMargin: KSvg.SvgItem {
                        property string side; property bool fill: true
                        property int inset; property int padding
                        property var west: ({'left': 'top', 'top': 'left', 'right': 'top', 'bottom': 'left'})
                        property var mirror: ({'left': 'right', 'top': 'bottom', 'right': 'left', 'bottom': 'top'})
                        property var onComponentCompleted: {
                            let left = west[side]
                            let right = mirror[left]
                            let up = mirror[side]
                            anchors[up] = undefined
                            if (root.isHorizontal) {
                                height = padding;
                            } else {
                                width = padding;
                            }
                            anchors[left+'Margin'] = - currentLayout.rowSpacing/2 - (appletIndex == 0 ? dropArea.anchors[left + 'Margin'] + currentLayout.x : 0)
                            anchors[right+'Margin'] = - currentLayout.rowSpacing/2 - (appletIndex == appletsModel.count-1 ? dropArea.anchors[right + 'Margin'] + currentLayout.toolBoxSize : 0)
                            anchors[side+'Margin'] = - inset
                        }
                        elementId: fill ? 'fill' : (root.isHorizontal ? side + (inThickArea ? 'left' : 'right') : (inThickArea ? 'top' : 'bottom') + side)
                        svg: dropArea.marginHighlightSvg
                        anchors {top: parent.top; left: parent.left; right: parent.right; bottom: parent.bottom}
                    }
                    Repeater {
                        model: ['top', 'bottom', 'right', 'left']
                        SideMargin {
                            side: modelData
                            inset: container.getMargins(side)
                            visible: (modelData === 'top' || modelData === 'bottom') === root.isHorizontal
                            padding: container.getMargins(side, false, false, isMarginSeparator ? false : inThickArea)
                        }
                    }
                    Repeater {
                        model: ['top', 'bottom', 'right', 'left']
                        SideMargin {
                            side: modelData
                            inset: -container.getMargins(side, false, false, false)
                            padding: container.getMargins(side, false, false, true) + inset
                            visible: isMarginSeparator && (modelData === 'top' || modelData === 'bottom') === root.isHorizontal
                            fill: false
                        }
                    }
                }

                onAppletChanged: {
                    if (applet) {
                        applet.parent = container
                        applet.anchors.fill = container
                        root.registerPanelApplet(applet)
                        //applet.Plasmoid.internalAction("configure").text = "Properties"

                    } else {
                        appletsModel.remove(index)
                    }
                }
                active: applet && applet.Plasmoid.busy
                sourceComponent: PC3.BusyIndicator {
                    z: 999
                }

                property int oldX: 0
                property int oldY: 0
                onXChanged: if (oldX) animateFrom(oldX, y)
                onYChanged: if (oldY) animateFrom(x, oldY)
                transform: Translate{id: translation}
                function animateFrom(xa, ya) {
                    if (isHorizontal) translation.x = xa - x
                    else translation.y = ya - y
                    oldX = oldY = 0
                    translAnim.running = true
                }
                NumberAnimation {
                    id: translAnim
                    duration: Kirigami.Units.shortDuration
                    easing.type: Easing.OutCubic
                    target: translation
                    properties: "x,y"
                    to: 0
                }
            }
        }
//END components

//BEGIN UI elements

        anchors {
            leftMargin: 0//isHorizontal ? Math.min(dropArea.spacingAtMinSize, panelSvg.fixedMargins.left) : 0
            rightMargin: 0//isHorizontal ? Math.min(dropArea.spacingAtMinSize, panelSvg.fixedMargins.right) : 0
            topMargin: isHorizontal ? 0 : Math.min(dropArea.spacingAtMinSize, panelSvg.fixedMargins.top)
            bottomMargin: isHorizontal ? 0 : Math.min(dropArea.spacingAtMinSize, panelSvg.fixedMargins.bottom)
        }

        Item {
            id: dndSpacer
            property bool busy: false
            Layout.preferredWidth: width
            Layout.preferredHeight: height
            width: isHorizontal ? Kirigami.Units.iconSizes.sizeForLabels * 5 : currentLayout.width
            height: isHorizontal ? currentLayout.height : Kirigami.Units.iconSizes.sizeForLabels * 5
        }


        ListModel {
            id: appletsModel
        }


        Rectangle {
            id: gradientRect
            anchors.fill: currentLayout
            // Windows 7's glass is darker outside the task buttons; XP, 10 and 11
            // have one even colour (in 11 it showed as a grey slab left of the
            // centred Start button).
            visible: Style.family === "7"
            anchors.topMargin: plasmoidLocationString() === "south" ? panelSvg.fixedMargins.top : 0
            function updateBottomMargin() {
                if(plasmoidLocationString() === "north") return panelSvg.fixedMargins.bottom
                    else if(plasmoidLocationString() === "west" || plasmoidLocationString() === "east") {
                        if(root.isShowDesktopApplet) {
                            return root.isShowDesktopApplet.Layout.maximumHeight;
                        }
                        return 0;
                    }
                    else return 0;
            }
            function updateRightMargin() {
                if(plasmoidLocationString() === "east") return panelSvg.fixedMargins.right;
                else if(plasmoidLocationString() === "south" || plasmoidLocationString() === "north") {
                    var result = -parent.anchors.rightMargin;
                    if(root.isShowDesktopApplet) {
                        result += root.isShowDesktopApplet.Layout.maximumWidth;
                    }
                    return result;
                }
                else return 0;
            }
            anchors.bottomMargin: updateProps, updateBottomMargin()
            anchors.leftMargin: plasmoidLocationString() === "west" ? panelSvg.fixedMargins.left : 0
            anchors.rightMargin: updateProps, updateRightMargin()
            gradient: Gradient {
                orientation: isHorizontal ? Gradient.Horizontal : Gradient.Vertical
                GradientStop { position: 0.0; color: gradientRect.tint  }
                GradientStop { position: gradientRect.gradStart; color: gradientRect.tint }
                GradientStop { position: gradientRect.gradStart+0.02; color: gradientRect.gradColor}
                GradientStop { position: gradientRect.gradEnd-0.02; color: gradientRect.gradColor}
                GradientStop { position: gradientRect.gradEnd; color: gradientRect.tint }
            }
            property int updateProps: 0
            property string tint: "#36000000"
            property string gradColor: iconsOnlyApplet ? "transparent" : gradientRect.tint
            property double gradStart: {
                if(root.isHorizontal) {
                    return (iconsOnlyApplet ? (applet.x / applet.availWidth) : 0.1)
                } else {
                    return (iconsOnlyApplet ? (applet.y / applet.availHeight) : 0.1)
                }
            }
            property double gradEnd: {
                if(root.isHorizontal) {
                    if(nextApplet) {
                        return iconsOnlyApplet ? (nextApplet.x / nextApplet.availWidth) : 0.1;
                    } else {
                        return (iconsOnlyApplet ? ((applet.x+applet.Layout.maximumWidth) / applet.availWidth) : 0.1)
                    }
                }
                else {
                    if(nextApplet) {
                        return iconsOnlyApplet ? (nextApplet.y / nextApplet.availHeight) : 0.1;
                    } else {
                        return (iconsOnlyApplet ? ((applet.y+applet.Layout.maximumHeight) / applet.availHeight) : 0.1)
                    }
                }
            }
            property bool iconsOnlyApplet: applet ? applet.applet.iconsOnly : false
            property int index: applet ? applet.index : -1
            property int count: appletsModel.count
            property string targetPlasmoid: "io.gitgud.wackyideas.seventasks"
            function findApplet() {
                for(var i = 0; i < currentLayout.visibleChildren.length; i++) {
                    if(currentLayout.visibleChildren[i].applet.Plasmoid.pluginName === targetPlasmoid) {
                        return currentLayout.visibleChildren[i];
                    }
                }
                return null
            }
            function findNextApplet() {
                for(var i = 0; i < currentLayout.visibleChildren.length; i++) {
                    if(currentLayout.visibleChildren[i].applet.Plasmoid.pluginName === targetPlasmoid) {
                        if(i == currentLayout.visibleChildren.length-1) {
                            return null;
                        }
                        return currentLayout.visibleChildren[i+1];
                    }
                }
                return null;
            }
            property Item nextApplet: updateProps, findNextApplet();
            property Item applet: updateProps, findApplet();
        }
        XpTray {
            layout: currentLayout
        }
        // Windows' search and Task View button, drawn into the margin Start's
        // cell leaves for them (taskbarPaneMargin above). Declared before the
        // layout: the containers' margins are bound to its width, and a binding
        // that reads it while it is still being built would come out empty.
        TaskbarSearchPane {
            id: taskbarPane
            z: 1
            panelRoot: root
            visible: root.windowsTaskbar && root.isHorizontal && root.taskbarStartContainer !== null
                     && implicitWidth > 0
            x: root.taskbarStartContainer ? root.taskbarPaneX() : 0
            y: 0
            height: root.height
        }
        GridLayout {
            id: currentLayout

            Repeater {
                model: appletsModel
                delegate: appletContainerComponent
            }

            rowSpacing: Kirigami.Units.smallSpacing
            columnSpacing: Kirigami.Units.smallSpacing

            x: Qt.application.layoutDirection === Qt.RightToLeft && isHorizontal ? toolBoxSize : 0;
            readonly property int toolBoxSize: !toolBox || !Plasmoid.containment.corona.editMode || Qt.application.layoutDirection === Qt.RightToLeft ? 0 : (isHorizontal ? toolBox.width : toolBox.height)

            property int horizontalDisplacement: dropArea.anchors.leftMargin + dropArea.anchors.rightMargin + (isHorizontal ? currentLayout.toolBoxSize : 0)
            property int verticalDisplacement: dropArea.anchors.topMargin + dropArea.anchors.bottomMargin + (isHorizontal ? 0 : currentLayout.toolBoxSize)

    // BEGIN BUG 454095: use lastSpacer to left align applets, as implicitWidth is updated too late
            width: root.width - horizontalDisplacement
            height: root.height - verticalDisplacement

            Item {
                id: lastSpacer
                visible: !root.hasSpacer
                Layout.fillWidth: true
                Layout.fillHeight: true

                /**
                * This index will be used when adding a new panel.
                *
                * @see LayoutManager.indexAtCoordinates
                */
                readonly property alias index: appletsModel.count
            }
    // END BUG 454095

            rows: isHorizontal ? 1 : currentLayout.children.length
            columns: isHorizontal ? currentLayout.children.length : 1
            flow: isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
            layoutDirection: Qt.application.layoutDirection
        }
    }
    MouseArea {
        anchors.fill: parent
        visible: Containment.corona.editMode && !Plasmoid.userConfiguring
        hoverEnabled: true
        onClicked: Plasmoid.internalAction("configure").trigger()
        Rectangle {
            anchors.fill: parent
            color: Kirigami.Theme.highlightColor
            opacity: 0.5
            visible: parent.containsMouse
        }
        PlasmaCore.ToolTipArea {
            id: toolTipArea
            anchors.fill: parent
            mainText: Plasmoid.internalAction("configure").text
            icon: "configure"
        }
        Accessible.name: Plasmoid.internalAction("configure").text
        Accessible.description: i18nd("plasma_shell_org.kde.plasma.desktop", "Open Panel configuration ui")
        Accessible.role: Accessible.Button
    }
    PC3.ToolButton {
        id: addWidgetsButton
        anchors.centerIn: parent
        visible: appletsModel.count === 0
        text: isHorizontal ? i18nd("plasma_shell_org.kde.plasma.desktop", "Add Widgets…") : undefined
        icon.name: "list-add-symbolic"
        onClicked: Plasmoid.internalAction("add widgets").trigger()
    }
//END UI elements

    // ---- taskbar settings in the panel's own menu ----
    // The right click on the empty part of the panel is Plasma's panel menu, and
    // the items it shows come from the containment: ours are added here.
    function appletConfig(type) {
        for (let i = 0; i < appletsModel.count; ++i) {
            const item = appletsModel.get(i);
            const applet = item ? item.applet : null;
            if (applet && applet.plasmoid && applet.plasmoid.pluginName === type) {
                return applet.plasmoid.configuration;
            }
        }
        return null;
    }

    // A widget of this panel by its plugin name, as the Plasma::Applet it is.
    function appletPlasmoid(type) {
        const widgets = Plasmoid.applets;
        for (let i = 0; i < widgets.length; ++i) {
            if (widgets[i].pluginName === type) {
                return widgets[i];
            }
        }
        return null;
    }

    // "Lock the taskbar" is Plasma's immutability, on the panel and on every
    // widget in it. On the panel it takes Plasma's own "Add or Manage Widgets…"
    // and "Open Panel Configuration" out of the panel menu; on the widgets their
    // "Configure …" and "Alternatives". libplasma asks the corona for a widget's
    // immutability, not its containment (applet.cpp, Applet::immutability()), so
    // the widgets have to be told one by one.
    function applyLock() {
        const immutability = locked ? PlasmaCore.Types.UserImmutable : PlasmaCore.Types.Mutable;
        Plasmoid.immutability = immutability;
        const widgets = Plasmoid.applets;
        for (let i = 0; i < widgets.length; ++i) {
            if (widgets[i].immutability !== immutability) {
                widgets[i].immutability = immutability;
            }
        }
    }

    // The Start button's right click menu asks this containment to open the
    // taskbar properties window on its "Start Menu" tab (ST-015, T27). The
    // window lives here; an applet cannot reach another applet's QML objects,
    // so every applet is handed this item when its container is built
    // (registerPanelApplet below), and the menus call its openStartProperties().
    function registerPanelApplet(item) {
        if (item && typeof item.setPanelSettingsHost === "function") {
            item.setPanelSettingsHost(root);
        }
    }

    function openStartProperties() {
        settingsDialog.reload(true);
        settingsDialog.visible = true;
    }

    // "Show desktop": the same as a click on the Show Desktop button at the right
    // end of the panel, so its action is called rather than KWin's MinimizeAll
    // again.
    function showDesktop() {
        const applet = appletPlasmoid("io.gitgud.wackyideas.win7showdesktop");
        if (applet) {
            applet.activated();
        }
    }

    function runTaskManager() {
        // Ctrl+Shift+Esc in apply.shortcuts starts the same program; the data
        // source runs it and drops the source again when it has finished.
        executable.connectSource("plasma-systemmonitor");
    }

    // Windows 10 and 11 call the item that opens the window "Taskbar settings",
    // XP and 7 "Properties"; 7's task manager item says "Start Task Manager".
    readonly property string settingsText: (Style.family === "xp" || Style.family === "7")
        ? i18n("Properties") : i18n("Taskbar settings")
    readonly property string taskManagerText: Style.family === "7"
        ? i18n("Start Task Manager") : i18n("Task Manager")

    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: sourceName => disconnectSource(sourceName)
    }

    // Windows' right click on the empty part of the taskbar: show the desktop,
    // the task manager, the lock and the window with the options. Plasma adds
    // its own panel and widget items next to these; with the panel locked they
    // are gone (see applyLock). The items have no icons, as in Windows.
    Plasmoid.contextualActions: [
        // Windows 10's "Поиск" group and "Показать кнопку Просмотра задач"
        // (T42). Plasma's panel menu is a QMenu built from these actions, and
        // QML cannot make a QMenu to hang under one of them, so Windows' three
        // search choices are three items in a group of their own rather than a
        // submenu. 11 has the same settings on the taskbar settings page only,
        // as Windows 11 does.
        PlasmaCore.Action {
            text: i18n("Hidden")
            visible: Style.family === "10"
            checkable: true
            checked: root.taskbarSearchMode === "hidden"
            onTriggered: root.setTaskbarSearchMode("hidden")
        },
        PlasmaCore.Action {
            text: i18n("Show search icon")
            visible: Style.family === "10"
            checkable: true
            checked: root.taskbarSearchMode === "icon"
            onTriggered: root.setTaskbarSearchMode("icon")
        },
        PlasmaCore.Action {
            text: i18n("Show search box")
            visible: Style.family === "10"
            checkable: true
            checked: root.taskbarSearchMode === "box"
            onTriggered: root.setTaskbarSearchMode("box")
        },
        PlasmaCore.Action {
            text: i18n("Show Task View button")
            visible: Style.family === "10"
            checkable: true
            checked: root.taskViewShown
            onTriggered: {
                Plasmoid.configuration.taskViewButton = !root.taskViewShown;
                Plasmoid.configuration.writeConfig();
            }
        },
        PlasmaCore.Action {
            isSeparator: true
        },
        PlasmaCore.Action {
            text: i18n("Show desktop")
            onTriggered: root.showDesktop()
        },
        PlasmaCore.Action {
            isSeparator: true
        },
        PlasmaCore.Action {
            text: root.taskManagerText
            onTriggered: root.runTaskManager()
        },
        PlasmaCore.Action {
            isSeparator: true
        },
        PlasmaCore.Action {
            text: i18n("Lock the taskbar")
            checkable: true
            checked: root.locked
            onTriggered: {
                Plasmoid.configuration.locked = !root.locked;
                Plasmoid.configuration.writeConfig();
            }
        },
        PlasmaCore.Action {
            text: root.settingsText
            onTriggered: {
                settingsDialog.reload();
                settingsDialog.visible = true;
            }
        }
    ]

    // Widgets that arrive after the start (dragged in, or the panel's own
    // applets while the shell loads) get the lock too.
    Connections {
        target: appletsModel
        function onCountChanged() {
            root.applyLock();
            root.updateTaskbarStartContainer();
        }
    }

    Component.onCompleted: applyLock()

    TaskbarSettingsDialog {
        id: settingsDialog
        panelRoot: root
    }

    // ---- Windows' quick settings and notification centre (T56) ----
    // Two flyouts of the shell, drawn in the style's own colours: 10's action
    // centre (Win+A: notifications above the quick actions) and 11's quick
    // settings (Win+A) and notification centre (Win+N: calendar and
    // notifications). XP and 7 have neither window - Windows has none there -
    // and the keys do nothing in those styles.
    QuickSettingsBackends {
        id: quickBackends
    }
    QuickSettings {
        id: quickSettings
        plasmoidItem: root
        shell: quickBackends
    }
    NotificationCenter {
        id: notificationCenter
        plasmoidItem: root
        shell: quickBackends
    }
}
