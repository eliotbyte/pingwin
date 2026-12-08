// SPDX-License-Identifier: GPL-2.0-or-later

// The Windows 10 and 11 face of "Taskbar settings" (T13): the page Windows put
// in Settings — a large heading, then a row per setting: its name, a line of
// explanation, and the switch with "Вкл." / "Откл." under it, as Windows has
// them; drop-down lists for the things with more than two values. There is no
// OK: every change is written at once (the dialog's apply()), and the window
// has only its title bar's close button. The settings live in
// TaskbarSettingsDialog.qml.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.aeroshell.style

Item {
    id: view

    // The dialog with the settings; set by its Loader.
    property var dialog

    // Windows' settings page: white with black text (dark in a dark style),
    // the accent of the style's colour inputs for the switches. Written out
    // here instead of taken from Kirigami's theme: that follows the Plasma
    // theme, and 10's theme background is the taskbar's blue — the page came
    // out blue with blue labels.
    readonly property bool styleDark: Style.dark
    readonly property color faceColour: styleDark ? "#202020" : "#ffffff"
    readonly property color textColour: styleDark ? "#f0efe8" : "#000000"
    readonly property color mutedColour: styleDark ? "#a0a0a0" : "#5f5f5f"
    readonly property color linkColour: styleDark ? "#4cc2ff" : "#0066cc"
    readonly property color accentColour: styleDark ? "#4cc2ff" : "#0078d7"

    readonly property bool eleven: Style.family === "11"

    // Which page is shown: 0 "Taskbar", 1 "Start Menu". The right click on
    // Start opens the second one (ST-015).
    property int page: 0
    function selectTab(index) {
        page = index === 1 ? 1 : 0;
    }
    function sync() {
        layoutBox.currentIndex = Math.max(0, view.layouts.indexOf(view.dialog.startLayout));
        buttonBox.currentIndex = view.dialog.startButtonCustom ? 1 : 0;
        buttonPreview.source = view.dialog.startButtonCustom ? view.dialog.startButtonImage : "";
        favoritesSwitch.checked = view.dialog.startFavorites;
        recentSwitch.checked = view.dialog.startRecent;
        allAppsSwitch.checked = view.dialog.startAllApps;
        searchSwitch.checked = view.dialog.search;
        searchOnTaskbarBox.currentIndex = view.taskbarSearchIndex();
        taskViewSwitch.checked = view.dialog.taskView;
        animationsSwitch.checked = view.dialog.animations;
        iconBox.currentIndex = view.dialog.startLargeIcons ? 0 : 1;
        recentBox.value = view.dialog.startRecentCount;
        powerBox.currentIndex = powerIndex(view.dialog.startPowerAction);
    }
    function powerIndex(action) {
        switch (action) {
        case "reboot":
            return 1;
        case "suspend":
            return 2;
        case "logout":
            return 3;
        case "lock":
            return 4;
        default:
            return 0;
        }
    }
    readonly property var powerActions: ["shutdown", "reboot", "suspend", "logout", "lock"]
    // ST-016's layouts, in the order of the list below.
    readonly property var layouts: ["auto", "classic", "xp", "seven", "ten", "eleven"]

    // T42: Windows' choices for the search on the taskbar, in the order of the
    // list below. 10 offers three (its menu has no "icon and label"), and a
    // label chosen in 11 shows here as the box it falls back to.
    readonly property var taskbarSearchModes: eleven ? ["hidden", "icon", "label", "box"]
                                                     : ["hidden", "icon", "box"]
    function taskbarSearchIndex() {
        return Math.max(0, taskbarSearchModes.indexOf(view.dialog.taskbarSearchMode));
    }

    // ST-018's places (T30): Windows' three choices, and two for a command,
    // which has no contents to open as a menu.
    function placeModes(place) {
        return place.folder ? ["link", "menu", "hidden"] : ["link", "hidden"];
    }
    function placeModeIndex(place) {
        const mode = view.dialog.placeMode(place.id);
        return Math.max(0, placeModes(place).indexOf(mode === "menu" && !place.folder ? "link" : mode));
    }

    implicitWidth: Kirigami.Units.gridUnit * 34
    implicitHeight: column.implicitHeight + Kirigami.Units.gridUnit * 2

    // One setting of Windows' page. Windows 10 puts the switch and its "Вкл." /
    // "Откл." under the name, flush left; 11 puts them at the row's right end,
    // the word left of the switch. Both are here, one of them hidden.
    component Toggle: ColumnLayout {
        id: toggle

        property alias text: label.text
        property alias description: explanation.text
        property bool checked: false
        property bool enabled: true
        signal toggled()
        // A click on the switch breaks its own binding to `checked`; this puts
        // the read value back when the window is read again (sync()) or the
        // defaults are restored.
        onCheckedChanged: knob.checked = checked

        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Text {
            id: label
            Layout.fillWidth: true
            color: toggle.enabled ? view.textColour : view.mutedColour
            elide: Text.ElideRight
        }
        Text {
            id: explanation
            Layout.fillWidth: true
            visible: text.length > 0
            color: view.mutedColour
            font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * 0.85
            wrapMode: Text.WordWrap
        }
        RowLayout {
            spacing: Kirigami.Units.smallSpacing
            // 11 keeps the switch at the row's right end with the word in front
            // of it; 10 has the switch flush left with the word after it. The
            // slack of 11 is a filler, not `Layout.alignment: Qt.AlignRight`:
            // an aligned row measured at zero width stayed at the page's right
            // edge once its switch and word were there, and the word was cut
            // off by the edge (T55, "the switch is not drawn on 11"). The right
            // margin of 11 keeps the switch out from under the page's scroll
            // bar, which Plasma draws over the page's right edge.
            Layout.fillWidth: view.eleven
            Layout.rightMargin: view.eleven ? Kirigami.Units.gridUnit : 0

            opacity: toggle.enabled ? 1 : 0.5
            Item {
                visible: view.eleven
                Layout.fillWidth: true
            }
            Text {
                visible: view.eleven
                text: toggle.checked ? i18nc("Switch on, as Windows 10 writes it", "On")
                                     : i18nc("Switch off, as Windows 10 writes it", "Off")
                color: view.textColour
            }
            WindowsSwitch {
                id: knob
                enabled: toggle.enabled
                checked: toggle.checked
                onToggled: {
                    toggle.checked = checked;
                    toggle.toggled();
                }
            }
            Text {
                visible: !view.eleven
                text: toggle.checked ? i18nc("Switch on, as Windows 10 writes it", "On")
                                     : i18nc("Switch off, as Windows 10 writes it", "Off")
                color: view.textColour
            }
        }
    }

    ColumnLayout {
        id: column
        width: view.width - Kirigami.Units.gridUnit * 2
        x: Kirigami.Units.gridUnit
        y: Kirigami.Units.gridUnit
        spacing: Kirigami.Units.gridUnit * 0.6

        // The settings page has two pages where Windows 10 has two pages of
        // Settings: the taskbar's, and the Start menu's (ST-015, T27).
        QQC2.TabBar {
            id: pageTabs
            Layout.fillWidth: true
            currentIndex: view.page
            onCurrentIndexChanged: view.page = currentIndex

            QQC2.TabButton { text: i18n("Taskbar") }
            QQC2.TabButton { text: i18n("Start menu") }
        }

        // Windows 10's page heading, in its 28 px semibold face.
        Text {
            Layout.fillWidth: true
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            text: view.page === 1 ? i18n("Start menu") : i18n("Taskbar")
            color: view.textColour
            font.pixelSize: 26
            font.weight: Font.DemiBold
        }

        // The rows of the page scroll when they are taller than a 768 px
        // screen allows: the taskbar's page fills it, and the Start menu's now
        // carries the folders and the button's picture too (T30). Windows 10's
        // own settings page scrolls the same way; the tabs and the heading stay.
        Flickable {
            id: scroller
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(pages.implicitHeight, 560)
            contentWidth: width
            contentHeight: pages.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            // A bar of its own, at the right edge, as Windows' page has one.
            QQC2.ScrollBar.vertical: QQC2.ScrollBar {}

            ColumnLayout {
                id: pages
                // The bar is drawn over the right edge: without this the lists
                // of the page end under it.
                width: scroller.width - Kirigami.Units.smallSpacing * 2
                spacing: Kirigami.Units.gridUnit * 0.6

        ColumnLayout {
            id: taskbarPage
            Layout.fillWidth: true
            visible: view.page === 0
            spacing: Kirigami.Units.gridUnit * 0.6

        // ---- Windows' taskbar items: search and the Task View button (T42).
        // Windows 11 puts them first on its page; 10 has them in the panel's
        // menu too (main.qml), as its own taskbar menu does. ----
        Text {
            Layout.topMargin: Kirigami.Units.smallSpacing
            text: i18n("Taskbar items")
            color: view.textColour
            font.weight: Font.DemiBold
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Text {
                Layout.fillWidth: true
                text: i18n("Search")
                color: view.textColour
            }
            QQC2.ComboBox {
                id: searchOnTaskbarBox
                Layout.preferredWidth: Kirigami.Units.gridUnit * 11
                Layout.alignment: Qt.AlignVCenter
                // Windows 11's four choices, 10's three (its menu has them too).
                model: view.eleven
                    ? [i18n("Hide"), i18n("Search icon only"), i18n("Search icon and label"),
                       i18n("Search box")]
                    : [i18n("Hide"), i18n("Search icon"), i18n("Search box")]
                currentIndex: view.taskbarSearchIndex()
                onActivated: (index) => {
                    view.dialog.taskbarSearch = view.taskbarSearchModes[index];
                    view.dialog.apply();
                }
            }
        }

        Toggle {
            id: taskViewSwitch
            text: i18n("Task view")
            description: i18n("All windows and desktops at once, as Win+Tab shows them.")
            checked: view.dialog.taskView
            onToggled: {
                view.dialog.taskView = checked;
                view.dialog.apply();
            }
        }

        // ANIM-006: Windows' "Animation effects" (Settings > Accessibility >
        // Visual effects): off means the taskbar buttons, Start's logo and
        // menu, the search and Task View icons and the tray flyouts all move
        // no more, while the state changes stay.
        Toggle {
            id: animationsSwitch
            text: i18n("Animation effects")
            description: i18n("Windows' animated taskbar buttons, Start menu and tray flyouts.")
            checked: view.dialog.animations
            onToggled: {
                view.dialog.animations = checked;
                Style.setAnimations(checked);
            }
        }

        Toggle {
            text: i18nc("Check box of the taskbar properties", "Lock the taskbar")
            description: i18n("Prevents moving or resizing the taskbar.")
            checked: view.dialog.locked
            onToggled: {
                view.dialog.locked = checked;
                view.dialog.apply();
            }
        }

        Toggle {
            text: i18n("Automatically hide the taskbar in desktop mode")
            description: i18n("The taskbar comes out when the pointer reaches the screen's edge.")
            checked: view.dialog.autohide
            onToggled: {
                view.dialog.autohide = checked;
                view.dialog.apply();
            }
        }

        Toggle {
            text: i18n("Use small taskbar buttons")
            description: i18n("Makes the taskbar lower and the buttons smaller.")
            checked: view.dialog.smallButtons
            onToggled: {
                view.dialog.smallButtons = checked;
                view.dialog.apply();
            }
        }

        // ---- the notification area, with its link to the icons' own window ----
        Toggle {
            text: i18n("Hide inactive icons")
            description: i18n("Select which icons appear in the notification area.")
            checked: view.dialog.hideInactive
            onToggled: {
                view.dialog.hideInactive = checked;
                view.dialog.apply();
            }
        }

        // Windows 10 has this as a link under the switch.
        Text {
            Layout.fillWidth: true
            Layout.leftMargin: 0
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            text: i18n("Select which icons appear on the taskbar")
            color: view.linkColour
            font.underline: true
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: view.dialog.customizeNotifications()
            }
        }

        Toggle {
            text: i18n("Show the Show Desktop button")
            description: i18n("The strip at the right end of the taskbar: a click shows the desktop.")
            checked: view.dialog.showDesktopButton
            onToggled: {
                view.dialog.showDesktopButton = checked;
                view.dialog.apply();
            }
        }

        // ---- drop-down lists ----
        Text {
            Layout.topMargin: Kirigami.Units.smallSpacing
            text: i18n("Taskbar location on screen")
            color: view.textColour
        }
        QQC2.ComboBox {
            id: locationBox
            Layout.fillWidth: true
            model: [i18n("Bottom"), i18n("Left"), i18n("Right"), i18n("Top")]
            currentIndex: {
                switch (view.dialog.panelLocation) {
                case PlasmaCore.Types.TopEdge:
                    return 3;
                case PlasmaCore.Types.LeftEdge:
                    return 1;
                case PlasmaCore.Types.RightEdge:
                    return 2;
                default:
                    return 0;
                }
            }
            onActivated: (index) => {
                view.dialog.panelLocation = [
                    PlasmaCore.Types.BottomEdge,
                    PlasmaCore.Types.LeftEdge,
                    PlasmaCore.Types.RightEdge,
                    PlasmaCore.Types.TopEdge][index];
                view.dialog.apply();
            }
        }

        Text {
            Layout.topMargin: Kirigami.Units.smallSpacing
            text: i18n("Align taskbar to the left or centre")
            color: view.textColour
        }
        QQC2.ComboBox {
            id: alignBox
            Layout.fillWidth: true
            model: [i18n("Left"), i18n("Centre")]
            currentIndex: view.dialog.startCentred ? 1 : 0
            onActivated: (index) => {
                view.dialog.startCentred = index === 1;
                view.dialog.apply();
            }
        }

        Text {
            Layout.topMargin: Kirigami.Units.smallSpacing
            text: i18n("Combine taskbar buttons")
            color: view.textColour
        }
        QQC2.ComboBox {
            id: combineBox
            Layout.fillWidth: true
            model: [i18n("Always, hide labels"), i18n("Always"), i18n("Never")]
            currentIndex: !view.dialog.grouping ? 2 : (view.dialog.labels ? 1 : 0)
            onActivated: (index) => {
                view.dialog.grouping = index !== 2;
                view.dialog.labels = index !== 0;
                view.dialog.apply();
            }
        }
        }

        // ---- "Start Menu": ST-012's sections, the power button, the icons and
        // the recent programs (T27) ----
        ColumnLayout {
            id: startPage
            Layout.fillWidth: true
            visible: view.page === 1
            spacing: Kirigami.Units.gridUnit * 0.6

            // ST-016: which layout the menu has, apart from the style; the
            // picture beside it is a scheme of that layout (T28). One row,
            // its own label in front of the list: the page already fills a
            // 768 px screen, and a line above the list pushed its last
            // setting off the bottom.
            RowLayout {
                Layout.topMargin: Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.gridUnit * 0.6

                Text {
                    text: i18n("Start menu layout")
                    color: view.textColour
                }
                QQC2.ComboBox {
                    id: layoutBox
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    model: [i18n("Same as the style"), i18n("Classic (one column)"),
                            i18n("Two columns (XP)"), i18n("Windows 7"),
                            i18n("Windows 10"), i18n("Windows 11")]
                    onActivated: (index) => {
                        view.dialog.startLayout = view.layouts[index];
                        view.dialog.apply();
                    }
                }
                StartLayoutPreview {
                    layout: view.dialog.startLayout
                }
            }

            Toggle {
                id: favoritesSwitch
                text: i18n("Show pinned items")
                description: i18n("The pinned applications of the Start screen.")
                checked: view.dialog.startFavorites
                onToggled: {
                    view.dialog.startFavorites = checked;
                    view.dialog.apply();
                }
            }
            Toggle {
                id: recentSwitch
                text: i18n("Show recent items")
                description: i18n("Recently added and most used applications.")
                checked: view.dialog.startRecent
                onToggled: {
                    view.dialog.startRecent = checked;
                    view.dialog.apply();
                }
            }
            Toggle {
                id: allAppsSwitch
                text: i18n("Show all programs")
                description: i18n("The alphabetical list of every application.")
                checked: view.dialog.startAllApps
                onToggled: {
                    view.dialog.startAllApps = checked;
                    view.dialog.apply();
                }
            }
            Toggle {
                id: searchSwitch
                // 10 and 11 have no search box of their own: pressing a key
                // opens the search, so there is nothing to switch here.
                enabled: false
                text: i18n("Search box in the Start menu")
                description: i18n("The menu of this style searches as you type; it has no box.")
                checked: view.dialog.search
                onToggled: {
                    view.dialog.search = checked;
                    view.dialog.apply();
                }
            }

            // ST-018's places (T30): Windows 11's "Folders" of Start, and the
            // folders of 10's strip. Two columns of four keep the page inside a
            // 768 px screen.
            Text {
                Layout.topMargin: Kirigami.Units.smallSpacing
                text: i18n("Folders")
                color: view.textColour
            }
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: Kirigami.Units.gridUnit * 0.4
                rowSpacing: Kirigami.Units.smallSpacing

                Repeater {
                    model: view.dialog.startPlaces
                    delegate: RowLayout {
                        required property var modelData

                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing

                        Text {
                            Layout.fillWidth: true
                            text: modelData.label
                            color: view.textColour
                            elide: Text.ElideRight
                        }
                        QQC2.ComboBox {
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 8

                            readonly property var modes: view.placeModes(modelData)
                            model: modelData.folder
                                   ? [i18n("As a link"), i18n("As a menu"), i18n("Don't display")]
                                   : [i18n("As a link"), i18n("Don't display")]
                            currentIndex: view.placeModeIndex(modelData)
                            onActivated: (index) => {
                                view.dialog.setPlaceMode(modelData.id, modes[index]);
                                view.dialog.apply();
                            }
                        }
                    }
                }
            }

            // ST-019: the Start button's own picture, over the style's.
            Text {
                Layout.topMargin: Kirigami.Units.smallSpacing
                text: i18n("Start button")
                color: view.textColour
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                QQC2.ComboBox {
                    id: buttonBox
                    Layout.fillWidth: true
                    model: [i18n("Picture of the style"), i18n("Own picture...")]
                    onActivated: (index) => {
                        if (index === 1) {
                            view.dialog.chooseStartButtonImage();
                        } else {
                            view.dialog.startButtonCustom = false;
                            view.dialog.apply();
                        }
                    }
                }
                QQC2.Button {
                    text: i18n("Browse...")
                    onClicked: view.dialog.chooseStartButtonImage()
                }
                Image {
                    id: buttonPreview
                    width: 24
                    height: 24
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }
            }

            Text {
                Layout.topMargin: Kirigami.Units.smallSpacing
                text: i18n("Icon size")
                color: view.textColour
            }
            QQC2.ComboBox {
                id: iconBox
                Layout.fillWidth: true
                model: [i18n("Large icons"), i18n("Small icons")]
                currentIndex: view.dialog.startLargeIcons ? 0 : 1
                onActivated: (index) => {
                    view.dialog.startLargeIcons = index === 0;
                    view.dialog.apply();
                }
            }

            Text {
                Layout.topMargin: Kirigami.Units.smallSpacing
                text: i18n("Number of recent programs:")
                color: view.textColour
            }
            QQC2.SpinBox {
                id: recentBox
                Layout.preferredWidth: Kirigami.Units.gridUnit * 8
                from: 0
                to: 30
                editable: true
                value: view.dialog.startRecentCount
                onValueModified: {
                    view.dialog.startRecentCount = value;
                    view.dialog.apply();
                }
            }

            Text {
                Layout.topMargin: Kirigami.Units.smallSpacing
                text: i18n("Power button action")
                color: view.textColour
            }
            QQC2.ComboBox {
                id: powerBox
                Layout.fillWidth: true
                model: [i18n("Shut down"), i18n("Restart"), i18n("Sleep"),
                        i18n("Sign out"), i18n("Lock")]
                currentIndex: view.powerIndex(view.dialog.startPowerAction)
                onActivated: (index) => {
                    view.dialog.startPowerAction = view.powerActions[index];
                    view.dialog.apply();
                }
            }

            QQC2.Button {
                Layout.topMargin: Kirigami.Units.smallSpacing
                text: i18n("Restore defaults")
                onClicked: view.dialog.startDefaults()
            }
        }
            }
        }
    }

    // ---- the switch of Windows 10: a 40x20 track, a knob that slides ----
    component WindowsSwitch: Item {
        id: control

        property bool checked: false
        signal toggled()

        implicitWidth: 40
        implicitHeight: 20

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: control.checked ? view.accentColour
                                   : (view.styleDark ? "#8a8a8a" : "#ffffff")
            border.width: control.checked ? 0 : 1
            border.color: view.mutedColour
        }
        Rectangle {
            width: 12
            height: 12
            radius: 6
            y: 4
            x: control.checked ? parent.width - width - 4 : 4
            color: control.checked ? view.faceColour : "#000000"
            opacity: control.checked ? 1 : 0.55

            Behavior on x { NumberAnimation { duration: 100 } }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                control.checked = !control.checked;
                control.toggled();
            }
        }
    }
}
