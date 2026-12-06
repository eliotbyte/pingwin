// SPDX-License-Identifier: GPL-2.0-or-later

// A place of the Start menu shown "as a menu" (ST-018, T30): the contents of
// its folder, a cascade of a window per level, as Windows' own Start menus open
// a folder. Folders open the next level (a click or, as in Windows, a moment of
// hovering), a file is started with the program the system has for it.
//
// It is a window of its own for the reason the classic menu's cascades are
// (ClassicSubMenu.qml): a submenu drawn inside the Start menu's window is cut
// off by that window. This one is shared by every layout - the two columns of
// XP and 7, the strip of 10, the row of 11 and the classic column - so it takes
// its colours from whoever opens it (`theme`) and puts itself at the right end
// of the row that did (`visualParent`).
//
// The Start menu that opened the first level is `owner`: the chain goes with
// it, and while a level is open the owner must not take the click that
// activates the level for a click outside itself (see Component.onCompleted).
pragma ComponentBehavior: Bound

import QtQuick

import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import io.gitgud.wackyideas.desktopcontainment.folder as Folder

PlasmaCore.Dialog {
    id: cascade

    // The folder this level lists.
    property string folderUrl: ""
    // The Start menu of the chain (see topOwner()).
    property var owner: null
    // The level that opened this one; the chain below it is closed with it.
    property var parentMenu: null
    // The row this level is put beside. It is not the dialog's visualParent: a
    // dialog with one is placed by PlasmaQuick itself, and its answer put the
    // level over the menu's own list instead of at the row's right end
    // (checked on the stand).
    property var anchorItem: null

    // The colours of the menu that opened this level: {background, text,
    // separator, highlight, highlightText}. XP, 7 and the classic column hand
    // over their own set, 10 and 11 the menu's own dark or light one.
    property var theme: ({
        background: Kirigami.Theme.backgroundColor,
        text: Kirigami.Theme.textColor,
        separator: Kirigami.Theme.disabledTextColor,
        highlight: Kirigami.Theme.highlightColor,
        highlightText: Kirigami.Theme.highlightedTextColor
    })

    property int rowHeight: 26
    property int iconSize: 16
    property int currentIndex: -1
    // The levels this one has opened; they are closed with it.
    property var childMenus: []
    // The component the levels below this one are made from (openChild()).
    property var levelComponent: null

    readonly property int frameMargin: 3
    // A folder's own rows cannot be measured before a delegate has them (the
    // roles have no numbers in QML), so one width serves every level, as the
    // classic menu's cascade does.
    readonly property int levelWidth: 220

    // A folder is listed asynchronously and QAbstractItemModel has no "count"
    // property to bind to: the rows are counted into this one, which the
    // window's size and the "empty folder" line are bound to (refreshCount()).
    property int rowCount: 0

    width: levelWidth
    height: Math.min(Math.max(1, rowCount) * rowHeight + 2 * frameMargin,
                     Math.max(120, screenHeight - 40))

    // RightEdge, with the row as the visual parent: PlasmaQuick puts the level
    // at the row's right end, turns it back to the left when there is no room
    // and keeps it on the screen, as the classic menu's cascades are put
    // (ClassicSubMenu.qml). Arithmetic here fought with that and lost.
    location: PlasmaCore.Types.RightEdge
    flags: Qt.WindowStaysOnTopHint
    backgroundHints: PlasmaCore.Types.NoBackground
    // A click on a row must reach it: a level that hid itself as the click
    // activated it would start nothing. The level above keeps itself up while
    // this one is open instead (openChild), and the chain goes with the Start
    // menu.
    hideOnWindowDeactivate: false
    title: "aeroshell-start-places"

    readonly property real screenWidth: Screen.width
    readonly property real screenHeight: Screen.height

    function refreshCount() {
        rowCount = folderModel ? folderModel.rowCount() : 0;
    }

    // The window is shown only once the folder is listed: a Wayland window
    // keeps the size it appeared with, and a folder is listed a moment after
    // the window would have appeared (with one row's height, or none). The
    // listing is in when the model is Ready or has given up.
    property bool shown: false
    function revealIfListed() {
        if (shown) {
            return;
        }
        if (folderModel.status === Folder.FolderModel.Ready
                || folderModel.status === Folder.FolderModel.Canceled) {
            refreshCount();
            shown = true;
            // The Start menu must not take the level's appearance for a click
            // outside itself: the level takes the keyboard when it shows.
            const startMenu = topOwner();
            if (startMenu && "hideOnWindowDeactivate" in startMenu) {
                startMenu.hideOnWindowDeactivate = false;
            }
            place();
            visible = true;
        }
    }

    Component.onCompleted: {
        refreshCount();
        // Not shown from here: the level is opened with its anchor row, its
        // colours and its row height set on it, and a window that is already on
        // screen keeps the place it appeared with (Wayland takes a client's
        // move as a hint). The opener calls revealIfListed().
        if (owner && "hideOnWindowDeactivate" in owner) {
            // The Start menu stays up while its cascade is open, as Windows'
            // menu does; a click outside both closes the chain below.
            owner.hideOnWindowDeactivate = false;
        }
    }

    onVisibleChanged: {
        if (visible) {
            place();
            placeTimer.restart();
        } else {
            closeChildren();
        }
    }
    onHeightChanged: place()

    // Windows puts a cascade at the right end of its row, with its top on the
    // row's top, and turns it back to the left when the screen has no room -
    // the place the classic menu's cascades take (ClassicSubMenu.place()).
    function place() {
        const row = anchorItem;
        if (!row || !width || !height) {
            return;
        }
        const pos = row.mapToGlobal(0, 0);
        const rightEdge = pos.x + row.width;
        x = (rightEdge + width <= screenWidth) ? rightEdge : Math.max(0, pos.x - width);
        y = Math.min(Math.max(0, pos.y), Math.max(0, screenHeight - height));
    }

    function closeChildren() {
        const children = childMenus.slice();
        childMenus = [];
        for (const child of children) {
            if (child && child.closeChain) {
                child.closeChain();
            }
        }
        // Nothing of this level's is open any more: it hides again as a click
        // outside it activates the level above.
        hideOnWindowDeactivate = false;
    }

    property bool closing: false

    // This level and everything below it, and the Start menu that opened the
    // chain: a place's menu is not a menu of its own, it belongs to the Start
    // menu it came out of.
    function closeChain() {
        if (closing) {
            return;
        }
        closing = true;
        closeChildren();
        if (parentMenu && parentMenu.childMenus) {
            const at = parentMenu.childMenus.indexOf(cascade);
            if (at >= 0) {
                parentMenu.childMenus.splice(at, 1);
            }
        }
        visible = false;
        Qt.callLater(function() {
            cascade.destroy();
        });
    }

    // The whole chain and the Start menu it came from: a file was started or
    // the pointer went away from all of it.
    function closeAll() {
        const startMenu = topOwner();
        const parent = parentMenu;
        closeChain();
        if (!parent && startMenu && "hideOnWindowDeactivate" in startMenu) {
            startMenu.hideOnWindowDeactivate = true;
        }
        if (parent) {
            parent.closeAll();
        } else if (startMenu && "visible" in startMenu) {
            startMenu.visible = false;
        }
    }

    // The Start menu of the chain: the owner of a level is either that menu or
    // another level.
    function topOwner() {
        let top = owner;
        while (top && top.parentMenu) {
            top = top.owner;
        }
        return top;
    }

    // A row of this level: a folder opens the next one beside it, a file is
    // started with the program the system has for it and the menu goes.
    function activateRow(index, rowItem, isDir, url) {
        if (isDir) {
            openChild(rowItem, url);
            return;
        }
        folderModel.run(index);
        closeAll();
    }

    function openChild(rowItem, url) {
        if (!url) {
            return;
        }
        closeChildren();
        // A file cannot name itself in a Component ("PlacesMenu is instantiated
        // recursively"); the next level is made from the file at run time.
        if (!levelComponent) {
            levelComponent = Qt.createComponent(Qt.resolvedUrl("PlacesMenu.qml"));
        }
        const level = levelComponent.createObject(cascade);
        level.folderUrl = String(url);
        level.theme = cascade.theme;
        level.rowHeight = cascade.rowHeight;
        level.iconSize = cascade.iconSize;
        level.owner = cascade.owner;
        level.parentMenu = cascade;
        level.anchorItem = rowItem;
        // This level stays up while its own child is used: a click on that
        // child's row would otherwise be a click outside this one.
        hideOnWindowDeactivate = false;
        childMenus.push(level);
        // The level shows itself when its folder is listed (revealIfListed()).
        level.revealIfListed();
        return level;
    }

    function rowItemAt(index) {
        return rowList.itemAtIndex(index);
    }

    // The keys arrive from the Start menu, which keeps the keyboard (a cascade
    // that took it would close the menu that opened it on Wayland).
    function handleKey(event) {
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Left) {
            if (childMenus.length > 0) {
                closeChildren();
            } else {
                closeAll();
            }
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
            const rows = cascade.rowCount;
            if (rows > 0) {
                currentIndex = (currentIndex + (event.key === Qt.Key_Down ? 1 : rows - 1)) % rows;
                rowList.positionViewAtIndex(currentIndex, ListView.Contain);
            }
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Right || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            const item = rowItemAt(currentIndex);
            if (item) {
                activateRow(currentIndex, item, item.isFolder, item.itemUrl);
            }
            event.accepted = true;
        }
    }

    mainItem: Item {
        id: body
        width: cascade.width
        height: cascade.height

        // A Dialog's default property is its mainItem: a model declared beside
        // it is taken for an item and the dialog does not load (AGENTS.md).
        Folder.FolderModel {
            id: folderModel
            url: cascade.folderUrl
        }

        // The Start menu that opened the chain closes it: it may be closed by
        // the user's click on the desktop, by Esc in it, or by a place opened
        // another way, and a cascade that outlived it would float over the
        // desktop.
        Connections {
            target: cascade.owner
            enabled: cascade.parentMenu === null && cascade.owner !== null
            function onVisibleChanged() {
                if (!cascade.owner.visible) {
                    cascade.closeChain();
                }
            }
        }


        Connections {
            target: folderModel
            function onRowsInserted() { cascade.refreshCount(); }
            function onRowsRemoved() { cascade.refreshCount(); }
            function onModelReset() { cascade.refreshCount(); }
            function onUrlChanged() { Qt.callLater(cascade.refreshCount); }
            function onStatusChanged() { cascade.revealIfListed(); }
        }

        // A level whose folder never reports a status (a listing that fails
        // before it starts) would stay invisible: this shows it anyway.
        Timer {
            interval: 700
            running: true
            onTriggered: cascade.revealIfListed()
        }
        Timer {
            id: placeTimer
            interval: 150
            onTriggered: cascade.place()
        }
        // A folder opens its level after a moment of hovering, as a row of
        // Windows' menus does.
        Timer {
            id: hoverTimer
            interval: 400
            property int row: -1
            onTriggered: {
                const item = cascade.rowItemAt(hoverTimer.row);
                if (item && item.isFolder) {
                    cascade.openChild(item, item.itemUrl);
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            color: cascade.theme.background
            border { width: 1; color: cascade.theme.separator }
        }

        ListView {
            id: rowList
            anchors { fill: parent; margins: cascade.frameMargin }
            clip: true
            model: folderModel
            boundsBehavior: Flickable.StopAtBounds

            delegate: Item {
                id: row
                required property int index
                required property var model

                // Read here, where the model's roles have their names: the
                // enum of FolderModel's roles is not in QML.
                readonly property bool isFolder: row.model.isDir
                readonly property string name: row.model.display
                readonly property string itemUrl: row.model.url

                width: rowList.width
                height: cascade.rowHeight

                Rectangle {
                    anchors.fill: parent
                    color: rowMouse.containsMouse || cascade.currentIndex === row.index
                           ? cascade.theme.highlight : "transparent"
                }
                Kirigami.Icon {
                    id: rowIcon
                    x: Kirigami.Units.smallSpacing
                    anchors.verticalCenter: parent.verticalCenter
                    width: cascade.iconSize
                    height: cascade.iconSize
                    source: row.model.decoration
                }
                Text {
                    anchors {
                        left: rowIcon.right; leftMargin: Kirigami.Units.smallSpacing
                        right: arrow.left; rightMargin: Kirigami.Units.smallSpacing
                        verticalCenter: parent.verticalCenter
                    }
                    text: row.name
                    elide: Text.ElideMiddle
                    color: rowMouse.containsMouse || cascade.currentIndex === row.index
                           ? cascade.theme.highlightText : cascade.theme.text
                    font: Kirigami.Theme.defaultFont
                }
                Text {
                    id: arrow
                    anchors { right: parent.right; rightMargin: Kirigami.Units.smallSpacing; verticalCenter: parent.verticalCenter }
                    text: "▸"
                    visible: row.isFolder
                    color: cascade.theme.text
                    font: Kirigami.Theme.defaultFont
                }
                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: {
                        cascade.currentIndex = row.index;
                        hoverTimer.row = row.index;
                        hoverTimer.restart();
                    }
                    onExited: hoverTimer.stop()
                    onClicked: cascade.activateRow(row.index, row, row.isFolder, row.itemUrl)
                }
            }
        }

        // An empty folder says so rather than showing an empty window.
        Text {
            anchors.centerIn: parent
            visible: cascade.rowCount === 0
            text: i18n("This folder is empty.")
            color: cascade.theme.text
            opacity: 0.6
            font: Kirigami.Theme.defaultFont
        }
    }
}
