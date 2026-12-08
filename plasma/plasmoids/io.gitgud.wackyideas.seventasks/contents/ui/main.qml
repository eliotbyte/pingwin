/*
    SPDX-FileCopyrightText: 2012-2016 Eike Hein <hein@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts 1.15
import QtQml 2.15

import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.components 3.0 as PlasmaComponents3
import org.kde.plasma.core as PlasmaCore
import org.kde.ksvg 1.0 as KSvg
import org.kde.plasma.private.mpris as Mpris
import org.kde.kirigami 2.20 as Kirigami
import org.kde.kitemmodels as KItemModels

import org.kde.taskmanager as TaskManager
import aeroshell.taskmanager as TaskManagerApplet
import org.kde.plasma.workspace.dbus as DBus

import org.kde.kquickcontrolsaddons
import org.kde.kwindowsystem
import org.kde.notificationmanager as NotificationManager
import org.aeroshell.style

import "code/layoutmetrics.js" as LayoutMetrics
import "code/tools.js" as TaskTools

PlasmoidItem {
    id: tasks

    // For making a bottom to top layout since qml flow can't do that.
    // We just hang the task manager upside down to achieve that.
    // This mirrors the tasks as well, so we just rotate them again to fix that (see Task.qml).
    rotation: Plasmoid.configuration.reverseMode && Plasmoid.formFactor === PlasmaCore.Types.Vertical ? 180 : 0

    readonly property bool shouldShrinkToZero: tasksModel.count === 0
    property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    property bool iconsOnly: !Plasmoid.configuration.showLabels //Plasmoid.pluginName === "org.kde.plasma.icontasks"
    // The style draws the buttons: XP Luna bitmaps, 7 Aero glass, 10/11 flat.
    readonly property string styleFamily: Style.family
    readonly property bool flatButtons: styleFamily === "10" || styleFamily === "11"
    // Windows 11 centres Start and the task buttons (the panel's startCentred):
    // the widget then takes only the width of its buttons instead of filling
    // the panel, or there is nothing left for the panel to centre.
    readonly property bool centred: !vertical && Plasmoid.containment && Plasmoid.containment.configuration
                                    ? Plasmoid.containment.configuration.startCentred === true : false

    // Plasma offers the widget under the cursor its own "configure" action,
    // which is what puts "Настроить виджет «SevenTasks»…" into the panel menu,
    // and libplasma shows it on a locked widget as well (it asks
    // KAuthorized::authorize("plasma/allow_configure_when_locked"), which allows
    // it by default). A locked taskbar - the styles' default - must not offer
    // it: the taskbar's options are in the panel menu and in the settings
    // window. libplasma writes the action's own visibility whenever the
    // widget's immutability changes (applet.cpp, flushPendingConstraints), and
    // that write would undo a Binding, so the value is set again on the signal
    // the write is followed by.
    function updateConfigureAction() {
        const action = Plasmoid.internalAction("configure");
        if (action) {
            action.visible = !Plasmoid.containment.immutable;
        }
    }

    Connections {
        target: Plasmoid
        function onImmutabilityChanged() { tasks.updateConfigureAction(); }
    }

    Connections {
        target: Plasmoid.containment
        function onImmutabilityChanged() { tasks.updateConfigureAction(); }
    }

    // The taskbar's options (task manager, labels, the Start menu's search box,
    // the panel height) are in the panel's menu and in the settings window, as
    // Windows has them; the applet needs no menu of its own.

    NotificationManager.Notifications {
        id: historyModel
        showExpired: true
        showDismissed: true
        showJobs: true
        groupLimit: 2
        expandUnread: true
    }

    onIconsOnlyChanged: {
        iconGeometryTimer.start();
    }

    function findTask(desktopItem) {
        const pinnedTasks = Plasmoid.configuration.launchers;
        for(var i = 0; i < pinnedTasks.length; i++) {
            if(pinnedTasks[i] == desktopItem)
                return i;
        }
        return -1;
    }
    function pinTask(desktopItem) {
        tasksModel.requestAddLauncher(desktopItem);
    }
    function unpinTask(desktopItem) {
        var pinnedTasks = Plasmoid.configuration.launchers;
        const pinnedTaskIndex = findTask(desktopItem);
        if(pinnedTaskIndex == -1) {
            return false;
        }
        tasksModel.requestRemoveLauncher(desktopItem);
        return true;

    }

    property var jumpListItem: null
    property bool pinnedToolTipOpen: false
    property bool toolTipOpen: false
    onJumpListItemChanged: {
        taskList.forceMouseEvent();
    }

    property QtObject jumpListComponent: Qt.createComponent("TasksMenu.qml");
    property QtObject contextMenuComponent: Qt.createComponent("ContextMenu.qml")

    property bool needLayoutRefresh: false;
    property var taskClosedWithMouseMiddleButton: []
    property alias taskList: taskList
    property alias animationManager: animationManager

    property alias taskBackend: backend
    property alias mediaBackend: mpris2Source

    property int pulseAudioUsers: 0

    property bool compositionEnabled: true

    function acquirePulseAudioMonitoring() {
        ++pulseAudioUsers;
        if (!pulseAudio.item) {
            --pulseAudioUsers;
        }
        return pulseAudio.item !== null;
    }

    function releasePulseAudioMonitoring() {
        if (pulseAudioUsers > 0 && --pulseAudioUsers === 0) {
            clearAudioStreams();
        }
    }

    function clearAudioStreams() {
        for (var i = 0; i < tasksModel.count; ++i) {
            var task = taskList.itemAtIndex(i);
            if (task) {
                task.audioStreams = [];
            }
        }
    }

    Item {
        id: animationManager
        property var finishAnimation: {}

        function addItem(id) {
            if(typeof finishAnimation === "undefined")
                finishAnimation = {};
            finishAnimation[id] = true;
        }
        function getItem(id) {
            if(typeof finishAnimation[id] === "undefined") return false;
            return finishAnimation[id];
        }
        function removeItem(id) {
            if(typeof finishAnimation[id] === "undefined") return;
            delete finishAnimation[id];
        }
        Component.onCompleted: {
            finishAnimation = {};
        }
    }

    preferredRepresentation: fullRepresentation

    Plasmoid.constraintHints: Plasmoid.CanFillArea

    Layout.fillWidth: tasks.vertical ? true : (Plasmoid.configuration.fill && !tasks.centred)
    // Every button of an icons-only taskbar is one launcher width wide.
    Layout.preferredWidth: tasks.centred
        ? Math.max(LayoutMetrics.preferredMinWidth(),
                   taskList.count * (LayoutMetrics.preferredMinLauncherWidth() + taskList.spacing) + taskList.anchors.leftMargin + 8)
        : -1
    Layout.maximumWidth: tasks.centred ? Layout.preferredWidth : Infinity
    Layout.fillHeight: !tasks.vertical ? true : Plasmoid.configuration.fill
    Layout.minimumWidth: {
        if (shouldShrinkToZero) {
            return Kirigami.Units.iconSizes.small; // For edit mode
        }
        return tasks.vertical ? 0 : LayoutMetrics.preferredMinWidth();
    }
    Layout.minimumHeight: {
        if (shouldShrinkToZero) {
            return Kirigami.Units.iconSizes.small; // For edit mode
        }
        return !tasks.vertical ? 0 : LayoutMetrics.preferredMinHeight();
    }

    function setRequestedInhibitDnd(value) {
        // This is modifying the value in the panel containment that
        // inhibits accepting drag and drop, so that we don't accidentally
        // drop the task on this panel.
        let item = this;
        while (item.parent) {
            item = item.parent;
            if (item.appletRequestsInhibitDnD !== undefined) {
                item.appletRequestsInhibitDnD = value
            }
        }
    }
    property Item dragSource: null
    property Item dragItem: null

    signal requestLayout

    function windowsHovered(winIds: var, hovered: bool): DBus.DBusPendingReply {
        if (!Plasmoid.configuration.highlightWindows) {
            return;
        }
        return DBus.SessionBus.asyncCall({service: "org.kde.KWin.HighlightWindow", path: "/org/kde/KWin/HighlightWindow", iface: "org.kde.KWin.HighlightWindow", member: "highlightWindows", arguments: [hovered ? winIds : []], signature: "(as)"});
    }

    function cancelHighlightWindows(): DBus.DBusPendingReply {
        return DBus.SessionBus.asyncCall({service: "org.kde.KWin.HighlightWindow", path: "/org/kde/KWin/HighlightWindow", iface: "org.kde.KWin.HighlightWindow", member: "highlightWindows", arguments: [[]], signature: "(as)"});
    }

    function activateWindowView(winIds: var): DBus.DBusPendingReply {
        if (!effectWatcher.registered) {
            return;
        }
        cancelHighlightWindows();
        return DBus.SessionBus.asyncCall({service: "org.kde.KWin.Effect.WindowView1", path: "/org/kde/KWin/Effect/WindowView1", iface: "org.kde.KWin.Effect.WindowView1", member: "activate", arguments: [winIds.map(s => String(s))], signature: "(as)"});
    }

    Timer {
        id: syncDelay
        interval: 100
        onTriggered: { tasksModel.syncLaunchers(); }
    }
    onDragItemChanged: {
        if (dragItem == null) {
            syncDelay.start();
            tasks.publishIconGeometries(null, tasks);
        }
    }

    function publishIconGeometries(taskItems) {
        if (TaskTools.taskManagerInstanceCount >= 2) {
            return;
        }
        for(var i = 0; i < tasksModel.count; ++i) {
            var task = taskList.itemAtIndex(i);
            if (!task.model.IsLauncher && !task.model.IsStartup) {
                tasks.tasksModel.requestPublishDelegateGeometry(tasks.tasksModel.makeModelIndex(task.index),
                    backend.globalRect(task), task);
            }

        }
    }

    function taskInLauncherList(launcher) {
        for(var i = 0; i < tasksModel.launcherList.length; i++) {
            if(tasksModel.launcherList[i].includes(launcher)) {
                return true;
            }
        }
        return false;
    }
    // Hack that prevents tasks overlapping each other sometimes. Programs that mess around with the system tray like VLC tend to cause this
    Timer {
        id: layoutDelay
        interval: 1000
        onTriggered: {
            taskList.width += 1;
            taskList.width -= 1;
        }
    }

    property Item taskThumbnail: ToolTip {  }

    property TaskManager.TasksModel tasksModel: TaskManager.TasksModel {
        id: tasksModel

        readonly property int logicalLauncherCount: {
            if (Plasmoid.configuration.separateLaunchers) {
                return launcherCount;
            }

            var startupsWithLaunchers = 0;

            for(var i = 0; i < tasksModel.count; ++i) {
                var item = taskList.itemAtIndex(i);

                if (item?.model?.IsStartup && item.model.HasLauncher) {
                    ++startupsWithLaunchers;
                }
            }
            return launcherCount + startupsWithLaunchers;
        }

        virtualDesktop: virtualDesktopInfo.currentDesktop
        screenGeometry: Plasmoid.containment.screenGeometry
        activity: activityInfo.currentActivity

        filterByVirtualDesktop: Plasmoid.configuration.showOnlyCurrentDesktop
        filterByScreen: Plasmoid.configuration.showOnlyCurrentScreen
        filterByActivity: Plasmoid.configuration.showOnlyCurrentActivity
        filterNotMinimized: Plasmoid.configuration.showOnlyMinimized

        hideActivatedLaunchers: true //tasks.iconsOnly || Plasmoid.configuration.hideLauncherOnStart
        sortMode: sortModeEnumValue(Plasmoid.configuration.sortingStrategy)
        launchInPlace: tasks.iconsOnly && Plasmoid.configuration.sortingStrategy === 1
        separateLaunchers: false
        groupMode: Plasmoid.configuration.groupPopups ? TaskManager.TasksModel.GroupApplications : TaskManager.TasksModel.GroupDisabled
        groupInline: !Plasmoid.configuration.groupPopups && !tasks.iconsOnly
        groupingWindowTasksThreshold: (Plasmoid.configuration.onlyGroupWhenFull && !tasks.iconsOnly
            ? LayoutMetrics.optimumCapacity(width, height) + 1 : -1)

        onLauncherListChanged: {
            Plasmoid.configuration.launchers = launcherList;
        }

        onGroupingAppIdBlacklistChanged: {
            Plasmoid.configuration.groupingAppIdBlacklist = groupingAppIdBlacklist;
        }

        onGroupingLauncherUrlBlacklistChanged: {
            Plasmoid.configuration.groupingLauncherUrlBlacklist = groupingLauncherUrlBlacklist;
        }

        function sortModeEnumValue(index) {
            switch (index) {
                case 0:
                    return TaskManager.TasksModel.SortDisabled;
                case 1:
                    return TaskManager.TasksModel.SortManual;
                case 2:
                    return TaskManager.TasksModel.SortAlpha;
                case 3:
                    return TaskManager.TasksModel.SortVirtualDesktop;
                case 4:
                    return TaskManager.TasksModel.SortActivity;
                default:
                    return TaskManager.TasksModel.SortDisabled;
            }
        }

        function groupModeEnumValue(index) {
            switch (index) {
                case 0:
                    return TaskManager.TasksModel.GroupDisabled;
                case 1:
                    return TaskManager.TasksModel.GroupApplications;
            }
        }

        Component.onCompleted: {
            launcherList = Plasmoid.configuration.launchers;
            groupingAppIdBlacklist = Plasmoid.configuration.groupingAppIdBlacklist;
            groupingLauncherUrlBlacklist = Plasmoid.configuration.groupingLauncherUrlBlacklist;
        }
    }

    property TaskManagerApplet.Backend backend: TaskManagerApplet.Backend {
        id: backend

        onAddLauncher: {
            tasks.addLauncher(url);
        }
    }

    DBus.DBusServiceWatcher {
        id: effectWatcher
        busType: DBus.BusType.Session
        watchedService: "org.kde.KWin.Effect.WindowView1"
    }

    property Component taskInitComponent: Component {
        Timer {
            id: timer

            interval: Kirigami.Units.longDuration
            running: true

            onTriggered: {
                tasksModel.requestPublishDelegateGeometry(parent.modelIndex(), backend.globalRect(parent), parent);
                timer.destroy();
            }
        }
    }

    Connections {
        target: Plasmoid

        function onLocationChanged() {
            if (TaskTools.taskManagerInstanceCount >= 2) {
                return;
            }
            // This is on a timer because the panel may not have
            // settled into position yet when the location prop-
            // erty updates.
            iconGeometryTimer.start();
        }
    }

    Connections {
        target: Plasmoid.containment

        function onScreenGeometryChanged() {
            iconGeometryTimer.start();
        }
    }

    Mpris.Mpris2Model {
        id: mpris2Source
    }

    Item {
        anchors.fill: parent

        // Win+T (T53) leaves the keyboard on the task buttons. The delegate
        // that has the focus opens its window itself (Task.qml, on Enter and
        // Space) and lets the arrows through, so they are moved here: the
        // arrows walk the buttons, Escape gives the keyboard back.
        Keys.onLeftPressed: (event) => {
            tasks.moveTaskButtonFocus(-1);
            event.accepted = true;
        }
        Keys.onRightPressed: (event) => {
            tasks.moveTaskButtonFocus(1);
            event.accepted = true;
        }
        Keys.onEscapePressed: (event) => {
            tasks.leaveTaskButtons();
            event.accepted = true;
        }
        // The button's own delegate opens its window on Enter and Space (Task.qml);
        // this is the same for a press the delegate did not take.
        Keys.onReturnPressed: (event) => {
            tasks.activateTaskAtIndex(taskList.currentIndex);
            event.accepted = true;
        }
        Keys.onEnterPressed: (event) => Keys.returnPressed(event)

        TaskManager.VirtualDesktopInfo {
            id: virtualDesktopInfo
        }

        TaskManager.ActivityInfo {
            id: activityInfo
            readonly property string nullUuid: "00000000-0000-0000-0000-000000000000"
        }

        Loader {
            id: pulseAudio
            active: pulseAudioUsers > 0
            source: "PulseAudio.qml"
        }

        Timer {
            id: iconGeometryTimer

            interval: 500
            repeat: false

            onTriggered: {
                tasks.publishIconGeometries(taskList.visibleChildren, tasks);
            }
        }

        Binding {
            target: Plasmoid
            property: "status"
            value: (tasksModel.anyTaskDemandsAttention && Plasmoid.configuration.unhideOnAttention
                ? PlasmaCore.Types.NeedsAttentionStatus : PlasmaCore.Types.PassiveStatus)
            restoreMode: Binding.RestoreBinding
        }

        Connections {
            target: Plasmoid.configuration

            function onLaunchersChanged() {
                tasksModel.launcherList = Plasmoid.configuration.launchers
            }
            function onGroupingAppIdBlacklistChanged() {
                tasksModel.groupingAppIdBlacklist = Plasmoid.configuration.groupingAppIdBlacklist;
            }
            function onGroupingLauncherUrlBlacklistChanged() {
                tasksModel.groupingLauncherUrlBlacklist = Plasmoid.configuration.groupingLauncherUrlBlacklist;
            }
        }

        Component {
            id: busyIndicator
            PlasmaComponents3.BusyIndicator { visible: false}
        }

        // Save drag data
        Item {
            id: dragHelper

            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction | Qt.MoveAction | Qt.LinkAction
            Drag.onDragFinished: tasks.dragSource = null;
        }

        KSvg.Svg {
            id: badgeRing
            imagePath: Qt.resolvedUrl("svgs/badge.svgz")
        }
        KSvg.FrameSvgItem {
            id: taskFrame

            visible: false;

            imagePath: "widgets/tasks";
            prefix: TaskTools.taskPrefix("normal", Plasmoid.location)
        }

        MouseHandler {
            id: mouseHandler

            anchors.fill: parent
            target: taskList
            onUrlsDropped: (urls) => {
                // If all dropped URLs point to application desktop files, we'll add a launcher for each of them.
                var createLaunchers = urls.every(function (item) {
                    return backend.isApplication(item)
                });

                if (createLaunchers) {
                    urls.forEach(function (item) {
                        addLauncher(item);
                    });
                    return;
                }

                if (!hoveredItem) {
                    return;
                }
            }
        }

        TaskList {
            id: taskList

            anchors.fill: parent
            anchors.leftMargin: 1

            orientation: {
                if(tasks.vertical) {
                    return ListView.Vertical
                }
                return ListView.Horizontal
            }

            // Is this really needed?
            // It apparently is, this somehow resets MouseArea and makes stuff actually work
            function forceMouseEvent() {
                for(var child in taskList.contentItem.children) {
                    var t = taskList.contentItem.children[child];
                    if(typeof t !== "undefined") {
                        if(t.isLauncher) {
                            t.visible = false;
                            t.visible = true;
                        }
                    }
                }
                onAnimatingChanged: {
                    if (!animating) {
                        tasks.publishIconGeometries(visibleChildren, tasks);
                    }
                }
            }

            delegate: Task {
                tasksRoot: tasks
            }
            model: tasksModel
        }
    }

    readonly property bool supportsLaunchers: true

    function hasLauncher(url) {
        return tasksModel.launcherPosition(url) != -1;
    }

    function addLauncher(url) {
        if (Plasmoid.immutability !== PlasmaCore.Types.SystemImmutable) {
            tasksModel.requestAddLauncher(url);
        }
    }

    function removeLauncher(url) {
        if (Plasmoid.immutability !== PlasmaCore.Types.SystemImmutable) {
            tasksModel.requestRemoveLauncher(url);
        }
    }

    // This is called by plasmashell in response to a Meta+number shortcut.
    function activateTaskAtIndex(index) {
        if (typeof index !== "number") {
            return;
        }

        var task = taskList.itemAtIndex(index);
        if (task) {
            task.leftTapHandler.leftClick();
        }
    }

    // Win+T (T53): the keyboard goes to the first task button. The arrows walk
    // the buttons (the list's own key navigation), Enter opens the one that has
    // the focus, Escape gives the keyboard back to the window.
    function focusTaskButtons() {
        if (taskList.count === 0) {
            return;
        }
        focusTaskButton(0);
    }

    // The keyboard goes to a button, not to the list: a delegate of our task
    // list is what knows its window (Task.qml opens it on Enter and on Space).
    function focusTaskButton(index) {
        if (taskList.count === 0) {
            return;
        }
        const clamped = Math.max(0, Math.min(taskList.count - 1, index));
        taskList.currentIndex = clamped;
        const item = taskList.itemAtIndex(clamped);
        if (item) {
            item.forceActiveFocus();
        }
    }

    function moveTaskButtonFocus(delta) {
        focusTaskButton(taskList.currentIndex < 0 ? 0 : taskList.currentIndex + delta);
    }

    // Win+T (T53): the arrows walk the buttons of the taskbar and Escape gives
    // the keyboard back, as in Windows. The delegate of the button that has the
    // focus opens its window on Enter and Space (Task.qml).
    function leaveTaskButtons() {
        taskList.currentIndex = -1;
        taskList.focus = false;
    }

    function createJumpList(rootTask, modelIndex, args = {}) {
        const initialArgs = Object.assign(args, {
            visualParent: rootTask,
            modelIndex: modelIndex,
            mpris2Source: mpris2Source,
            backend: backend,
            taskWidth: rootTask.width,
            taskHeight: rootTask.height,
            taskX: rootTask.x,
            taskY: rootTask.y
        });
        return jumpListComponent.createObject(rootTask, initialArgs);
    }

    function createContextMenu(rootTask, modelIndex, args = {}) {
        const initialArgs = Object.assign(args, {
            visualParent: rootTask,
            modelIndex,
            mpris2Source,
            backend,
        });
        return contextMenuComponent.createObject(rootTask, initialArgs);
    }

    Component.onCompleted: {
        TaskTools.taskManagerInstanceCount += 1;
        tasks.requestLayout.connect(iconGeometryTimer.restart);
        //tasks.windowsHovered.connect(backend.windowsHovered);
        //tasks.activateWindowView.connect(backend.activateWindowView);
        updateConfigureAction();
    }

    Component.onDestruction: {
        TaskTools.taskManagerInstanceCount -= 1;
    }
}
