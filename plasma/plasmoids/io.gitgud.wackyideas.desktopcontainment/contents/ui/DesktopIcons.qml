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

    // Windows' own names per style (glossary.md), unless the person renamed
    // the icon ("Rename" of its menu): the name then lives in the desktop's
    // own settings, as Windows keeps the two icons' names in its registry.
    readonly property string trashDefaultName: i18nc("@title Name of the Recycle Bin icon on the desktop", "Recycle Bin")
    readonly property string computerDefaultName: family === "xp" ? i18nc("@title XP's name for the computer icon on the desktop", "My Computer")
                                                          : family === "7" ? i18nc("@title 7's name for the computer icon on the desktop", "Computer")
                                                                            : i18nc("@title 10's and 11's name for the computer icon on the desktop", "This PC")
    readonly property string trashName: Plasmoid.configuration.trashIconName !== "" ? Plasmoid.configuration.trashIconName
                                                                                    : trashDefaultName
    readonly property string computerName: Plasmoid.configuration.computerIconName !== "" ? Plasmoid.configuration.computerIconName
                                                                                          : computerDefaultName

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
            onContextMenuRequested: position => desktopIcons.showMenu("trash", trashIcon, position)
            onClicked: desktopIcons.select(trashIcon)
            onRenameAccepted: name => desktopIcons.rename("trash", name)
            onRenameCancelled: desktopIcons.cancelRename()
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
            onContextMenuRequested: position => desktopIcons.showMenu("computer", computerIcon, position)
            onClicked: desktopIcons.select(computerIcon)
            onRenameAccepted: name => desktopIcons.rename("computer", name)
            onRenameCancelled: desktopIcons.cancelRename()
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

        // One menu at a time: the desktop's own, opened in place of this one,
        // takes the icons' menu down (T77).
        function onDesktopMenuShown() {
            contextMenu.close();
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

    /// Windows' "Empty Recycle Bin" asks first (T52 round 2): pingwin-confirm
    /// draws the question of the style and answers with its exit status, so
    /// the bin is emptied only after a "Да" - the bin's files and the
    /// .trashinfo that names them.
    function emptyTrash() {
        const count = trashModel.count;
        if (count === 0) {
            return;
        }
        executable.exec("sh -c 'pingwin-confirm --empty-trash " + count + " && { "
                        + "find \"$HOME/.local/share/Trash/files\" -mindepth 1 -maxdepth 1 -exec rm -rf {} + ; "
                        + "find \"$HOME/.local/share/Trash/info\" -mindepth 1 -maxdepth 1 -delete ; }'");
    }

    /// The desktop folder the shortcut lands in: what the grid's model
    /// resolved, not the containment's own url (which is empty for a desktop
    /// - the model then falls back to the place KIO gives for "Desktop").
    readonly property string desktopFolder: {
        const model = view ? view.model : null;
        let url = model && model.resolvedUrl ? String(model.resolvedUrl)
                                             : (view && view.url ? String(view.url) : "");
        if (url.indexOf("file://") === 0) {
            url = url.substring(7);
        }
        return decodeURIComponent(url);
    }

    /// The text safe inside a double-quoted word of the shell command below:
    /// no quote, no $, no backtick, no backslash, one line.
    function shellText(text) {
        const source = String(text);
        let out = "";
        for (let i = 0; i < source.length; ++i) {
            const c = source.charAt(i);
            if (c === "\"" || c === "`" || c === "$" || c === "\\" || c === "\n" || c === "\r") {
                continue;
            }
            out += c;
        }
        return out;
    }

    /// Windows' "Create shortcut": a link on the desktop that opens the same
    /// place, named "<Имя> - ярлык" (FOP-006). It is a .desktop file of
    /// Type=Link, which Dolphin draws with the shortcut arrow and marks as an
    /// executable link, and the desktop's own grid lists it as a file.
    function createShortcut(kind) {
        // KIO answers the desktop as "desktop:/", not as a path: the shell
        // asks the session where that is (xdg-user-dir DESKTOP).
        let folder = desktopFolder;
        if (folder.indexOf("desktop:") === 0) {
            folder = "$(xdg-user-dir DESKTOP)";
        }
        if (folder === "") {
            return;
        }
        const name = kind === "trash" ? trashName : computerName;
        const url = kind === "trash" ? "trash:/" : "remote:/";
        const icon = kind === "trash" ? "user-trash" : "computer";
        const displayName = i18nc("@item:intext Name of the shortcut of a desktop icon, as Windows writes it: '<Name> - Shortcut'",
                                  "%1 - Shortcut", name);
        const dir = folder.indexOf("$(") === 0 ? folder : shellText(folder);
        const path = dir + "/" + shellText(displayName) + ".desktop";
        // printf turns the \n of its format into line breaks, so the whole
        // file is written in one shell command without a heredoc.
        executable.exec("sh -c 'printf \"[Desktop Entry]\\nType=Link\\nName=%s\\nURL=%s\\nIcon=%s\\n\" "
                        + "\"" + shellText(displayName) + "\" \"" + shellText(url) + "\" \"" + shellText(icon) + "\""
                        + " > \"" + path + "\" && chmod +x \"" + path + "\"'");
    }

    /// Windows' "Rename" of an icon: the two icons are the desktop's, not
    /// files, so the name is kept in the containment's settings, where Windows
    /// keeps it in its registry; the style's own name comes back with an empty
    /// one.
    function beginRename(kind) {
        if (kind === "trash") {
            trashIcon.renaming = true;
        } else {
            computerIcon.renaming = true;
        }
    }

    function cancelRename() {
        trashIcon.renaming = false;
        computerIcon.renaming = false;
    }

    function rename(kind, name) {
        const trimmed = String(name).trim();
        if (kind === "trash") {
            Plasmoid.configuration.trashIconName = trimmed === trashDefaultName ? "" : trimmed;
            trashIcon.renaming = false;
        } else {
            Plasmoid.configuration.computerIconName = trimmed === computerDefaultName ? "" : trimmed;
            computerIcon.renaming = false;
        }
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
        onCreateShortcutRequested: desktopIcons.createShortcut(contextMenu.kind)
        onRenameRequested: desktopIcons.beginRename(contextMenu.kind)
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

    /// The icon's menu at the click: the point is the icon's, the menu is a
    /// window of its own and takes screen pixels (T62). Windows has one menu at
    /// a time: the desktop's own, open beside it, comes down first (T77).
    function showMenu(kind, anchorItem, position) {
        if (desktopIcons.view && desktopIcons.view.closeDesktopMenu) {
            desktopIcons.view.closeDesktopMenu();
        }
        contextMenu.kind = kind;
        contextMenu.trashEmpty = desktopIcons.trashEmpty;
        contextMenu.build();
        const g = anchorItem.mapToGlobal(position.x, position.y);
        contextMenu.openAt(Math.round(g.x), Math.round(g.y));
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
        propertiesWindow.item.name = kind === "trash" ? desktopIcons.trashName : desktopIcons.computerName;
        propertiesWindow.item.visible = true;

        if (kind === "trash") {
            executable.exec("du -sk \"$HOME/.local/share/Trash/files\" 2>/dev/null");
        } else {
            executable.exec("sh -c 'uname -sr; sed -n \"s/^model name.*: //p\" /proc/cpuinfo | head -1; sed -n \"s/^MemTotal: *//p\" /proc/meminfo | head -1'");
        }
    }
}
