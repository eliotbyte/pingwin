// SPDX-License-Identifier: GPL-2.0-or-later

// Windows 10's search box and Task View button on the taskbar (T42) - 11's
// search icon, icon-and-label or box and the same button beside it. They are
// part of the panel rather than a widget of their own: Windows' taskbar carries
// them between Start and the program buttons, and a panel widget could be
// moved, removed or put behind the task buttons by the person. The panel gives
// them their place with a margin on Start's own cell (main.qml,
// "taskbarPaneMargin") and draws this item into the gap that margin makes, so
// every other widget keeps its layout.
//
// The numbers are the reference Windows': 10's box is 344 px wide and fills the
// 40 px bar, 11's pill is 200x32 in its 48 px bar (research/vm/win10,
// research/vm/win11; tools/win-research/stand/scenes/win10.js, win11.js have
// the same numbers). The colours come from the style's own keys
// ("taskbar.*", styles/10.json and styles/11.json).
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.aeroshell.style

Item {
    id: pane

    // The panel containment (main.qml): the style, the settings and the width.
    required property var panelRoot

    readonly property bool eleven: Style.family === "11"
    readonly property int gap: Kirigami.Units.smallSpacing
    // Windows 10's taskbar buttons touch each other - Start, the search box,
    // Task View and the program buttons are one strip; 11 keeps a 4 px gap
    // around its pill.
    readonly property int rowSpacing: eleven ? gap : 0
    // Windows' taskbar button: 48 px in both 10 and 11, the bar's own height in
    // 10; a 48 px square looks the same in a 40 px bar because it is the bar.
    readonly property int buttonSize: 48

    // "hidden" | "icon" | "label" | "box". 10 has no "icon and label" (its menu
    // offers three choices); a label set in 11 falls back to the box there.
    readonly property string mode: {
        const value = panelRoot ? panelRoot.taskbarSearchMode : "box";
        return (value === "label" && !eleven) ? "box" : value;
    }
    readonly property bool showTaskView: panelRoot ? panelRoot.taskViewShown : false

    // XP and 7 have no taskbar search: their styles name none of these keys,
    // and the pane is not drawn there - the fallbacks keep the bindings from
    // warning about an undefined colour.
    readonly property color searchBoxColour: Style.colours["taskbar.searchBox"] || "transparent"
    readonly property color searchBorderColour: Style.colours["taskbar.searchBorder"] || "transparent"
    readonly property color searchHoverColour: Style.colours["taskbar.searchHover"] || "transparent"
    readonly property color searchTextColour: Style.colours["taskbar.searchText"] || "transparent"
    readonly property color iconColour: Style.colours["taskbar.icon"] || "transparent"

    // Windows' wording, in the language of the system (ST-002, T01).
    readonly property string placeholder: eleven
        ? i18n("Search")
        : i18n("Type here to search")

    // The Start menu the panel's search opens (T64): 10 types into this box,
    // so the box shows what the menu's search holds while it is up. The panel
    // tells that menu which host the search has (its own box, icon or label),
    // and the menu then draws no field of its own in the "box" case.
    property var startApplet: null
    readonly property var startMenu: startApplet ? startApplet.startMenuWindow : null
    readonly property string typed: (!eleven && startMenu
                                     && ("visible" in startMenu) && startMenu.visible
                                     && ("query" in startMenu)) ? startMenu.query : ""
    Component.onCompleted: {
        startApplet = panelRoot.findApplet("io.gitgud.wackyideas.SevenStart");
        if (startApplet) {
            startApplet.searchHost = mode;
        }
    }
    onModeChanged: if (startApplet) startApplet.searchHost = mode

    // Windows 10's magnifier is 15 px of line art (the reference stand draws a
    // 15 px glyph). The theme's nearest icon is its 22 px one, which draws 16:
    // the 16 px name draws 12, a third smaller than Windows (T64). The
    // icon-only button shows the same size, white like Start and Task View
    // beside it, not in the box's text colour.
    readonly property int iconSize: eleven ? 16 : 22
    // The pill's height in 11: 32 px of a 48 px bar, and less in the small
    // buttons' 40 px one.
    readonly property int pillHeight: Math.min(32, height - 8)

    TextMetrics {
        id: labelMetrics
        font: Kirigami.Theme.defaultFont
        text: pane.placeholder
    }

    readonly property int searchWidth: {
        if (mode === "hidden") {
            return 0;
        }
        if (mode === "box") {
            return eleven ? 200 : 344;
        }
        if (mode === "label") {
            return buttonSize + Math.ceil(labelMetrics.advanceWidth) + 12;
        }
        return buttonSize;
    }
    readonly property int viewWidth: showTaskView ? buttonSize : 0

    implicitWidth: searchWidth + (searchWidth > 0 && viewWidth > 0 ? rowSpacing : 0) + viewWidth
    implicitHeight: panelRoot ? panelRoot.height : 40

    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: pane.rowSpacing

        // ---- search: the box, the icon or the icon and its label ----
        Item {
            id: searchButton
            width: pane.searchWidth
            height: pane.height
            visible: pane.searchWidth > 0

            // Windows 11 presses the whole button in (T49): 0,80 over 167 ms,
            // back with a 2 % overshoot over 500 ms; the magnifier has its own
            // press and its 180 degree turn (decompile.md §1, §4).
            property real pressScale: 1
            scale: pressScale
            transformOrigin: Item.Center
            SequentialAnimation {
                id: searchPress
                NumberAnimation {
                    target: searchButton
                    property: "pressScale"
                    to: 0.8
                    duration: Style.animations ? 167 : 0
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0, 0, 0, 1, 1, 1]
                }
            }
            SequentialAnimation {
                id: searchRelease
                NumberAnimation {
                    target: searchButton
                    property: "pressScale"
                    to: 1.02
                    duration: Style.animations ? 165 : 0
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.85, 0, 0.75, 1, 1, 1]
                }
                NumberAnimation {
                    target: searchButton
                    property: "pressScale"
                    to: 1
                    duration: Style.animations ? 335 : 0
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.35, 0, 0, 1, 1, 1]
                }
            }
            // The search of 11 opens as a panel; the magnifier stays turned for
            // a while, then settles back (it is a flyout state, not a hover).
            Timer {
                id: searchOpenTimer
                interval: 1200
                onTriggered: searchIcon.release(false)
            }

            HoverHandler {
                id: searchHover
            }

            // The box: Windows 10's full-height field, 11's pill.
            Rectangle {
                id: searchFace
                anchors.fill: parent
                anchors.topMargin: pane.mode === "box" && pane.eleven
                    ? Math.round((parent.height - pane.pillHeight) / 2) : 0
                anchors.bottomMargin: anchors.topMargin
                radius: pane.mode === "box" && pane.eleven ? height / 2 : 0
                color: pane.mode === "box"
                    ? pane.searchBoxColour
                    : (searchHover.hovered ? pane.searchHoverColour : "transparent")
                border.width: pane.mode === "box" && (pane.eleven || searchHover.hovered) ? 1 : 0
                border.color: pane.eleven ? pane.searchBorderColour : pane.searchTextColour
                opacity: pane.mode === "box" && searchHover.hovered ? 0.95 : 1
            }

            // 10 puts the magnifier 20 px from the box's left edge and the text
            // 40 px in; 11's pill has the same 20/40 in its 200 px.
            Kirigami.Icon {
                visible: !pane.eleven
                x: pane.mode === "box" ? 12
                    : (pane.mode === "label" ? 16 : Math.round((parent.width - width) / 2))
                anchors.verticalCenter: parent.verticalCenter
                width: pane.iconSize
                height: pane.iconSize
                isMask: true
                color: pane.mode === "box" ? pane.searchTextColour : pane.iconColour
                source: "search-symbolic"
            }
            // 11 draws its own magnifier: it turns when the search opens (T49).
            Win11SearchIcon {
                id: searchIcon
                visible: pane.eleven
                x: pane.mode === "box" ? 12
                    : (pane.mode === "label" ? 16 : Math.round((parent.width - width) / 2))
                anchors.verticalCenter: parent.verticalCenter
                width: pane.iconSize
                height: pane.iconSize
                colour: pane.searchTextColour
                animated: Style.animations
            }

            // The label sits right of the magnifier in "label", and inside the
            // box in "box"; the box keeps its text even while the menu is open,
            // as Windows' placeholder does.
            Text {
                visible: pane.mode !== "icon"
                anchors.verticalCenter: parent.verticalCenter
                x: 40
                width: Math.max(0, parent.width - x - 8)
                // What was typed, while the Start menu of 10 is up: the same
                // text as in the box of Windows 10's taskbar, which keeps it
                // and puts no field of its own into Start (T64).
                text: pane.typed !== "" ? pane.typed : pane.placeholder
                color: pane.searchTextColour
                elide: Text.ElideRight
                font: Kirigami.Theme.defaultFont
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onPressed: {
                    if (pane.eleven) {
                        searchRelease.stop();
                        searchPress.restart();
                        searchIcon.press();
                    }
                }
                onReleased: {
                    if (pane.eleven) {
                        searchPress.stop();
                        searchRelease.restart();
                        searchIcon.release(true);
                        searchOpenTimer.restart();
                    }
                }
                onClicked: pane.panelRoot.showTaskbarSearch()
            }
        }

        // ---- Task View: Windows' Win+Tab, Plasma's "Overview" effect ----
        Item {
            id: viewButton
            width: pane.viewWidth
            height: pane.height
            visible: pane.viewWidth > 0

            // The same shared press as the search button, and the two windows
            // of the icon grow on the press and spread as the view opens.
            property real pressScale: 1
            scale: pressScale
            transformOrigin: Item.Center
            SequentialAnimation {
                id: viewPress
                NumberAnimation {
                    target: viewButton
                    property: "pressScale"
                    to: 0.8
                    duration: Style.animations ? 167 : 0
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0, 0, 0, 1, 1, 1]
                }
            }
            SequentialAnimation {
                id: viewRelease
                NumberAnimation {
                    target: viewButton
                    property: "pressScale"
                    to: 1.02
                    duration: Style.animations ? 165 : 0
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.85, 0, 0.75, 1, 1, 1]
                }
                NumberAnimation {
                    target: viewButton
                    property: "pressScale"
                    to: 1
                    duration: Style.animations ? 335 : 0
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.35, 0, 0, 1, 1, 1]
                }
            }
            Timer {
                id: viewOpenTimer
                interval: 1200
                onTriggered: viewIcon.open = false
            }

            HoverHandler {
                id: viewHover
            }

            Rectangle {
                anchors.centerIn: parent
                width: Math.min(pane.buttonSize, parent.height)
                height: width
                radius: pane.eleven ? 4 : 0
                color: viewHover.hovered ? pane.searchHoverColour : "transparent"
            }

            Kirigami.Icon {
                visible: !pane.eleven
                anchors.centerIn: parent
                width: 18
                height: 18
                isMask: true
                color: pane.iconColour
                source: "window-duplicate-symbolic"
            }
            Win11TaskViewIcon {
                id: viewIcon
                visible: pane.eleven
                anchors.centerIn: parent
                width: 18
                height: 18
                colour: pane.iconColour
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onPressed: {
                    if (pane.eleven) {
                        viewRelease.stop();
                        viewPress.restart();
                        viewIcon.pressed = true;
                    }
                }
                onReleased: {
                    if (pane.eleven) {
                        viewPress.stop();
                        viewRelease.restart();
                        viewIcon.pressed = false;
                        viewIcon.open = true;
                        viewOpenTimer.restart();
                    }
                }
                onClicked: pane.panelRoot.showTaskView()
            }
        }
    }
}
