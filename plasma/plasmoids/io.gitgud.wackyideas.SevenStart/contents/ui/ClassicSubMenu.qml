// SPDX-License-Identifier: GPL-2.0-or-later

// One cascade of the classic Start menu (ST-016, T29). Windows' classic menu
// cannot draw a submenu inside the window of its parent - a menu over the
// panel is cut off by that window (AGENTS.md, "The taskbar is fixed" and the
// XP menu's own note) - so every level is a window of its own, opened at the
// right end of the row that asks for it, and a level that is a folder opens
// the next one the same way.
//
// A level shows either the rows of a Kicker model (the programs of the
// application menu, each folder row holding its own child model) or a short
// list of static entries (the items of "Settings"), never both.
pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

PlasmaCore.Dialog {
    id: sub

    // The classic Start menu itself (ClassicStartMenu.qml): its colours, its
    // screen and its helpers to run a program and to close the whole menu.
    required property var host
    // The menu that opened this one; Left and Esc go back to it.
    property var parentMenu: null

    // Static entries: { text, icon, run } or { text, icon, call }.
    property var entries: []
    // A Kicker model of the application menu: rows are { display, decoration,
    // hasChildren } and a folder row's child model comes from modelForRow().
    property var model: null
    // The model a leaf row is started from (a child model may differ).
    property var triggerModel: null
    // Rows above the model's own (the Documents menu's "My Documents").
    property var leadingEntries: []

    property int currentIndex: -1

    // Which levels this one has opened; they are closed with it.
    property var childMenus: []

    readonly property var theme: host.theme
    readonly property int rowHeight: host.rowHeight
    readonly property int iconSize: host.iconSize
    readonly property int leadingCount: leadingEntries ? leadingEntries.length : 0
    readonly property int staticCount: entries ? entries.length : 0
    readonly property int modelCount: model ? model.count : 0
    readonly property int navCount: leadingCount + (model ? modelCount : staticCount)

    // RightEdge, with the row as the visual parent: PlasmaQuick puts the level
    // at the row's right end, turns it back to the left when there is no room
    // and keeps it on the screen, so its place needs no arithmetic here.
    // A PlasmaCore Dialog takes its size from these; fitAndPlace() sets them
    // before the window is shown, because a Wayland window is placed only
    // once, when it appears.
    width: entries.length > 0 || leadingEntries.length > 0 ? wantedWidth : fixedModelWidth
    height: wantedHeight

    location: PlasmaCore.Types.RightEdge
    flags: Qt.WindowStaysOnTopHint
    hideOnWindowDeactivate: true
    backgroundHints: PlasmaCore.Types.NoBackground
    title: "aeroshell-classic-cascade"

    // The narrowest a cascade gets and how much room an icon, the arrow and
    // the two margins take from its text. The widest label is measured once
    // per change of the entries, not inside the binding: writing a
    // TextMetrics' text from a binding is a loop.
    readonly property int minWidth: 170
    readonly property int chrome: 52
    property real widestEntry: 0
    function measure() {
        let widest = 0;
        const all = (leadingEntries || []).concat(entries || []);
        for (const entry of all) {
            metrics.text = entry.text;
            widest = Math.max(widest, metrics.advanceWidth);
        }
        widestEntry = widest;
    }
    onEntriesChanged: measure()
    onLeadingEntriesChanged: measure()
    Component.onCompleted: measure()
    readonly property int wantedWidth: Math.max(minWidth, Math.ceil(widestEntry) + chrome)

    // A model's own rows cannot be measured before a delegate has them, so
    // that kind of level keeps one width for all its entries.
    readonly property int fixedModelWidth: 220

    readonly property int wantedHeight: Math.max(1, navCount) * rowHeight + 8

    onVisibleChanged: {
        if (visible) {
            place();
            placeTimer.restart();
        } else {
            closeChildren();
        }
    }
    onWidthChanged: place()
    onHeightChanged: place()

    // Its own size from what it lists, and its place from the row that opened
    // it: done before the window shows, so the shell gets both at once.
    function fitAndPlace() {
        const wanted = entries.length > 0 || leadingEntries.length > 0 ? wantedWidth : fixedModelWidth;
        if (width !== wanted) {
            width = wanted;
        }
        if (height !== wantedHeight) {
            height = wantedHeight;
        }
        place();
    }
    // A model's rows arrive after the level is made: its height follows them.
    onWantedHeightChanged: if (visible) fitAndPlace()

    // Windows puts a cascade at the right end of its row, with its top on the
    // row's top, and turns it back to the left when the screen has no room.
    // PlasmaQuick moves a dialog itself only when it has a layout; this one
    // paints its own body, so its place is set here (as XpStartMenu does).
    function place() {
        const row = visualParent;
        if (!row || !width || !height) {
            return;
        }
        const pos = row.mapToGlobal(0, 0);
        const screenWidth = host ? host.screenWidth : 1366;
        const screenHeight = host ? host.screenHeight : 768;
        const rightEdge = pos.x + row.width;
        x = (rightEdge + width <= screenWidth) ? rightEdge : Math.max(0, pos.x - width);
        y = Math.min(Math.max(0, pos.y), Math.max(0, screenHeight - height));
    }

    function closeChildren() {
        const children = childMenus.slice();
        childMenus = [];
        for (const child of children) {
            if (child && child.closeAll) {
                child.closeAll();
            }
        }
    }

    property bool closing: false

    // This level and everything below it. The window is made anew every time
    // a row opens its cascade, so it goes away with the menu that opened it
    // rather than piling up for the session.
    function closeAll() {
        if (closing) {
            return;
        }
        closing = true;
        closeChildren();
        // The level that opened this one must not keep a window that is gone.
        if (parentMenu && parentMenu.childMenus) {
            const at = parentMenu.childMenus.indexOf(sub);
            if (at >= 0) {
                parentMenu.childMenus.splice(at, 1);
            }
        }
        visible = false;
        Qt.callLater(function() { sub.destroy(); });
    }

    // Esc and Left: back to the level that opened this one.
    function back() {
        const parent = parentMenu;
        closeAll();
        if (parent) {
            parent.requestActivate();
        }
    }

    function rowHasChildren(row) {
        if (!model || !model.modelForRow) {
            return false;
        }
        const child = model.modelForRow(row);
        return child ? child.count > 0 : false;
    }

    // Opens the level of a model row at the row's right end; a leaf starts its
    // program instead.
    function activateModelRow(row, item, takeFocus) {
        if (rowHasChildren(row)) {
            const childModel = model.modelForRow(row);
            host.createSubMenu(sub, item, { model: childModel, triggerModel: childModel }, takeFocus);
            return;
        }
        if (triggerModel) {
            triggerModel.trigger(row, "", null);
        }
        host.closeAll();
    }

    function activateStaticRow(index) {
        const entry = entries[index];
        if (!entry) {
            return;
        }
        host.closeAll();
        if (entry.run) {
            host.run(entry.run);
        } else if (entry.call) {
            host.call(entry.call);
        } else if (entry.url) {
            host.openFolder(entry.url);
        }
    }

    function activateLeadingRow(index) {
        const entry = leadingEntries[index];
        if (!entry) {
            return;
        }
        host.closeAll();
        if (entry.run) {
            host.run(entry.run);
        } else if (entry.call) {
            host.call(entry.call);
        } else if (entry.url) {
            host.openFolder(entry.url);
        }
    }

    // A row of this level, from the keyboard/pointer, by its place in the
    // navigation order: the leading rows first, then the model's or the
    // static entries'.
    function activate(index, item, takeFocus) {
        if (index < 0 || index >= navCount) {
            return;
        }
        if (index < leadingCount) {
            activateLeadingRow(index);
        } else if (model) {
            activateModelRow(index - leadingCount, item, takeFocus);
        } else {
            activateStaticRow(index - leadingCount);
        }
    }

    function hoverRow(index) {
        currentIndex = index;
        hoverTimer.row = index;
        hoverTimer.restart();
    }


    // Which of the level's rows to open a cascade from: the row's item.
    function itemAt(index) {
        if (model) {
            return modelList.itemAtIndex(index);
        }
        return staticColumn.itemAt(index);
    }

    // The last level below this one, if any: it takes the key, so the arrows
    // walk the deepest menu that is open.
    function deepestMenu() {
        let level = sub;
        while (level.childMenus && level.childMenus.length > 0) {
            level = level.childMenus[level.childMenus.length - 1];
        }
        return level;
    }

    function handleKey(event) {
        if (deepestMenu() !== sub) {
            deepestMenu().handleKey(event);
            return;
        }
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Left) {
            if (childMenus.length > 0) {
                closeChildren();
            } else {
                back();
            }
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
            if (navCount > 0) {
                currentIndex = (currentIndex + (event.key === Qt.Key_Down ? 1 : navCount - 1)) % navCount;
                if (model && modelList) {
                    modelList.positionViewAtIndex(currentIndex, ListView.Contain);
                }
            }
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Right || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (currentIndex >= 0) {
                activate(currentIndex, itemAt(currentIndex), true);
            }
            event.accepted = true;
        }
    }

    mainItem: FocusScope {
        id: body
        width: sub.width
        height: sub.height
        focus: true

        Keys.onPressed: event => sub.handleKey(event)

        // TextMetrics and the hover timer are QObjects, not items: a child of
        // the Dialog itself would be taken for its mainItem.
        TextMetrics {
            id: metrics
            font: Kirigami.Theme.defaultFont
        }
        // A window's place from the client is applied once it is on screen:
        // one nudge after the level appears puts it where place() wants it.
        Timer {
            id: placeTimer
            interval: 150
            onTriggered: sub.place()
        }
        Timer {
            id: hoverTimer
            interval: 400
            property int row: -1
            onTriggered: {
                if (row >= 0 && row < sub.navCount) {
                    sub.activate(row, null, false);
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            color: sub.theme.face
            border { width: 1; color: sub.theme.separator }
        }

        // The rows above the model's: "My Documents" in the Documents menu.
        Column {
            id: leadingColumn
            anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 4 }
            visible: sub.leadingCount > 0

            Repeater {
                model: sub.leadingEntries
                delegate: ClassicMenuRow {
                    required property var modelData
                    required property int index

                    width: leadingColumn.width
                    text: modelData.text
                    icon: modelData.icon
                    rowHeight: sub.rowHeight
                    iconSize: sub.iconSize
                    textColour: sub.theme.text
                    highlightColour: sub.theme.highlight
                    highlightTextColour: sub.theme.highlightText
                    highlighted: sub.currentIndex === index
                    onActivated: sub.activate(index, null, true)
                    onHovered: sub.hoverRow(index)
                }
            }
        }

        Column {
            id: staticColumn
            anchors { left: parent.left; right: parent.right; top: leadingColumn.visible ? leadingColumn.bottom : parent.top
                      topMargin: leadingColumn.visible ? 0 : 4 }
            visible: sub.model === null

            function itemAt(index) {
                return staticRepeater.itemAt(index);
            }

            Repeater {
                id: staticRepeater
                model: sub.entries
                delegate: ClassicMenuRow {
                    required property var modelData
                    required property int index

                    width: staticColumn.width
                    text: modelData.text
                    icon: modelData.icon
                    rowHeight: sub.rowHeight
                    iconSize: sub.iconSize
                    textColour: sub.theme.text
                    highlightColour: sub.theme.highlight
                    highlightTextColour: sub.theme.highlightText
                    highlighted: sub.currentIndex === sub.leadingCount + index
                    onActivated: sub.activate(sub.leadingCount + index, null, true)
                    onHovered: sub.hoverRow(sub.leadingCount + index)
                }
            }
        }

        ListView {
            id: modelList
            anchors { left: parent.left; right: parent.right; top: leadingColumn.visible ? leadingColumn.bottom : parent.top
                      bottom: parent.bottom; topMargin: leadingColumn.visible ? 0 : 4; bottomMargin: 4 }
            visible: sub.model !== null
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: sub.model
            // A folder row opens its own cascade from here; the pointer opens
            // it after a moment and a click at once.
            delegate: ClassicMenuRow {
                id: programRow
                required property var model
                required property int index

                width: ListView.view.width
                text: model.display
                icon: model.decoration
                arrow: model.hasChildren === true
                rowHeight: sub.rowHeight
                iconSize: sub.iconSize
                textColour: sub.theme.text
                highlightColour: sub.theme.highlight
                highlightTextColour: sub.theme.highlightText
                highlighted: sub.currentIndex === sub.leadingCount + index
                onActivated: sub.activate(sub.leadingCount + index, this, true)
                onHovered: sub.hoverRow(sub.leadingCount + index)
                onHoverOpened: if (model.hasChildren === true) sub.activate(sub.leadingCount + index, this, false)
                // T54: Windows' right click on a program of the cascade.
                onRightClicked: mouse => {
                    const pos = programRow.mapToGlobal(mouse.x, mouse.y);
                    sub.host.plasmoidItem.openProgramMenu(programRow, pos.x, pos.y, {
                        favoriteId: model.favoriteId,
                        url: model.url,
                        name: model.display,
                        icon: model.decoration,
                        launch: function() {
                            if (sub.triggerModel && sub.triggerModel.trigger) {
                                sub.triggerModel.trigger(index, "", null);
                            }
                        },
                        frequent: false
                    });
                }
            }
        }
    }
}
