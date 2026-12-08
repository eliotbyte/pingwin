/*
    SPDX-FileCopyrightText: 2026 eliotbyte <eliotbyte@proton.me>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls

import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support

import org.aeroshell.style

/*
 * The desktop's own context menu (MENU-DESK, T06).
 *
 * Plasma's desktop menu comes from the org.kde.contextmenu containment action
 * plugin of plasma-workspace, and Windows' desktop menu cannot be made out of
 * it: its order, its icons and its shortcuts are that code's, and its "Enter
 * edit mode" item lives in plasma-workspace, which this tree does not build.
 * So the container takes the right click on the empty desktop itself - as
 * SevenStart takes the panel's (T05) - and shows this menu, and Plasma's never
 * appears. The items are Windows 7/10/11's own, and XP's where XP has a
 * different menu; the wording is glossary.md's.
 *
 * Everything here acts on what the view already has: the model's actions
 * (Refresh, Paste, Paste Shortcut, Undo, New) and the view's settings
 * (ViewPropertiesMenu: the icon size and the sorting), so the menu changes
 * what the same commands change.
 *
 * The rows are built when the menu opens, not declared: Qt 6.8's MenuItem has
 * a read-only `subMenu` (a submenu is a Menu declared or added *inside* its
 * parent), and XP's menu has no "View" item at all - two things a fixed list
 * of rows cannot say.
 */
