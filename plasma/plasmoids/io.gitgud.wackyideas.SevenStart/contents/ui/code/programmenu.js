// SPDX-License-Identifier: GPL-2.0-or-later

// Windows' right click on a program in the Start menu (ST-008, T54): the items
// of each style, in the order of that style's own menu and in its wording
// (glossary.md). The window that draws them is StartProgramMenu.qml; this file
// only says which rows there are, never how they look.
//
// `o` is what the row knows about itself:
//   family          Style.family ("xp", "7", "10", "11")
//   layout          Style's own Start layout ("xp", "seven", "ten", "eleven",
//                   "classic"): the classic column's wording is XP's
//   favorite        the program is in the Start menu's own list
//   pinStart        the row can be pinned there (it is an application)
//   pinTask         the panel has a task manager that can pin (ours has)
//   pinnedToTaskbar the program is on the taskbar already
//   frequent        the row comes from a "frequently used" list
//   location        the row's file is known, so it can be shown in Dolphin
//   uninstall       the program can be removed ("Удалить" of 10 and 11)
.pragma library

function items(i18n, o) {
    if (o.family === "10" || o.family === "11") {
        return windowsItems(i18n, o);
    }
    return classicItems(i18n, o);
}

// Windows 10 and 11: "Закрепить на начальном экране", "Дополнительно" with its
// two rows, "Удалить".
function windowsItems(i18n, o) {
    const rows = [];

    if (o.pinStart) {
        rows.push({
            id: "pinStart",
            text: o.favorite ? i18n("Unpin from Start") : i18n("Pin to Start")
        });
    }

    const more = [];
    if (o.pinTask) {
        more.push({
            id: "pinTask",
            text: o.pinnedToTaskbar ? i18n("Unpin from taskbar") : i18n("Pin to taskbar")
        });
    }
    if (o.location) {
        more.push({ id: "openLocation", text: i18n("Open file location") });
    }
    if (more.length > 0) {
        rows.push({ id: "more", text: i18n("More"), submenu: more });
    }

    if (o.uninstall) {
        rows.push({ type: "separator" });
        rows.push({ id: "uninstall", text: i18n("Uninstall") });
    }

    return rows;
}

// Windows XP, 7 and the classic column: "Открыть", the two kinds of pinning,
// "Удалить из этого списка" for a row of the frequently used list, and
// "Свойства".
function classicItems(i18n, o) {
    const rows = [{ id: "open", text: i18n("Open") }];

    if (o.pinStart || o.pinTask || o.frequent || o.properties) {
        rows.push({ type: "separator" });
    }

    if (o.pinStart) {
        rows.push({
            id: "pinStart",
            text: o.favorite ? i18n("Unpin from Start Menu") : i18n("Pin to Start Menu")
        });
    }
    // XP has no taskbar buttons to pin a program to; 7 has.
    if (o.pinTask && (o.family === "7" || o.layout === "seven")) {
        rows.push({
            id: "pinTask",
            text: o.pinnedToTaskbar ? i18n("Unpin this program from taskbar")
                                    : i18n("Pin this program to taskbar")
        });
    }
    if (o.frequent) {
        rows.push({ id: "removeFromList", text: i18n("Remove from This List") });
    }
    if (o.properties) {
        rows.push({ type: "separator" });
        rows.push({ id: "properties", text: i18n("Properties") });
    }

    return rows;
}
