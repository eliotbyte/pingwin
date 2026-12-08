// SPDX-License-Identifier: GPL-2.0-or-later

// The window keys of Windows (T53): Win+M / Win+Shift+M (minimize all /
// bring them back), Win+Home (all but the active one), Win+Up / Win+Down
// (maximize, then restore, then minimize) and Win+Ctrl+D / Win+Ctrl+F4 (a
// new desktop / close this one).
//
// They are a KWin script because only KWin can minimize and maximize windows,
// and a script's shortcuts are grabbed at once, in a session that is already
// running (kglobalshortcutsrc is read only at a login - AGENTS.md, "Keyboard
// shortcuts"). aerothemeplasma-shortcuts loads this file on every start and
// frees the keys KWin itself had on Meta+Up/Meta+Down first ("Window Quick
// Tile Top"/"Bottom": Windows' Win+Up maximizes, it does not tile).
//
// Everything else Windows' Win+<key> does lives in the client beside this
// file: Meta+numbers, Win+Tab, Win+S, Win+T, Win+B, Win+X, Win+Pause.

function realWindows() {
    // windowList(), not clientList(): KWin 6 has only the former (a script
    // that says clientList gets "is not a function" in the journal and the
    // key then does nothing).
    return workspace.windowList().filter(function (w) {
        // Not the desktop itself, not a splash or a notification: Windows
        // minimizes the windows that have a taskbar button.
        return w.normalWindow && !w.desktopWindow && !w.skipTaskbar && !w.minimized;
    });
}

// Windows' Win+Shift+M brings back what Win+M put down, and only that.
let minimizedByWinM = [];

function minimizeAll() {
    minimizedByWinM = [];
    const windows = realWindows();
    for (let i = 0; i < windows.length; ++i) {
        minimizedByWinM.push(windows[i]);
        windows[i].minimized = true;
    }
}

function restoreMinimized() {
    for (let i = 0; i < minimizedByWinM.length; ++i) {
        const w = minimizedByWinM[i];
        if (w && w.minimized) {
            w.minimized = false;
        }
    }
    minimizedByWinM = [];
}

// Win+Home: everything but the active window down; the second press brings
// them back, as Windows does.
let homeRestore = [];

function minimizeOthers() {
    if (homeRestore.length > 0) {
        restoreMinimizedByHome();
        return;
    }
    const active = workspace.activeWindow;
    const windows = realWindows();
    for (let i = 0; i < windows.length; ++i) {
        if (windows[i] !== active) {
            homeRestore.push(windows[i]);
            windows[i].minimized = true;
        }
    }
}

function restoreMinimizedByHome() {
    for (let i = 0; i < homeRestore.length; ++i) {
        const w = homeRestore[i];
        if (w && w.minimized) {
            w.minimized = false;
        }
    }
    homeRestore = [];
}

// Win+Up: maximize (Windows 10 and 11); on a maximized window nothing.
function maximizeWindow() {
    const w = workspace.activeWindow;
    if (!w || w.desktopWindow || !w.normalWindow) {
        return;
    }
    if (w.maximizeMode !== 3 /* MaximizeFull */) {
        w.setMaximize(true, true);
    }
}

// Win+Down: restore a maximized window, otherwise minimize it (Windows).
function restoreOrMinimize() {
    const w = workspace.activeWindow;
    if (!w || w.desktopWindow || !w.normalWindow) {
        return;
    }
    if (w.maximizeMode !== 0 /* MaximizeRestore */) {
        w.setMaximize(false, false);
    } else {
        w.minimized = true;
    }
}

// Win+Ctrl+D: a new desktop at the end, and the person is taken to it, as
// Windows does. The empty name lets KWin name it, in the system's language.
function addDesktop() {
    workspace.createDesktop(workspace.desktops.length, "");
    workspace.currentDesktop = workspace.desktops[workspace.desktops.length - 1];
}

// Win+Ctrl+F4: close this desktop. Windows keeps the last one.
function removeDesktop() {
    const desktops = workspace.desktops;
    if (desktops.length < 2) {
        return;
    }
    workspace.removeDesktop(workspace.currentDesktop);
}

registerShortcut("atp-minimize-all", "Свернуть все окна", "Meta+M", minimizeAll);
registerShortcut("atp-restore-all", "Восстановить свёрнутые окна", "Meta+Shift+M", restoreMinimized);
registerShortcut("atp-minimize-others", "Свернуть все окна, кроме активного", "Meta+Home", minimizeOthers);
registerShortcut("atp-maximize-window", "Развернуть окно", "Meta+Up", maximizeWindow);
registerShortcut("atp-restore-or-minimize", "Восстановить или свернуть окно", "Meta+Down", restoreOrMinimize);
registerShortcut("atp-new-desktop", "Создать рабочий стол", "Meta+Ctrl+D", addDesktop);
registerShortcut("atp-remove-desktop", "Закрыть рабочий стол", "Meta+Ctrl+F4", removeDesktop);
