// SPDX-License-Identifier: GPL-2.0-or-later

// The XP and 7 face of "Taskbar and Start Menu Properties" (T13): the property
// sheet Windows had — tabs along the top, the settings in group boxes with
// their names, check boxes in a column, OK / Cancel / Apply at the bottom
// right. The settings themselves and their writing live in
// TaskbarSettingsDialog.qml; this file only shows and changes them.
//
// The controls are Qt Quick Controls drawn by qqc2-desktop-style, which draws
// through the application's QStyle — our aeroshell QStyle in the shell — so
// tabs, check boxes, fields and buttons come out as Luna / Aero ones, as in
// Dolphin and kdialog.
//
// Group titles and check box labels are drawn here rather than by the control:
// the style's QML parts take their text colour from the window's Plasma theme,
// and 7's panel theme (Seven-Black) is dark — white labels on the light page.
// The figures of the sheet are the colour scheme's, the ones a Windows dialog
// has, so they are written out here: XP's cream, 7's grey, black on white, and
// the style's dark colours in dark XP.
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

    readonly property bool seven: Style.family === "7"
    readonly property bool styleDark: Style.dark

    readonly property color faceColour: styleDark ? "#2b2b30"
                                        : (Style.family === "xp" ? "#ece9d8" : "#f0f0f0")
    readonly property color pageColour: styleDark ? "#202226" : "#ffffff"
    readonly property color textColour: styleDark ? "#f0efe8" : "#000000"
    readonly property color disabledTextColour: styleDark ? "#8d8b82" : "#6d6d6d"
    readonly property color borderColour: styleDark ? "#4a4a50" : "#7f9db9"

    // The preview's bar, in the style's own colours: XP's Luna blue, Aero's
    // glass — the panel's own, as the stand's shots of the bar show them.
    readonly property color barTop: styleDark ? (seven ? "#2a5d87" : "#2d4976")
                                              : (seven ? "#4fa8d8" : "#3f86e8")
    readonly property color barBottom: styleDark ? (seven ? "#10263d" : "#172848")
                                                 : (seven ? "#0e55a2" : "#2764e0")
    readonly property color startTop: seven ? (styleDark ? "#7fa8cc" : "#dfefff") : "#5bad4f"
    readonly property color startBottom: seven ? (styleDark ? "#1d4a75" : "#2f7fd0") : "#2f8a2c"
    readonly property color startEdge: seven ? (styleDark ? "#16334d" : "#8fc0e8") : "#3e8b34"
    readonly property color taskTop: styleDark ? (seven ? "#3d6f99" : "#263e69")
                                               : (seven ? "#5fb3e0" : "#3b82e6")
    readonly property color taskBottom: styleDark ? (seven ? "#1c3b56" : "#1b2e51")
                                                  : (seven ? "#1264b4" : "#2a69de")
    readonly property color taskEdge: styleDark ? "#5a7fa3" : (seven ? "#9fd8f2" : "#5b9bef")
    readonly property color trayColour: styleDark ? (seven ? "#0b1a29" : "#254071")
                                                  : (seven ? "#0e4d92" : "#159fec")
    readonly property color barText: "#ffffff"
    readonly property color trayText: "#ffffff"

    // Wide enough for 7's drop-down lists and the long group title without
    // eliding either (a Windows dialog is narrower only because its 9 pt face
    // is; ours is the desktop's, a size larger).
    implicitWidth: Kirigami.Units.gridUnit * 31
    implicitHeight: layout.implicitHeight + Kirigami.Units.gridUnit

    function nextTab() {
        tabs.currentIndex = (tabs.currentIndex + 1) % tabs.count;
    }

    // What the picture of the taskbar shows: the settings, pushed here by
    // sync() when the window opens and by every check box under the picture as
    // it changes. A binding of this file's own to dialog's properties would be
    // evaluated before the dialog is handed over (undefined) and does not
    // follow it afterwards.
    property bool previewLocked: true
    property bool previewGrouping: true
    property bool previewSmall: false

    // Put the control back to what the settings say: a click on a check box or
    // a list breaks the one-way binding that set it, and the window reads its
    // settings again every time it opens.
    function sync() {
        if (!dialog) {
            return;
        }
        previewLocked = dialog.locked;
        previewGrouping = dialog.grouping;
        previewSmall = dialog.smallButtons;
        lockedCheck.setChecked(dialog.locked);
        autohideCheck.setChecked(dialog.autohide);
        smallCheck.setChecked(dialog.smallButtons);
        groupingCheck.setChecked(dialog.grouping);
        hideInactiveCheck.setChecked(dialog.hideInactive);
        showDesktopCheck.setChecked(dialog.showDesktopButton);
        animationsCheck.setChecked(dialog.animations);
        searchCheck.setChecked(dialog.search);
        startFavoritesCheck.setChecked(dialog.startFavorites);
        startRecentCheck.setChecked(dialog.startRecent);
        startAllAppsCheck.setChecked(dialog.startAllApps);
        layoutBox.currentIndex = Math.max(0, layouts.indexOf(dialog.startLayout));
        largeIconsCheck.checked = dialog.startLargeIcons;
        smallIconsCheck.checked = !dialog.startLargeIcons;
        recentCountBox.value = dialog.startRecentCount;
        powerBox.currentIndex = powerIndex(dialog.startPowerAction);
        styleButtonRadio.checked = !dialog.startButtonCustom;
        ownButtonRadio.checked = dialog.startButtonCustom;
        labelFaceRadio.checked = !dialog.startFlagOnly;
        flagFaceRadio.checked = dialog.startFlagOnly;
        buttonPreview.source = dialog.startButtonCustom ? dialog.startButtonImage : "";
        locationBox.currentIndex = locationIndex(dialog.panelLocation);
        buttonsBox.currentIndex = !dialog.grouping ? 2 : (dialog.labels ? 1 : 0);
        // Windows builds its property sheet anew and shows its first tab;
        // ours is one window kept alive, and the last tab is still selected in
        // it after a reopen. The right click on Start asks for the second tab.
        tabs.currentIndex = dialog.startPage ? 1 : 0;
    }

    // Which page the window opens on: 0 "Taskbar", 1 "Start Menu".
    function selectTab(index) {
        tabs.currentIndex = index;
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
    // ST-016's layouts, in the order of the list of the Start menu's page.
    readonly property var layouts: ["auto", "classic", "xp", "seven", "ten", "eleven"]

    function locationIndex(location) {
        switch (location) {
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

    // Windows' group box: its name in the sheet's text colour on the frame.
    component Group: QQC2.GroupBox {
        id: group

        property string name

        Layout.fillWidth: true
        implicitHeight: contentBox.implicitHeight + topPadding + bottomPadding

        label: Text {
            x: 8
            width: parent.width - 16
            text: group.name
            font: Kirigami.Theme.defaultFont
            color: view.textColour
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            color: "transparent"
            border.color: view.borderColour
        }
        default property alias content: contentBox.data
        contentItem: ColumnLayout {
            id: contentBox
            spacing: Kirigami.Units.smallSpacing
        }
    }

    // Windows' check box: the box itself from the QStyle, its label from here.
    component Check: RowLayout {
        id: check

        property alias text: label.text
        property bool checked: false
        // Windows greys a setting that does not apply rather than hiding it.
        property bool enabled: true
        signal toggled()

        // The value is written back from here, never only read: a click on the
        // box breaks whatever bound its `checked`, so the window's sync() puts
        // every box back to what the settings say through this.
        function setChecked(value) {
            checked = value;
            box.checked = value;
        }

        spacing: Kirigami.Units.smallSpacing

        QQC2.CheckBox {
            id: box
            text: ""
            enabled: check.enabled
            checked: check.checked
            onToggled: {
                check.checked = checked;
                check.toggled();
            }
        }
        Text {
            id: label
            Layout.fillWidth: true
            color: check.enabled ? view.textColour : view.disabledTextColour
            font: Kirigami.Theme.defaultFont
            verticalAlignment: Text.AlignVCenter

            // As in Windows, a click on the name is a click on the box.
            MouseArea {
                anchors.fill: parent
                enabled: check.enabled
                cursorShape: Qt.PointingHandCursor
                onClicked: box.toggle()
            }
        }
    }

    ColumnLayout {
        id: layout
        anchors.fill: parent
        anchors.margins: Kirigami.Units.gridUnit * 0.5
        spacing: Kirigami.Units.smallSpacing

        QQC2.TabBar {
            id: tabs
            Layout.fillWidth: true

            QQC2.TabButton { text: i18n("Taskbar") }
            QQC2.TabButton { text: i18n("Start Menu") }
        }

        // The page of the property sheet: white, as XP's, inside the tab frame.
        Rectangle {
            id: page
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(taskbarPage.implicitHeight, startPage.implicitHeight)
                                   + Kirigami.Units.gridUnit
            color: view.pageColour
            border.width: 1
            border.color: view.borderColour

            // Two pages shown and hidden. A page that is stacked rather than
            // laid out beside is fine: no repeat of XP's own tab frame width.
            Item {
                id: pages
                anchors.fill: parent
                anchors.margins: Kirigami.Units.gridUnit * 0.6

                // ---- "Taskbar" ----
                ColumnLayout {
                    id: taskbarPage
                    anchors.fill: parent
                    visible: tabs.currentIndex === 0
                    spacing: Kirigami.Units.gridUnit * 0.6

                    Group {
                        name: i18n("Taskbar appearance")
                        Layout.topMargin: Kirigami.Units.smallSpacing

                        // Windows' picture of the taskbar: a piece of the
                        // style's own bar — Start, two task buttons, the
                        // notification area — that changes with the check boxes
                        // below it, as XP's bitmap does: a locked bar shows its
                        // grip, "group similar taskbar buttons" merges the two
                        // buttons into one, and 7's small icons make the bar
                        // lower. XP's own picture is a bitmap of one Luna
                        // variant; this is drawn, so it follows the style, its
                        // dark mode and its size.
                        Rectangle {
                            id: preview
                            Layout.fillWidth: true
                            Layout.topMargin: Kirigami.Units.smallSpacing
                            implicitHeight: bar.height + Kirigami.Units.smallSpacing * 2
                            color: view.pageColour
                            border.width: 1
                            border.color: view.borderColour

                            readonly property bool small: view.previewSmall
                            readonly property int barHeight: small ? 24 : 30
                            readonly property int inner: barHeight - 4
                            readonly property int fontSize: Math.round(inner * 0.38)

                            Rectangle {
                                id: bar
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                height: preview.barHeight
                                clip: true
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: view.barTop }
                                    GradientStop { position: 1.0; color: view.barBottom }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 2
                                    spacing: 3

                                    // The grip of a bar that cannot be dragged
                                    // (XP draws it while the bar is locked).
                                    Row {
                                        Layout.alignment: Qt.AlignVCenter
                                        spacing: 2
                                        visible: view.previewLocked
                                        Repeater {
                                            model: 3
                                            Rectangle {
                                                width: 3
                                                height: preview.inner - 10
                                                radius: 1
                                                color: "#80ffffff"
                                            }
                                        }
                                    }

                                    // ---- Start ----
                                    Rectangle {
                                        visible: !view.seven
                                        Layout.preferredWidth: preview.inner * 1.4
                                        Layout.preferredHeight: preview.inner
                                        radius: 4
                                        border.width: 1
                                        border.color: view.startEdge
                                        gradient: Gradient {
                                            GradientStop { position: 0.0; color: view.startTop }
                                            GradientStop { position: 1.0; color: view.startBottom }
                                        }
                                        Text {
                                            anchors.centerIn: parent
                                            // XP's own label is English in every language.
                                            text: "start"
                                            color: "white"
                                            font.bold: true
                                            font.italic: true
                                            font.pixelSize: preview.fontSize
                                        }
                                    }
                                    // 7's orb.
                                    Rectangle {
                                        visible: view.seven
                                        Layout.preferredWidth: preview.inner
                                        Layout.preferredHeight: preview.inner
                                        radius: width / 2
                                        border.width: 1
                                        border.color: view.startEdge
                                        gradient: Gradient {
                                            GradientStop { position: 0.0; color: view.startTop }
                                            GradientStop { position: 1.0; color: view.startBottom }
                                        }
                                    }

                                    // ---- the task buttons: two, or one when grouped ----
                                    Rectangle {
                                        visible: view.previewGrouping
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 2
                                        border.width: 1
                                        border.color: view.taskEdge
                                        gradient: Gradient {
                                            GradientStop { position: 0.0; color: view.taskTop }
                                            GradientStop { position: 1.0; color: view.taskBottom }
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 4
                                            anchors.rightMargin: 4
                                            spacing: 3

                                            Text {
                                                Layout.fillWidth: true
                                                text: i18n("Documents")
                                                color: view.barText
                                                font.pixelSize: preview.fontSize
                                                elide: Text.ElideRight
                                            }
                                            Rectangle {
                                                Layout.preferredWidth: 1
                                                Layout.fillHeight: true
                                                Layout.topMargin: 4
                                                Layout.bottomMargin: 4
                                                color: view.taskEdge
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: i18n("My Computer")
                                                color: view.barText
                                                font.pixelSize: preview.fontSize
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }
                                    Repeater {
                                        model: view.previewGrouping ? 0 : 2

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: 2
                                            border.width: 1
                                            border.color: view.taskEdge
                                            gradient: Gradient {
                                                GradientStop { position: 0.0; color: view.taskTop }
                                                GradientStop { position: 1.0; color: view.taskBottom }
                                            }
                                            Text {
                                                anchors.fill: parent
                                                anchors.leftMargin: 4
                                                anchors.rightMargin: 4
                                                verticalAlignment: Text.AlignVCenter
                                                text: index === 0 ? i18n("Documents") : i18n("My Computer")
                                                color: view.barText
                                                font.pixelSize: preview.fontSize
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }

                                    // ---- the notification area ----
                                    Rectangle {
                                        Layout.preferredWidth: preview.inner * 2.4
                                        Layout.preferredHeight: preview.inner
                                        radius: view.seven ? 2 : 4
                                        color: view.trayColour
                                        Text {
                                            anchors.fill: parent
                                            anchors.rightMargin: 4
                                            horizontalAlignment: Text.AlignRight
                                            verticalAlignment: Text.AlignVCenter
                                            text: "17:24"
                                            color: view.trayText
                                            font.pixelSize: preview.fontSize
                                        }
                                    }
                                }
                            }
                        }

                        Check {
                            id: lockedCheck
                            text: i18nc("Check box of the taskbar properties", "Lock the taskbar")
                            onToggled: {
                                view.dialog.locked = checked;
                                view.previewLocked = checked;
                            }
                        }
                        Check {
                            id: autohideCheck
                            text: i18n("Auto-hide the taskbar")
                            onToggled: view.dialog.autohide = checked
                        }
                        Check {
                            id: smallCheck
                            visible: view.seven
                            text: i18n("Use small icons")
                            onToggled: {
                                view.dialog.smallButtons = checked;
                                view.previewSmall = checked;
                            }
                        }
                        Check {
                            id: groupingCheck
                            visible: !view.seven
                            text: i18n("Group similar taskbar buttons")
                            onToggled: {
                                view.dialog.grouping = checked;
                                view.previewGrouping = checked;
                            }
                        }

                        // 7 has drop-down lists where XP had check boxes.
                        GridLayout {
                            visible: view.seven
                            columns: 2
                            columnSpacing: Kirigami.Units.largeSpacing
                            rowSpacing: Kirigami.Units.smallSpacing

                            Text {
                                text: i18n("Taskbar location on screen:")
                                color: view.textColour
                                font: Kirigami.Theme.defaultFont
                            }
                            QQC2.ComboBox {
                                id: locationBox
                                Layout.preferredWidth: Kirigami.Units.gridUnit * 14
                                model: [i18n("Bottom"), i18n("Left"), i18n("Right"), i18n("Top")]
                                // sync() puts the current edge in; a binding
                                // here would run before the dialog is handed
                                // over.
                                currentIndex: 0
                                onActivated: (index) => {
                                    view.dialog.panelLocation = [
                                        PlasmaCore.Types.BottomEdge,
                                        PlasmaCore.Types.LeftEdge,
                                        PlasmaCore.Types.RightEdge,
                                        PlasmaCore.Types.TopEdge][index];
                                }
                            }

                            Text {
                                text: i18n("Taskbar buttons:")
                                color: view.textColour
                                font: Kirigami.Theme.defaultFont
                            }
                            QQC2.ComboBox {
                                id: buttonsBox
                                Layout.preferredWidth: Kirigami.Units.gridUnit * 14
                                model: [i18n("Always combine, hide labels"),
                                        i18n("Always combine"),
                                        i18n("Never combine")]
                                currentIndex: 0
                                onActivated: (index) => {
                                    view.dialog.grouping = index !== 2;
                                    view.dialog.labels = index !== 0;
                                    view.previewGrouping = view.dialog.grouping;
                                }
                            }
                        }
                    }

                    Group {
                        name: i18n("Notification area")

                        Check {
                            id: hideInactiveCheck
                            text: i18n("Hide inactive icons")
                            onToggled: view.dialog.hideInactive = checked
                        }
                        QQC2.Button {
                            Layout.alignment: Qt.AlignRight
                            text: i18n("Customize…")
                            onClicked: view.dialog.customizeNotifications()
                        }
                    }

                    Group {
                        visible: view.seven
                        name: i18n("Use Aero Peek to preview the desktop")

                        Check {
                            id: showDesktopCheck
                            text: i18n("Show the Show Desktop button")
                            onToggled: view.dialog.showDesktopButton = checked
                        }
                    }

                    Group {
                        name: i18n("Effects")
                        Check {
                            id: animationsCheck
                            text: i18n("Animation effects")
                            onToggled: {
                                view.dialog.animations = checked;
                                Style.setAnimations(checked);
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }

                // ---- "Start Menu" ----
                ColumnLayout {
                    id: startPage
                    anchors.fill: parent
                    visible: tabs.currentIndex === 1
                    spacing: Kirigami.Units.gridUnit * 0.6

                    Group {
                        name: i18n("Start menu")
                        Layout.topMargin: Kirigami.Units.smallSpacing

                        // ST-016: which layout the menu has, apart from the
                        // style, with a small scheme of it beside the list
                        // (T28), the classic single column among them (T29).
                        RowLayout {
                            spacing: Kirigami.Units.smallSpacing

                            Text {
                                text: i18n("Start menu layout:")
                                color: view.textColour
                                font: Kirigami.Theme.defaultFont
                            }
                            QQC2.ComboBox {
                                id: layoutBox
                                Layout.preferredWidth: Kirigami.Units.gridUnit * 14
                                model: [i18n("Same as the style"), i18n("Classic (one column)"),
                                        i18n("Two columns (XP)"), i18n("Windows 7"),
                                        i18n("Windows 10"), i18n("Windows 11")]
                                onActivated: (index) => view.dialog.startLayout = view.layouts[index]
                            }
                            StartLayoutPreview {
                                layout: view.layouts[Math.max(0, layoutBox.currentIndex)]
                            }
                        }

                        // ST-018's places, in Windows' own window (T30).
                        RowLayout {
                            spacing: Kirigami.Units.smallSpacing

                            Text {
                                text: i18n("Start menu items:")
                                color: view.textColour
                                font: Kirigami.Theme.defaultFont
                            }
                            QQC2.Button {
                                text: i18n("Customize...")
                                onClicked: view.dialog.customizePlaces()
                            }
                        }

                        Check {
                            id: searchCheck
                            text: i18n("Search box in the Start menu")
                            onToggled: view.dialog.search = checked
                        }
                        Check {
                            id: startFavoritesCheck
                            // The sections of ST-012 are the 10 and 11 menus':
                            // XP's and 7's have no such sections.
                            enabled: false
                            text: i18n("Show pinned items")
                            onToggled: view.dialog.startFavorites = checked
                        }
                        Check {
                            id: startRecentCheck
                            enabled: false
                            text: i18n("Show recent items")
                            onToggled: view.dialog.startRecent = checked
                        }
                        Check {
                            id: startAllAppsCheck
                            enabled: false
                            text: i18n("Show all programs")
                            onToggled: view.dialog.startAllApps = checked
                        }

                        // "Large icons" / "Small icons", as XP's own page has
                        // them. The circle comes from the QStyle, the label is
                        // drawn here: a control's own text takes its colour from
                        // the window's Plasma theme, which is dark in 7 (the
                        // same trap as the tabs').
                        // Windows' radio: the ring and its dot are drawn
                        // here, as the check boxes' labels are. A Qt Quick
                        // Controls radio took no click in this sheet at all
                        // (whatever its size), and this one also keeps XP's
                        // green dot in both of the style's modes.
                        component Radio: Item {
                            id: radio
                            property string name
                            property bool checked: false
                            signal clicked

                            implicitWidth: row.implicitWidth
                            implicitHeight: Math.max(15, row.implicitHeight)

                            Row {
                                id: row
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Kirigami.Units.smallSpacing

                                Rectangle {
                                    width: 13
                                    height: 13
                                    radius: 6.5
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: view.pageColour
                                    border.width: 1
                                    border.color: view.borderColour

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 7
                                        height: 7
                                        radius: 3.5
                                        color: view.styleDark ? "#7fd47f" : "#1a9b1a"
                                        visible: radio.checked
                                    }
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: radio.name
                                    color: view.textColour
                                    font: Kirigami.Theme.defaultFont
                                }
                            }
                            // The whole radio takes the click, as in Windows.
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: radio.clicked()
                            }
                        }
                        RowLayout {
                            spacing: Kirigami.Units.largeSpacing
                            Radio {
                                id: largeIconsCheck
                                name: i18n("Large icons")
                                onClicked: {
                                    view.dialog.startLargeIcons = true;
                                    largeIconsCheck.checked = true;
                                    smallIconsCheck.checked = false;
                                }
                            }
                            Radio {
                                id: smallIconsCheck
                                name: i18n("Small icons")
                                onClicked: {
                                    view.dialog.startLargeIcons = false;
                                    largeIconsCheck.checked = false;
                                    smallIconsCheck.checked = true;
                                }
                            }
                        }

                        RowLayout {
                            spacing: Kirigami.Units.largeSpacing
                            Text {
                                text: i18n("Number of recent programs:")
                                color: view.seven ? view.textColour : view.disabledTextColour
                                font: Kirigami.Theme.defaultFont
                            }
                            QQC2.SpinBox {
                                id: recentCountBox
                                // XP's and 7's menus list their recent programs
                                // in their own way; only 7's dash has a list
                                // this number can shorten.
                                enabled: view.seven
                                from: 0
                                to: 30
                                editable: true
                                onValueModified: view.dialog.startRecentCount = value
                            }
                        }
                    }

                    // ST-019: the Start button's picture - the style's own, or a
                    // file of the user's, which no style change overwrites.
                    Group {
                        name: i18n("Start button")

                        RowLayout {
                            spacing: Kirigami.Units.largeSpacing

                            Radio {
                                id: styleButtonRadio
                                name: i18n("Picture of the style")
                                onClicked: {
                                    view.dialog.startButtonCustom = false;
                                    styleButtonRadio.checked = true;
                                    ownButtonRadio.checked = false;
                                    buttonPreview.source = "";
                                }
                            }
                            Radio {
                                id: ownButtonRadio
                                name: i18n("Own picture...")
                                onClicked: {
                                    ownButtonRadio.checked = true;
                                    styleButtonRadio.checked = false;
                                    view.dialog.chooseStartButtonImage();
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

                        // T45: Windows' own face carries the word; the same
                        // Luna button is made narrow with only the flag for
                        // those who want it. XP is the style with that button,
                        // so 7 does not show the choice.
                        RowLayout {
                            visible: !view.seven
                            spacing: Kirigami.Units.largeSpacing
                            Radio {
                                id: labelFaceRadio
                                name: i18n("With the word")
                                onClicked: {
                                    view.dialog.startFlagOnly = false;
                                    labelFaceRadio.checked = true;
                                    flagFaceRadio.checked = false;
                                }
                            }
                            Radio {
                                id: flagFaceRadio
                                name: i18n("Flag only")
                                onClicked: {
                                    view.dialog.startFlagOnly = true;
                                    labelFaceRadio.checked = false;
                                    flagFaceRadio.checked = true;
                                }
                            }
                        }
                    }

                    Group {
                        name: i18n("Power button action")

                        RowLayout {
                            spacing: Kirigami.Units.largeSpacing
                            QQC2.ComboBox {
                                id: powerBox
                                Layout.preferredWidth: Kirigami.Units.gridUnit * 16
                                model: [i18n("Shut down"), i18n("Restart"), i18n("Sleep"),
                                        i18n("Sign out"), i18n("Lock")]
                                onActivated: (index) => {
                                    view.dialog.startPowerAction = view.powerActions[index];
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Item { Layout.fillWidth: true }
                        QQC2.Button {
                            text: i18n("Restore defaults")
                            onClicked: view.dialog.startDefaults()
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }
        }

        // Windows' OK / Cancel / Apply, in this order at the bottom right.
        RowLayout {
            Layout.alignment: Qt.AlignRight
            spacing: Kirigami.Units.smallSpacing

            QQC2.Button {
                text: i18n("OK")
                onClicked: view.dialog.accept()
            }
            QQC2.Button {
                text: i18n("Cancel")
                onClicked: view.dialog.reject()
            }
            QQC2.Button {
                // Windows' Apply is live only while a setting differs from what
                // the window read, and dead again right after it has written.
                text: i18n("Apply")
                enabled: view.dialog.changed
                onClicked: view.dialog.apply()
            }
        }
    }
}