DesktopSubmenu {
    id: menu

    /// The FolderView this menu belongs to: its model carries the actions.
    property Item view
    /// That view's Folder.ViewPropertiesMenu (folderViewLayer): the icon size
    /// and the sorting the "View" submenu reads and writes.
    property var properties

    // Windows prints no mnemonics on its menus: the accelerator is still in
    // the action, it just is not shown.
    function withoutMnemonic(text) {
        return text.replace(/&(?!&)/g, "").replace(/&&/g, "&");
    }

    function modelAction(name) {
        return (menu.view && menu.view.model) ? menu.view.model.action(name) : null;
    }

    function actionText(name) {
        const action = menu.modelAction(name);
        return action ? menu.withoutMnemonic(action.text) : "";
    }

    function actionAvailable(name) {
        const action = menu.modelAction(name);
        return action !== null && action.enabled;
    }

    function iconSize() {
        return menu.properties ? menu.properties.iconSize : -1;
    }

    // Runs a program the way the rest of our QML does (SevenStart): Plasma's
    // executable engine, so that the program is not a child of the applet.
    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: (sourceName, data) => disconnectSource(sourceName)
        function exec(command) {
            if (command) {
                connectSource(command);
            }
        }
    }

    // ---------- the rows

    Component {
        id: rowComponent

        DesktopMenuItem {}
    }

    Component {
        id: separatorComponent

        DesktopMenuSeparator {}
    }

    Component {
        id: submenuComponent

        DesktopSubmenu {}
    }

    property var submenus: []

    function separatorIn(parentMenu) {
        parentMenu.addItem(separatorComponent.createObject(null));
    }

    function rowIn(parentMenu, text, options) {
        const row = rowComponent.createObject(null);
        row.text = text;

        if (options) {
            if (options.marked !== undefined) {
                row.hasCheckMark = true;
                row.checkMark = options.marked;
            }
            if (options.enabled !== undefined) {
                row.enabled = options.enabled;
            }
            if (options.icon) {
                // Windows gives an icon to "Display settings" and
                // "Personalize" alone, and only from 7 on.
                row.iconName = options.icon;
            }
            if (options.trigger) {
                row.triggered.connect(options.trigger);
            }
        }

        parentMenu.addItem(row);
        return row;
    }

    function submenuIn(parentMenu, title) {
        const submenu = submenuComponent.createObject(null);
        submenu.title = title;
        parentMenu.addMenu(submenu);
        menu.submenus.push(submenu);
        return submenu;
    }

    function setSortMode(mode) {
        menu.view.sortMode = mode;
    }

    /// Windows' "Show desktop icons": the container hides the icon grid and
    /// remembers the choice in its configuration.
    function iconsShown() {
        return menu.view ? menu.view.iconsVisible : true;
    }

    function rowShowIcons(parentMenu) {
        rowIn(parentMenu, i18n("Show desktop icons"),
              {marked: menu.iconsShown(),
               trigger: () => menu.view.iconsVisible = !menu.view.iconsVisible});
    }

    /// Windows' "Desktop icon settings": the switches of the two system icons
    /// live on the Icons page of the desktop's own settings window (T52).
    function rowDesktopIconSettings(parentMenu) {
        rowIn(parentMenu, Style.family === "xp" ? i18n("Desktop Items…")
                                                : i18n("Desktop icon settings…"),
              {trigger: () => Plasmoid.containment.configureRequested(Plasmoid)});
    }

    function build() {
        // The last opening's rows, submenus and all: what the menu offers moves
        // on with the clipboard, the undo stack and the file templates.
        while (menu.count > 0) {
            menu.removeItem(menu.itemAt(0));
        }
        for (let i = 0; i < menu.submenus.length; ++i) {
            menu.submenus[i].destroy();
        }
        menu.submenus = [];

        const family = Style.family;

        if (family !== "xp") {
            const viewMenu = submenuIn(menu, i18n("View"));
            rowIn(viewMenu, i18n("Large icons"), {marked: menu.iconSize() === 4,
                                                 trigger: () => menu.properties.iconSize = 4});
            rowIn(viewMenu, i18n("Medium icons"), {marked: menu.iconSize() === 2,
                                                   trigger: () => menu.properties.iconSize = 2});
            rowIn(viewMenu, i18n("Small icons"), {marked: menu.iconSize() === 1,
                                                  trigger: () => menu.properties.iconSize = 1});
            separatorIn(viewMenu);
            // Plasma has no separate switch for arranging icons: it keeps them
            // in order and on its grid unless the view is "Unsorted", where
            // they stay where they were dragged. That is what this row turns
            // on and off (see the task's report).
            rowIn(viewMenu, i18n("Auto arrange icons"), {marked: menu.view.sortMode !== -1,
                                                         trigger: () => menu.setSortMode(menu.view.sortMode !== -1 ? 0 : -1)});
            separatorIn(viewMenu);
            menu.rowShowIcons(viewMenu);
            // Windows keeps the switches of "Recycle Bin" and "This PC" in
            // Personalization > Themes > Desktop icon settings; here they are
            // on the Icons page of the desktop's own settings window (T52).
            menu.rowDesktopIconSettings(viewMenu);
        }

        // XP calls the same list "Arrange icons" and puts it first, which is
        // where it lands once "View" is gone. Its rows are XP's own words, and
        // it carries XP's two switches below the four orders.
        if (family === "xp") {
            const arrangeMenu = submenuIn(menu, i18n("Arrange icons"));
            rowIn(arrangeMenu, i18n("Name"), {marked: menu.view.sortMode === 0, trigger: () => menu.setSortMode(0)});
            rowIn(arrangeMenu, i18n("Size"), {marked: menu.view.sortMode === 1, trigger: () => menu.setSortMode(1)});
            rowIn(arrangeMenu, i18n("Type"), {marked: menu.view.sortMode === 2, trigger: () => menu.setSortMode(2)});
            rowIn(arrangeMenu, i18n("Modified"), {marked: menu.view.sortMode === 3, trigger: () => menu.setSortMode(3)});
            separatorIn(arrangeMenu);
            rowIn(arrangeMenu, i18n("Arrange automatically"), {marked: menu.view.sortMode !== -1,
                                                               trigger: () => menu.setSortMode(menu.view.sortMode !== -1 ? 0 : -1)});
            separatorIn(arrangeMenu);
            menu.rowShowIcons(arrangeMenu);
            menu.rowDesktopIconSettings(arrangeMenu);
        } else {
            const sortMenu = submenuIn(menu, i18n("Sort by"));
            rowIn(sortMenu, i18n("Name"), {marked: menu.view.sortMode === 0, trigger: () => menu.setSortMode(0)});
            rowIn(sortMenu, i18n("Size"), {marked: menu.view.sortMode === 1, trigger: () => menu.setSortMode(1)});
            rowIn(sortMenu, i18n("Item type"), {marked: menu.view.sortMode === 2, trigger: () => menu.setSortMode(2)});
            rowIn(sortMenu, i18n("Date modified"), {marked: menu.view.sortMode === 3, trigger: () => menu.setSortMode(3)});
        }

        rowIn(menu, i18n("Refresh"), {trigger: () => menu.modelAction("refresh").trigger()});

        separatorIn(menu);

        rowIn(menu, i18n("Paste"), {enabled: menu.actionAvailable("paste"),
                                    trigger: () => menu.modelAction("paste").trigger()});
        rowIn(menu, i18n("Paste shortcut"), {enabled: menu.actionAvailable("pastelink"),
                                             trigger: () => menu.modelAction("pastelink").trigger()});
        // Windows says what it will undo ("Undo Delete", "Undo Rename") and
        // shows the row only while there is something to undo - XP's desktop
        // menu too (Ctrl+Z is not the only way there).
        if (menu.actionAvailable("undo")) {
            rowIn(menu, menu.actionText("undo"), {trigger: () => menu.modelAction("undo").trigger()});
        }

        separatorIn(menu);

        const newMenu = submenuIn(menu, i18n("New"));
        fillNewMenu(newMenu);

        separatorIn(menu);

        if (family !== "xp") {
            rowIn(menu, family === "7" ? i18n("Screen resolution") : i18n("Display settings"),
                  {icon: "preferences-desktop-display",
                   trigger: () => executable.exec("systemsettings kcm_kscreen")});
        }
        rowIn(menu, (family === "xp" || family === "7") ? i18n("Properties") : i18n("Personalize"),
              {icon: family === "xp" ? "" : "preferences-desktop-wallpaper",
               // The colour window of T32 (COL-007): Windows' "Personalize"
               // leads to "Personalization > Colors", and the same window is
               // the one XP's "Properties" and 7's "Personalization" open.
               trigger: () => executable.exec("aeroshell-colour")});
    }

    /// Windows' "New" lists the folder first and the file templates the system
    /// has below it; both come from KNewFileMenu, through the model.
    function fillNewMenu(submenu) {
        const entries = menu.view.model.newMenuEntries();
        for (let i = 0; i < entries.length; ++i) {
            const entry = entries[i];

            if (entry.separator) {
                separatorIn(submenu);
                continue;
            }

            const index = entry.index;
            rowIn(submenu, entry.folder ? i18n("Folder") : menu.withoutMnemonic(entry.text),
                  {enabled: entry.enabled,
                   trigger: () => menu.view.model.triggerNewMenuEntry(index)});
        }
    }

    /// The rows of the menu as they are now, made before the menu is asked to
    /// show: `build()` is ~20 ms of item creation (T38) and the click can use
    /// the time the button is held down for it. Nothing is visible until
    /// `show()`; a rebuild replaces the last one.
    function rebuild() {
        if (!menu.view || !menu.view.model) {
            return;
        }
        // The clipboard, the undo stack and the file templates move on while
        // the menu is shut.
        menu.view.model.updateActions();
        menu.build();
        menu.prepared = true;
    }

    /// True while the rows are the ones of the click that is still down.
    property bool prepared: false

    function show(point) {
        if (!menu.view || !menu.view.model) {
            return;
        }
        if (!menu.prepared) {
            menu.rebuild();
        }
        menu.prepared = false;
        // Qt opens a menu a few pixels above the point it is given, which puts
        // the pointer on the first row - and a row under the pointer lights up
        // and opens its submenu by itself, where Windows shows the menu with
        // nothing lit until the pointer moves. So the corner is set here.
        // Qt's menu opens a few pixels above the point it is given, which is
        // what puts the pointer on the first row - and a row under the pointer
        // lights up and opens its submenu by itself, where Windows shows the
        // menu with nothing lit until the pointer moves. Ten pixels lower, the
        // pointer is above the menu's top edge, as it is in Windows.
        menu.popup(Qt.point(point.x, point.y + 10));
    }
}
