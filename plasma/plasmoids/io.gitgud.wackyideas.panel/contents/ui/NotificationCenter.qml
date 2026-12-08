// SPDX-License-Identifier: GPL-2.0-or-later

// The notification centre (NOTIF-003, T56). Windows 10 (Win+A) shows one tall
// flyout at the screen's right edge: the notifications of the session above the
// tiles of the quick actions, "Развернуть"/"Свернуть" for the rest of them.
// Windows 11 (Win+N) shows the calendar with the notifications under it and
// "Очистить все" over them.
//
// The notifications are the notification server's own list - the model
// Plasma's notification applet shows, grouped by program as Windows groups
// them - so what is read here is read everywhere (org.kde.notificationmanager,
// T56).
pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.notificationmanager as NotificationManager
import org.kde.plasma.workspace.dbus as DBus
import org.aeroshell.style

PlasmaCore.Dialog {
    id: centre

    required property var plasmoidItem

    readonly property bool ten: Style.family === "10"
    readonly property bool eleven: Style.family === "11"

    readonly property int windowWidth: 360
    readonly property int windowGap: 12
    readonly property int sideMargin: 12
    readonly property int tileHeight: 64

    // 10's centre is the acrylic of its Start menu, like the taskbar it grows
    // out of; 11's flyout is its own light card.
    readonly property color windowColor: ten ? Style.colours["start.background"]
                                             : Style.colours["start.eleven.window"]
    readonly property color borderColor: ten ? Style.colours["start.flyoutBorder"]
                                             : Style.colours["start.eleven.border"]
    readonly property color cardColor: ten ? Style.colours["start.flyout"]
                                           : Style.colours["start.eleven.card"]
    readonly property color faceColor: ten ? Style.colours["start.rowSelected"]
                                           : Style.colours["start.eleven.card"]
    readonly property color textColor: ten ? Style.colours["start.text"]
                                           : Style.colours["start.eleven.text"]
    readonly property color mutedColor: ten ? Style.colours["start.muted"]
                                            : Style.colours["start.eleven.muted"]
    readonly property color hoverColor: ten ? Style.colours["start.hover"]
                                            : Style.colours["start.eleven.hover"]
    readonly property color accentColor: ten ? Style.colours["start.tile"]
                                             : Style.colours["start.eleven.accent"]

    // Windows 10's "Развернуть" shows the rest of the quick actions under the
    // six of them; 11 has no such word.
    property bool tilesExpanded: false

    // The list's timers stop while the flyout is closed.
    readonly property bool hidden_: !visible

    location: PlasmaCore.Types.Floating
    flags: Qt.WindowStaysOnTopHint
    hideOnWindowDeactivate: true
    appletInterface: plasmoidItem
    backgroundHints: PlasmaCore.Types.NoBackground
    title: "aeroshell-notification-center"
    width: windowWidth

    // The panel's one QuickSettingsBackends (main.qml).
    required property var shell

    function place() {
        if (!plasmoidItem) {
            return;
        }
        const screen = plasmoidItem.Screen ? plasmoidItem.Screen : null;
        const scrW = screen ? screen.width : 1366;
        const scrH = screen ? screen.height : 768;
        const thickness = plasmoidItem.height;
        // Windows 10's panel is flush with the right edge of the screen and its
        // action centre with it; 11's flyout keeps a gap, as its taskbar.
        x = ten ? Math.round(scrW - width) : Math.round(scrW - width - windowGap);
        // Windows 10's centre runs from the screen's top edge down to the
        // taskbar; 11's flyout sits above the clock with a 12 px gap.
        y = ten ? 0 : Math.round(scrH - thickness - windowGap - height);
    }

    function toggle() {
        visible = !visible;
    }

    // A notification of the session goes by the server's own call, the one
    // every program's "close this notification" makes: the model's expire()
    // keeps it in the history, CloseNotification takes it out.
    function closeNotification(id) {
        if (!id) {
            return;
        }
        DBus.SessionBus.asyncCall({
            service: "org.freedesktop.Notifications",
            path: "/org/freedesktop/Notifications",
            iface: "org.freedesktop.Notifications",
            member: "CloseNotification",
            arguments: [id],
            signature: "(u)"
        });
    }

    // "Очистить все" (NOTIF-003): the whole list goes, as Windows' button does.
    // The ids are collected first: closing one shifts the rows under it.
    function clearAll() {
        const ids = [];
        for (let row = 0; row < history.rowCount(); ++row) {
            const id = history.data(history.index(row, 0), NotificationManager.Notifications.IdRole);
            if (id > 0 && ids.indexOf(id) < 0) {
                ids.push(id);
            }
        }
        for (let i = 0; i < ids.length; ++i) {
            closeNotification(ids[i]);
        }
    }

    onVisibleChanged: {
        if (visible) {
            // A window that is looked at has read what it shows, as Plasma's
            // own notification applet does when it opens.
            history.lastRead = undefined;
            shell.refresh();
            place();
            requestActivate();
        }
    }
    onHeightChanged: place()

    mainItem: Item {
        id: body

        // 10's centre is the dark acrylic of its Start menu in both of its
        // modes, so what it draws follows the window and not the session's
        // colour scheme: on a light session the scheme's icons would be dark
        // on this dark background. Coloured icons (a program's own) stay as
        // they are; symbolic ones are drawn in the centre's text colour.
        Kirigami.Theme.inherit: false
        Kirigami.Theme.colorSet: Kirigami.Theme.Window
        Kirigami.Theme.textColor: centre.textColor
        Kirigami.Theme.backgroundColor: centre.windowColor
        Kirigami.Theme.highlightColor: centre.accentColor

        focus: true
        Keys.onEscapePressed: centre.visible = false

        // The models live inside the mainItem: a PlasmaCore.Dialog's default
        // property takes only items.
        NotificationManager.Notifications {
            id: history
            showExpired: true
            showDismissed: true
            showAddedDuringInhibition: true
            ignoreBlacklistDuringInhibition: true
            sortMode: NotificationManager.Notifications.SortByDate
            groupMode: NotificationManager.Notifications.GroupApplicationsFlat
            groupLimit: 3
            expandUnread: false
        }

        implicitWidth: centre.windowWidth
        implicitHeight: centre.ten ? Math.max(320, (plasmoidItem ? plasmoidItem.Screen.height : 768)
                                             - (plasmoidItem ? plasmoidItem.height : 40))
                                   : Math.min(680, content.implicitHeight + 16)

        Rectangle {
            anchors.fill: parent
            color: centre.windowColor
            border.width: centre.eleven ? 1 : 0
            border.color: centre.borderColor
            radius: centre.eleven ? 8 : 0
        }

        Column {
            id: content
            anchors.fill: parent
            anchors.margins: centre.ten ? 0 : 1
            topPadding: 8
            bottomPadding: 8
            spacing: 4

            // 11: the calendar at the top (NOTIF-003).
            CalendarMonth {
                id: calendar
                visible: centre.eleven
                width: content.width - 2 * centre.sideMargin
                x: centre.sideMargin
                textColor: centre.textColor
                mutedColor: centre.mutedColor
                accentColor: centre.accentColor
                hoverColor: centre.hoverColor
            }

            Rectangle {
                visible: centre.eleven
                width: content.width - 2 * centre.sideMargin
                x: centre.sideMargin
                height: visible ? 1 : 0
                color: centre.borderColor
            }

            // The heading, "Очистить все" and the list.
            Item {
                id: heading
                width: content.width - 2 * centre.sideMargin
                x: centre.sideMargin
                height: 32

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: i18n("Уведомления")
                    color: centre.textColor
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: history.count > 0
                    text: i18n("Очистить все")
                    color: clearAllMouse.containsMouse ? centre.accentColor : centre.mutedColor
                    font.pixelSize: 11
                    MouseArea {
                        id: clearAllMouse
                        anchors.fill: parent
                        anchors.margins: -6
                        hoverEnabled: true
                        onClicked: centre.clearAll()
                    }
                }
            }

            Item {
                id: listArea
                x: centre.sideMargin
                width: content.width - 2 * centre.sideMargin
                // 11 shows a few of them over the calendar; 10 gives them
                // every pixel its quick actions do not need, which is what
                // pushes the tiles down to the bottom as Windows 10 has them.
                height: centre.ten
                        ? Math.max(60, content.height - 2 * 8 - heading.height - 3 * 4
                                   - quickActions.desiredHeight - expandRow.height)
                        : Math.min(notificationList.contentHeight, 360)

                ListView {
                    id: notificationList
                    anchors.fill: parent
                    clip: true
                    spacing: 4
                    boundsBehavior: Flickable.StopAtBounds
                    model: history

                // A notification's actions and its reply arrive a moment
                // after its row: `readyTick` is read by the bindings that use
                // them, so they are worked out again when the row is complete
                // (`model.role` alone does not follow that).
                delegate: Loader {
                    id: rowLoader
                    required property var model
                    required property int index
                    // A notification's fields - its actions and its reply above
                    // all - fill in a moment after its row appears, and
                    // `model.role` read in a binding does not follow that: the
                    // revision counts every filling and `field()` reads through
                    // it, so the card is built again when the row is complete.
                    property int revision: 0
                    width: notificationList.width
                    sourceComponent: model.isGroup ? groupRow : notificationRow

                    function field(name) {
                        const tick = revision;
                        return model[name];
                    }

                    // Every half second the row is read again: a notification
                    // that starts a job or gains an action fills its roles in
                    // after the row exists, and the model is a plain JS object
                    // here, whose signals a Connections cannot follow.
                    Timer {
                        interval: 500
                        running: true
                        repeat: true
                        onTriggered: if (!centre.hidden_) { rowLoader.revision++ }
                    }

                    // The program's own row: its icon, its name; a click folds
                    // its notifications.
                    Component {
                        id: groupRow
                        Item {
                            width: rowLoader.width
                            height: 32

                            readonly property bool expanded: rowLoader.model.isGroupExpanded === true

                            Kirigami.Icon {
                                id: groupIcon
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: 16
                                source: rowLoader.model.applicationIconName.length > 0
                                        ? rowLoader.model.applicationIconName : rowLoader.model.iconName
                                color: centre.mutedColor
                                visible: rowLoader.model.applicationIconName.length > 0
                                         || rowLoader.model.iconName.length > 0
                            }
                            Text {
                                anchors.left: groupIcon.visible ? groupIcon.right : parent.left
                                anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: rowLoader.model.applicationName
                                color: centre.mutedColor
                                font.pixelSize: 10
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: parent.expanded ? "\u2304" : "\u203a"
                                color: centre.mutedColor
                                font.pixelSize: 14
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: history.setData(history.index(rowLoader.index, 0),
                                                           !rowLoader.model.isGroupExpanded,
                                                           NotificationManager.Notifications.IsGroupExpandedRole)
                            }
                        }
                    }

                    Component {
                        id: notificationRow
                        NotificationCard {
                            width: rowLoader.width
                            applicationName: rowLoader.field("applicationName") || ""
                            applicationIconName: rowLoader.field("applicationIconName") || ""
                            iconName: rowLoader.field("iconName") || ""
                            summary: rowLoader.field("summary") || ""
                            body: rowLoader.field("body") || ""
                            image: rowLoader.field("image") || ""
                            time: rowLoader.field("created")
                                  ? Qt.formatTime(rowLoader.field("created"), "HH:mm") : ""
                            // NOTIF-002's up to three buttons: Windows' order
                            // puts the default action ("Открыть") first.
                            actions: {
                                const items = [];
                                if (rowLoader.field("hasDefaultAction") === true) {
                                    items.push({
                                        name: "default",
                                        label: rowLoader.field("defaultActionLabel")
                                               ? rowLoader.field("defaultActionLabel") : i18n("Открыть")
                                    });
                                }
                                const names = rowLoader.field("actionNames") || [];
                                const labels = rowLoader.field("actionLabels") || [];
                                for (let i = 0; i < names.length && items.length < 3; ++i) {
                                    items.push({ name: names[i], label: labels[i] });
                                }
                                return items;
                            }
                            hasReply: rowLoader.field("hasReplyAction") === true
                            replyPlaceholderText: rowLoader.field("replyPlaceholderText") || ""
                            cardColor: centre.faceColor
                            textColor: centre.textColor
                            mutedColor: centre.mutedColor
                            hoverColor: centre.hoverColor
                            accentColor: centre.accentColor
                            borderColor: centre.eleven ? centre.borderColor : "transparent"
                            onDismissed: centre.closeNotification(rowLoader.field("notificationId"))
                            onActivated: history.invokeDefaultAction(history.index(rowLoader.index, 0))
                            onActionInvoked: actionName => {
                                if (actionName === "default") {
                                    history.invokeDefaultAction(history.index(rowLoader.index, 0));
                                } else {
                                    history.invokeAction(history.index(rowLoader.index, 0), actionName);
                                }
                            }
                            onReplied: text => history.reply(history.index(rowLoader.index, 0), text)
                        }
                    }
                }

                // Nothing to show is said in the room the list would take.
                Text {
                    anchors.top: parent.top
                    anchors.topMargin: 32
                    width: parent.width
                    visible: history.count === 0
                    horizontalAlignment: Text.AlignHCenter
                    text: i18n("Нет новых уведомлений")
                    color: centre.mutedColor
                    font.pixelSize: 11
                }
                }
            }

            Item { width: 1; height: centre.ten ? 4 : 0 }

            // 10: the quick actions under the notifications (QS-001) and the
            // word that shows the rest of them.
            QuickActions {
                id: quickActions
                visible: centre.ten
                width: content.width - 2 * centre.sideMargin
                x: centre.sideMargin
                height: visible ? desiredHeight : 0
                backends: shell
                ten: true
                expanded: centre.tilesExpanded
                tileHeight: centre.tileHeight
                tileColumns: 3
                faceColor: centre.cardColor
                faceCheckedColor: centre.accentColor
                textColor: centre.textColor
                mutedColor: centre.mutedColor
            }

            Item {
                id: expandRow
                visible: centre.ten
                width: content.width
                height: visible ? 28 : 0

                Text {
                    anchors.centerIn: parent
                    text: centre.tilesExpanded ? i18n("Свернуть") : i18n("Развернуть")
                    color: expandMouse.containsMouse ? centre.accentColor : centre.textColor
                    font.pixelSize: 11
                    MouseArea {
                        id: expandMouse
                        anchors.fill: parent
                        anchors.margins: -6
                        hoverEnabled: true
                        onClicked: centre.tilesExpanded = !centre.tilesExpanded
                    }
                }
            }
        }
    }
}
