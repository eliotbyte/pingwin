/*
    SPDX-FileCopyrightText: 2026 eliotbyte <eliotbyte@proton.me>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

.pragma library

// Windows' menu colours per style. 7, 10 and 11 take the same `chrome` tokens
// the Qt style paints its menus with (styles/*.json), so the desktop's menu
// matches the menus of Qt programs of its style; XP's are Luna's own (a white
// face, a beige border, the blue selection of Luna's menus).

// `dark` is the style's mode. 7 has had a dark menu since T19, 10 and 11 since
// T20; their colours follow the same `chrome` tokens as their Qt menus. XP's
// desktop menu stays light in its night mode (T19).
function darkChrome(family, dark) {
    return dark && (family === "7" || family === "10" || family === "11");
}

function background(family, dark) {
    if (darkChrome(family, dark)) return family === "7" ? "#2b2b30" : "#2b2b2b";
    switch (family) {
    case "xp": return "#ffffff";
    case "7": return "#f0f4f9";
    case "10": return "#f2f2f2";
    case "11": return "#f9f9f9";
    }
    return "#f2f2f2";
}

function border(family, dark) {
    if (darkChrome(family, dark)) return family === "7" ? "#4a4a50" : (family === "10" ? "#4d4d4d" : "#3d3d3d");
    switch (family) {
    case "xp": return "#aca899";
    case "7": return "#a0b4c8";
    case "10":
    case "11": return "#c5c5c5";
    }
    return "#c5c5c5";
}

function separator(family, dark) {
    if (darkChrome(family, dark)) return family === "7" ? "#4a4a50" : (family === "10" ? "#4d4d4d" : "#3d3d3d");
    switch (family) {
    case "xp": return "#d3d3d3";
    case "7": return "#c5d7e8";
    case "10":
    case "11": return "#d0d0d0";
    }
    return "#d0d0d0";
}

// The row under the pointer. 10 and 11 darken it to a flat grey, as Windows
// does; 7 keeps its Aero blue.
function selected(family, dark) {
    if (darkChrome(family, dark)) return family === "7" ? "#3399ff" : "#3d3d3d";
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
function selectedText(family, dark) {
    if (darkChrome(family, dark)) return "#ffffff";
    return family === "xp" ? "#ffffff" : "#000000";
}

function text(family, dark) {
    if (darkChrome(family, dark)) return family === "7" ? "#f0f0f0" : "#ffffff";
    return "#000000";
}

function disabled(family, dark) {
    if (darkChrome(family, dark)) return family === "7" ? "#7a7a80" : "#6d6d6d";
    return family === "xp" ? "#aca899" : "#6d6d6d";
}
