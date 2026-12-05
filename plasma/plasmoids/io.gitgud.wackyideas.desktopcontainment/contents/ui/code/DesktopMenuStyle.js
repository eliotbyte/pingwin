/*
    SPDX-FileCopyrightText: 2026 eliotbyte <eliotbyte@proton.me>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

.pragma library

// Windows' menu colours per style. 7, 10 and 11 take the same `chrome` tokens
// the Qt style paints its menus with (styles/*.json), so the desktop's menu
// matches the menus of Qt programs of its style; XP's are Luna's own (a white
// face, a beige border, the blue selection of Luna's menus).

function background(family) {
    switch (family) {
    case "xp": return "#ffffff";
    case "7": return "#f0f4f9";
    case "10": return "#f2f2f2";
    case "11": return "#f9f9f9";
    }
    return "#f2f2f2";
}

function border(family) {
    switch (family) {
    case "xp": return "#aca899";
    case "7": return "#a0b4c8";
    case "10":
    case "11": return "#c5c5c5";
    }
    return "#c5c5c5";
}

function separator(family) {
    switch (family) {
    case "xp": return "#d3d3d3";
    case "7": return "#c5d7e8";
    case "10":
    case "11": return "#d0d0d0";
    }
    return "#d0d0d0";
}

function selected(family) {
    switch (family) {
    case "xp": return "#316ac5";
    case "7": return "#cce8ff";
    case "10": return "#cce8ff";
    case "11": return "#e5f1fb";
    }
    return "#cce8ff";
}

// XP and 7 mark a submenu with a small filled triangle; 10 and 11 with a thin
// grey chevron.
function submenuArrow(family) {
    return (family === "10" || family === "11") ? "›" : "▸";
}

// Luna's selection is blue, so its text turns white; the others stay black.
function selectedText(family) {
    return family === "xp" ? "#ffffff" : "#000000";
}

function text(family) {
    return "#000000";
}

function disabled(family) {
    return family === "xp" ? "#aca899" : "#6d6d6d";
}
