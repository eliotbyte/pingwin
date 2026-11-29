import QtQuick
import org.aeroshell.style

// What the calendar popup draws differently per style family and mode.
// Only org.aeroshell.style is imported, so it can be tested without Plasma
// (see libs/aeroshellstyle/autotests).
//
// Light colours: 7 as the popup always was, XP from docs/research/xp-luna.md
// (face #ece9d8, link #215dc6). Dark colours: the Plasma stand's dark palette.
QtObject {
    readonly property string family: Style.family
    readonly property bool dark: Style.dark
    readonly property bool xp: family === "xp"

    // Windows XP had no analogue clock in the date and time popup.
    readonly property bool analogClock: !xp

    readonly property color linkColor: dark ? "#7fb2ff" : xp ? "#215dc6" : "#0066cc"
    readonly property color footerColor: dark ? "#2b2c30" : xp ? "#ece9d8" : "#f1f5fb"
    readonly property color footerBorderTop: dark ? "#3b4250" : xp ? "#ffffff" : "#ccd9ea"
    readonly property color footerBorderBottom: footerColor
}
