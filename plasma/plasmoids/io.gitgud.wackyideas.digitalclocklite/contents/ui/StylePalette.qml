import QtQuick
import org.aeroshell.style

// What the calendar popup draws differently per style family and mode.
// Only org.aeroshell.style is imported, so it can be tested without Plasma
// (see libs/aeroshellstyle/autotests).
//
// The colours are the style's own (styles/*.json "colour", COL-002/003): they
// are worked out in C++ from the style's colour inputs, so a change of an
// input recolours the calendar like the rest of the shell (COL-004). The
// numbers that used to be here were measured from docs/research/xp-luna.md
// (Luna's face and link colour) and the Plasma stand's dark palette.
QtObject {
    readonly property string family: Style.family
    readonly property bool dark: Style.dark
    readonly property bool xp: family === "xp"

    // Windows XP had no analogue clock in the date and time popup.
    readonly property bool analogClock: !xp

    readonly property color linkColor: Style.colours["clock.link"]
    readonly property color footerColor: Style.colours["clock.footer"]
    readonly property color footerBorderTop: Style.colours["clock.footerBorderTop"]
    readonly property color footerBorderBottom: Style.colours["clock.footerBorderBottom"]
}
