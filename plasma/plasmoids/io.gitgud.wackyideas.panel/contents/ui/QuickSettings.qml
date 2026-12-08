// SPDX-License-Identifier: GPL-2.0-or-later

// The quick settings of Windows 11 (Win+A, QS-001): six tiles in two rows of
// three, the volume and the brightness under them, and the battery with the
// gear and the pencil at the bottom. A tile's "›" shows its details in this
// same window (QS-002) - for "Wi-Fi" the list of networks - and the back arrow
// brings the tiles back.
//
// The numbers are Windows 11's: the flyout is 360 px wide and opens above the
// clock with a 12 px gap to the taskbar. No reference screenshot of this scene
// exists on the stand (the Windows VMs were not shot for it), so the sizes come
// from Microsoft's own description of the flyout and are honest about it.
import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.plasma.networkmanagement as PlasmaNM
import org.aeroshell.style

PlasmaCore.Dialog {
    id: settings

    // The panel's ContainmentItem: its height is the taskbar's thickness.
    required property var plasmoidItem

    readonly property int windowWidth: 360
    readonly property int windowGap: 12
    readonly property int sideMargin: 12
    readonly property int tileHeight: 64
    readonly property int sliderHeight: 36
    readonly property int footerHeight: 40

    readonly property color windowColor: Style.colours["start.eleven.window"]
    readonly property color borderColor: Style.colours["start.eleven.border"]
    readonly property color cardColor: Style.colours["start.eleven.card"]
    readonly property color textColor: Style.colours["start.eleven.text"]
    readonly property color mutedColor: Style.colours["start.eleven.muted"]
    readonly property color hoverColor: Style.colours["start.eleven.hover"]
    readonly property color accentColor: Style.colours["start.eleven.accent"]

    location: PlasmaCore.Types.Floating
    flags: Qt.WindowStaysOnTopHint
    hideOnWindowDeactivate: true
    appletInterface: plasmoidItem
    backgroundHints: PlasmaCore.Types.NoBackground
    title: "aeroshell-quick-settings"
    width: windowWidth

    // The page the window shows: "" is the tiles, "wifi" its network list.
    property string page: ""

    // The panel's one QuickSettingsBackends: it lives as long as the panel, so
    // the services have answered before the flyout is first opened.
    required property var shell

    function place() {
        if (!plasmoidItem) {
            return;
        }
        const screen = plasmoidItem.Screen ? plasmoidItem.Screen : null;
        const scrW = screen ? screen.width : 1366;
        const scrH = screen ? screen.height : 768;
        const thickness = plasmoidItem.height;
        x = Math.round(scrW - width - windowGap);
        y = Math.round(scrH - thickness - windowGap - height);
    }

    function toggle() {
        if (visible) {
            visible = false;
        } else {
            page = "";
            visible = true;
        }
    }

    onVisibleChanged: {
        if (visible) {
            page = "";
            shell.refresh();
            place();
            requestActivate();
        }
    }
    onHeightChanged: place()

    mainItem: Item {
        id: body

        // The flyout follows its own card, not the session's colour scheme:
        // symbolic icons are drawn in the flyout's text colour (see the
        // notification centre, T56).
        Kirigami.Theme.inherit: false
        Kirigami.Theme.colorSet: Kirigami.Theme.Window
        Kirigami.Theme.textColor: settings.textColor
        Kirigami.Theme.backgroundColor: settings.windowColor
        Kirigami.Theme.highlightColor: settings.accentColor

        // Esc is what closes every flyout of Windows' shell.
        focus: true
        Keys.onEscapePressed: {
            if (settings.page !== "") {
                settings.page = "";
            } else {
                settings.visible = false;
            }
        }

        implicitWidth: settings.windowWidth
        implicitHeight: pageLoader.item ? pageLoader.item.implicitHeight : 0

        Rectangle {
            anchors.fill: parent
            radius: 8
            color: settings.windowColor
            border.width: 1
            border.color: settings.borderColor
        }

        Loader {
            id: pageLoader
            anchors.fill: parent
            anchors.margins: 1
            sourceComponent: settings.page === "wifi" ? wifiPage : tilesPage
        }

        Component {
            id: tilesPage
            Column {
                spacing: 8
                topPadding: 12
                bottomPadding: 8
                leftPadding: 12
                rightPadding: 12

                QuickActions {
                    id: quickActions
                    width: parent.width - parent.leftPadding - parent.rightPadding
                    backends: shell
                    ten: false
                    tileHeight: settings.tileHeight
                    faceColor: settings.cardColor
                    faceCheckedColor: settings.accentColor
                    textColor: settings.textColor
                    mutedColor: settings.mutedColor
                    onDetailsRequested: kind => {
                        if (kind === "wifi") {
                            settings.page = "wifi";
                        }
                    }
                }

                Column {
                    width: parent.width - parent.leftPadding - parent.rightPadding
                    spacing: 4

                    QuickSlider {
                        width: parent.width
                        height: settings.sliderHeight
                        icon: shell.muted ? "audio-volume-muted-symbolic" : "audio-volume-high-symbolic"
                        value: shell.volumePercent
                        available: shell.volumeAvailable
                        textColor: settings.textColor
                        mutedColor: settings.mutedColor
                        onMoved: percent => shell.setVolume(percent)
                    }
                    QuickSlider {
                        width: parent.width
                        height: settings.sliderHeight
                        icon: "brightness-high-symbolic"
                        value: shell.brightnessPercent
                        available: shell.brightnessAvailable
                        textColor: settings.textColor
                        mutedColor: settings.mutedColor
                        onMoved: percent => shell.setBrightness(percent)
                    }
                }

                // The footer: the battery on the left, the way into System
                // Settings and the pencil that edits these tiles on the right.
                Item {
                    width: parent.width - parent.leftPadding - parent.rightPadding
                    height: settings.footerHeight

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        visible: shell.batteryAvailable

                        Kirigami.Icon {
                            width: 16
                            height: 16
                            anchors.verticalCenter: parent.verticalCenter
                            source: "battery-good-symbolic"
                            color: settings.textColor
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: shell.batteryPercent + "%"
                            color: settings.textColor
                            font.pixelSize: 11
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        // QS-001's link to the settings: Windows 11's gear.
                        FooterButton {
                            icon: "preferences-system-symbolic"
                            tooltip: i18n("Все параметры")
                            textColor: settings.textColor
                            onClicked: {
                                settings.visible = false;
                                Qt.openUrlExternally("systemsettings://systemsettings");
                            }
                        }
                        FooterButton {
                            icon: "document-edit-symbolic"
                            tooltip: i18n("Изменить быстрые настройки")
                            textColor: settings.textColor
                            onClicked: {
                                settings.visible = false;
                                plasmoidItem.openTaskbarSettings();
                            }
                        }
                    }
                }
            }
        }

        Component {
            id: wifiPage
            WifiDetailsPage {
                width: settings.windowWidth - 2
                backends: shell
                textColor: settings.textColor
                mutedColor: settings.mutedColor
                hoverColor: settings.hoverColor
                accentColor: settings.accentColor
                onBack: settings.page = ""
            }
        }
    }
}
