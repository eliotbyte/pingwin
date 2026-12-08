/*
    SPDX-FileCopyrightText: 2026 eliotbyte <eliotbyte@proton.me>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import Qt.labs.folderlistmodel

import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kirigami as Kirigami

import org.aeroshell.style

// The desktop's own icons (T52): "Recycle Bin" and "This PC", on every style,
// in the top left corner of the icon grid, one per cell down the first column,
// as Windows puts them. They are not files: the FolderView grid is shifted
// down by their cells, so the files of the desktop start under them, and the
// two are drawn here - their own pictures per style, their own menu, their own
// double click.
Item {
    id: desktopIcons

    /// The desktop's FolderView: its cells size the icons and its grid is the
    /// one they take the first cells of.
    property Item view
    /// The desktop's FolderViewLayer: the path of the desktop folder and the
    /// "Show desktop icons" switch.
    property var folderLayer
    /// The desktop itself, not a folder popup on a panel.
    property bool allowed: true

    /// Windows' "Show desktop icons" hides these two with the file icons.
    readonly property bool areaVisible: Plasmoid.configuration.showDesktopIcons
    readonly property bool trashShown: Plasmoid.configuration.showTrashIcon
    readonly property bool computerShown: Plasmoid.configuration.showComputerIcon
    readonly property int shownCount: (trashShown ? 1 : 0) + (computerShown ? 1 : 0)
    readonly property bool active: allowed && areaVisible && shownCount > 0 && view !== null

    readonly property real cellWidth: view ? view.cellWidth : 0
    readonly property real cellHeight: view ? view.cellHeight : 0
    readonly property int iconSize: view ? view.iconSize : 48

    /// How far down the file icons must start: the cells these two take.
    readonly property real reservedHeight: (active && cellHeight > 0) ? shownCount * cellHeight : 0

    visible: active

    readonly property string family: Style.family

    // Windows' own names per style (glossary.md).
    readonly property string trashName: i18nc("@title Name of the Recycle Bin icon on the desktop", "Recycle Bin")
    readonly property string computerName: family === "xp" ? i18nc("@title XP's name for the computer icon on the desktop", "My Computer")
                                                          : family === "7" ? i18nc("@title 7's name for the computer icon on the desktop", "Computer")
                                                                            : i18nc("@title 10's and 11's name for the computer icon on the desktop", "This PC")

    // ---------- where the Recycle Bin's contents are

    property string homePath: ""

    property string trashPath: homePath === "" ? "" : "file://" + homePath + "/.local/share/Trash/files"

    FolderListModel {
        id: trashModel

        folder: desktopIcons.trashPath
        showDirs: true
        showFiles: true
        showHidden: true
    }

    readonly property bool trashEmpty: trashModel.count === 0

    Plasma5Support.DataSource {
        id: executable

        engine: "executable"
        connectedSources: []

        onNewData: (sourceName, data) => {
            if (sourceName === "printf %s \"$HOME\"") {
                desktopIcons.homePath = String(data["stdout"]).trim();
            } else if (sourceName.indexOf("du -sk") >= 0 && propertiesWindow.item) {
                propertiesWindow.item.details = i18nc("@info Size of the Recycle Bin's contents", "Size: %1", String(data["stdout"]).split("\t")[0].trim() + " KB");
            } else if (sourceName.indexOf("command -v kinfocenter") >= 0) {
                desktopIcons.manageAvailable = String(data["stdout"]).trim() === "yes";
            } else if (sourceName.indexOf("uname -sr") >= 0 && propertiesWindow.item) {
                const lines = String(data["stdout"]).split("\n");
                propertiesWindow.item.details = i18nc("@info System of the computer", "System: %1", lines[0]);
                if (lines.length > 1 && lines[1] !== "") {
                    propertiesWindow.item.details += "\n" + i18nc("@info Processor of the computer", "Processor: %1", lines[1]);
                }
                if (lines.length > 2 && lines[2] !== "") {
                    propertiesWindow.item.details += "\n" + i18nc("@info Memory of the computer", "Memory: %1", lines[2]);
                }
            }
            disconnectSource(sourceName);
        }

        function exec(command) {
            if (command) {
                connectSource(command);
            }
        }
    }

    // ---------- the icons

    Column {
        id: column

        anchors.top: parent.top
        anchors.left: parent.left

        width: desktopIcons.cellWidth > 0 ? desktopIcons.cellWidth : Kirigami.Units.iconSizes.huge * 2

        DesktopIcon {
            id: trashIcon

            visible: desktopIcons.trashShown
            width: column.width
            height: desktopIcons.cellHeight

            iconName: desktopIcons.trashEmpty ? "user-trash" : "user-trash-full"
            text: desktopIcons.trashName
            iconSize: desktopIcons.iconSize
            textShadow: Plasmoid.configuration.textShadows

            onActivated: desktopIcons.openTrash()
            onContextMenuRequested: position => desktopIcons.showMenu("trash", position)
            onClicked: desktopIcons.select(trashIcon)
        }

        DesktopIcon {
            id: computerIcon

            visible: desktopIcons.computerShown
            width: column.width
            height: desktopIcons.cellHeight

            iconName: "computer"
            text: desktopIcons.computerName
            iconSize: desktopIcons.iconSize
            textShadow: Plasmoid.configuration.textShadows

            onActivated: desktopIcons.openComputer()
            onContextMenuRequested: position => desktopIcons.showMenu("computer", position)
            onClicked: desktopIcons.select(computerIcon)
        }
    }

    // The strip above the file icons is still the empty desktop: its right
    // click must open the desktop's own menu (T06), not nothing.
    MouseArea {
        id: emptyStrip

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.rightMargin: desktopIcons.cellWidth
        height: desktopIcons.reservedHeight
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        z: -1

        onPressed: mouseEvent => {
            desktopIcons.clearSelection();
        }

        onReleased: mouseEvent => {
            if (mouseEvent.button === Qt.RightButton && desktopIcons.view) {
                desktopIcons.view.showDesktopMenu(emptyStrip.mapToItem(desktopIcons.view, mouseEvent.x, mouseEvent.y));
            }
        }
    }

    // A click on the empty desktop (or another icon) takes the selection away
    // from these, as it does in Windows.
    Connections {
        target: desktopIcons.view
        ignoreUnknownSignals: true

        function onPressed() {
            desktopIcons.clearSelection();
        }
    }

    function clearSelection() {
        trashIcon.selected = false;
        computerIcon.selected = false;
    }

    function select(item) {
        trashIcon.selected = item === trashIcon;
        computerIcon.selected = item === computerIcon;
    }

    // ---------- what the icons do

    function openTrash() {
        executable.exec("dolphin trash:/");
    }

    /// Windows' "This PC" shows the computer's drives. Dolphin has no such
    /// page - its "Devices" place is a panel entry, not a URL, and Plasma 6.8
    /// has no computer:/ or system:/ KIO - so the closest place it does have
    /// is remote:/ (the network places), as the task allows.
    function openComputer() {
        executable.exec("dolphin remote:/");
    }

    function emptyTrash() {
        // Emptying the bin means deleting what is in it: the home bin's files
        // and the .trashinfo that names them (Windows' confirmation dialog is
        // not here - see the report of T52).
        executable.exec("sh -c 'find \"$HOME/.local/share/Trash/files\" -mindepth 1 -maxdepth 1 -exec rm -rf {} + ; "
                        + "find \"$HOME/.local/share/Trash/info\" -mindepth 1 -maxdepth 1 -delete'");
    }

    // ---------- the menu

    DesktopIconMenu {
        id: contextMenu

        manageAvailable: desktopIcons.manageAvailable

        onOpenRequested: {
            if (contextMenu.kind === "trash") {
                desktopIcons.openTrash();
            } else {
                desktopIcons.openComputer();
            }
        }
        onEmptyTrashRequested: desktopIcons.emptyTrash()
        onManageRequested: executable.exec("kinfocenter")
        onPropertiesRequested: desktopIcons.showProperties(contextMenu.kind)
    }

    /// Whether the system has a window behind "Manage" of the computer's menu:
    /// Computer Management's closest cousin here is the system information
    /// window, and only if it is installed.
    property bool manageAvailable: false

    Component.onCompleted: {
        executable.exec("printf %s \"$HOME\"");
        executable.exec("sh -c 'command -v kinfocenter >/dev/null 2>&1 && printf yes'");
    }

    function showMenu(kind, position) {
        contextMenu.kind = kind;
        contextMenu.trashEmpty = desktopIcons.trashEmpty;
        contextMenu.build();
        contextMenu.popup(Qt.point(position.x, position.y + 10));
    }

    // ---------- "Properties"

    property Component propertiesComponent: DesktopIconProperties {}

    Loader {
        id: propertiesWindow

        property string kind: "trash"
    }

    function showProperties(kind) {
        if (!propertiesWindow.item) {
            propertiesWindow.sourceComponent = propertiesComponent;
        }
        propertiesWindow.item.kind = kind;
        propertiesWindow.item.visible = true;

        if (kind === "trash") {
            executable.exec("du -sk \"$HOME/.local/share/Trash/files\" 2>/dev/null");
        } else {
            executable.exec("sh -c 'uname -sr; sed -n \"s/^model name.*: //p\" /proc/cpuinfo | head -1; sed -n \"s/^MemTotal: *//p\" /proc/meminfo | head -1'");
        }
    }
}
