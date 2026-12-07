// SPDX-License-Identifier: GPL-2.0-or-later

// Alt+F4 as Windows has it (T15, KEY-036): it closes the active window, and
// on the empty desktop - where there is no window to close - it opens the
// shutdown window. KWin's own "Window Close" gives the key up for this:
// aerothemeplasma-shortcuts moves it to Meta+Alt+F4 on every login and loads
// this script, so a session where that program is missing keeps a way to
// close a window.
//
// The shutdown window is asked for over D-Bus; its .service file starts the
// program when it is not running (the same call works either way).

function atpAltF4() {
    // The desktop is the active window when nothing is open; closing it would
    // do nothing and the shutdown window would never come up.
    const w = workspace.activeWindow;
    if (w && !w.desktopWindow) {
        w.closeWindow();
        return;
    }
    callDBus("org.aeroshell.Shutdown", "/Shutdown", "org.aeroshell.Shutdown", "show");
}

registerShortcut("atp-alt-f4", "Закрыть окно или завершить работу", "Alt+F4", atpAltF4);
