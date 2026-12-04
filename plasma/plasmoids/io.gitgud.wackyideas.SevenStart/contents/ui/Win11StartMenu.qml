// SPDX-License-Identifier: GPL-2.0-or-later

// A compact Windows 10/11 Start menu: app list on the left, favourite
// tiles on the right, search at the top.  It is deliberately a simple
// first slice, not a pixel copy of the Win10 menu.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.private.kicker as Kicker
import org.kde.plasma.private.sessions as Sessions
import org.kde.kirigami as Kirigami
import org.kde.coreaddons as KCoreAddons
import org.aeroshell.style

PlasmaCore.Dialog {
    id: menu

    required property var plasmoidItem
    required property var favorites
    required property Item button

    property bool searching: searchField.text.length > 0
    readonly property bool light: Style.family === "11"
    readonly property color panelColor: light ? "#f3f3f3" : "#1f1f1f"
    readonly property color cardColor: light ? "#ffffff" : "#2b2b2b"
    readonly property color textColor: light ? "#1b1b1b" : "#f3f3f3"
    readonly property color mutedColor: light ? "#6b6b6b" : "#a0a0a0"
    readonly property color accentColor: Style.family === "11" ? "#0067c0" : "#0078d7"

    location: PlasmaCore.Types.Floating
    flags: Qt.WindowStaysOnTopHint
    hideOnWindowDeactivate: true
    appletInterface: plasmoidItem
    backgroundHints: PlasmaCore.Types.NoBackground
    title: "aeroshell-win-start"
    width: 640
    height: 620

    function place() {
        const pos = button.mapToGlobal(0, 0);
        const edge = plasmoidItem.Plasmoid.location;
        // The panel's thickness is the button's own side across the panel
        // (`Plasmoid.containment.thickness` comes back undefined here, and a
        // NaN x left the menu to KWin, which clamped it to the screen's edge).
        const thickness = (edge === PlasmaCore.Types.LeftEdge || edge === PlasmaCore.Types.RightEdge)
                          ? button.width : button.height;
        // The same four places as the 10 menu (TB-012), with 11's 8 px margin.
        if (edge === PlasmaCore.Types.TopEdge) {
            x = Math.max(8, pos.x);
            y = pos.y + thickness;
        } else if (edge === PlasmaCore.Types.LeftEdge) {
            x = pos.x + thickness;
            y = Math.max(8, 0);
        } else if (edge === PlasmaCore.Types.RightEdge) {
            x = pos.x - width;
            y = Math.max(8, 0);
        } else {
            x = Math.max(8, pos.x);
            y = Math.max(8, pos.y - height);
        }
    }
    function toggle() {
        visible = !visible;
    }
    onVisibleChanged: {
        if (visible) {
            place();
            requestActivate();
            searchField.forceActiveFocus();
        } else {
            searchField.text = "";
        }
    }
    onHeightChanged: place()

    mainItem: Rectangle {
        width: menu.width
        height: menu.height
        color: menu.panelColor
        radius: 8
        border { color: menu.light ? "#d1d1d1" : "#3a3a3a"; width: 1 }

        focus: true
        Keys.onEscapePressed: menu.visible = false

        Kicker.RootModel {
            id: programs
            appletInterface: menu.plasmoidItem
            flat: true
            sorted: true
            showSeparators: false
            showAllApps: true
            showRecentApps: false
            showRecentDocs: false
            showPowerSession: false
            Component.onCompleted: refresh()
        }
        KCoreAddons.KUser { id: kuser }
        Kicker.RunnerModel {
            id: runnerModel
            appletInterface: menu.plasmoidItem
            favoritesModel: menu.favorites
            mergeResults: true
        }
        Sessions.SessionManagement { id: session }

        PlasmaComponents.TextField {
            id: searchField
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 16 }
            height: 32
            placeholderText: i18n("Search apps and files")
            font.pixelSize: 13
            color: menu.textColor
            background: Rectangle {
                color: menu.cardColor
                radius: 4
                border { color: menu.accentColor; width: searchField.activeFocus ? 1 : 0 }
            }
            onTextChanged: runnerModel.query = text
        }

        RowLayout {
            anchors { top: searchField.bottom; left: parent.left; right: parent.right; bottom: footer.top; margins: 16 }
            spacing: 16

            // All apps / search results.
            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 260
                color: menu.cardColor
                radius: 4

                ListView {
                    anchors.fill: parent
                    anchors.margins: 4
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: menu.searching ? (runnerModel.count > 0 ? runnerModel.modelForRow(0) : null)
                                          : (programs.count > 0 ? programs.modelForRow(0) : null)
                    PlasmaComponents.ScrollBar.vertical: PlasmaComponents.ScrollBar {}

                    delegate: Item {
                        required property int index
                        required property var model
                        width: ListView.view.width
                        height: 36
                        Rectangle {
                            anchors.fill: parent
                            radius: 3
                            color: mouse.containsMouse ? Qt.rgba(menu.accentColor.r, menu.accentColor.g, menu.accentColor.b, 0.18) : "transparent"
                        }
                        Kirigami.Icon {
                            id: icon
                            anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                            width: 24; height: 24
                            source: model.decoration
                        }
                        Text {
                            anchors { left: icon.right; leftMargin: 8; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                            text: model.display
                            color: menu.textColor
                            elide: Text.ElideRight
                            font.pixelSize: 13
                        }
                        MouseArea {
                            id: mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                if (menu.searching) {
                                    const results = runnerModel.modelForRow(0);
                                    if (results && results.trigger) results.trigger(index, "", null);
                                } else {
                                    ListView.view.model.trigger(index, "", null);
                                }
                                menu.visible = false;
                            }
                        }
                    }
                }
            }

            // Favourite tiles.
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: "transparent"

                GridView {
                    anchors.fill: parent
                    cellWidth: 100
                    cellHeight: 96
                    clip: true
                    model: menu.favorites
                    delegate: Item {
                        required property int index
                        required property var model
                        width: 96; height: 92
                        Rectangle {
                            anchors.fill: parent
                            radius: 4
                            color: mouse.containsMouse ? Qt.rgba(menu.accentColor.r, menu.accentColor.g, menu.accentColor.b, 0.18) : "transparent"
                        }
                        Kirigami.Icon {
                            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 8 }
                            width: 48; height: 48
                            source: model.decoration
                        }
                        Text {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 4 }
                            text: model.display
                            color: menu.textColor
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            font.pixelSize: 11
                        }
                        MouseArea {
                            id: mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                if (model.trigger) model.trigger(index, "", null);
                                menu.visible = false;
                            }
                        }
                    }
                }
            }
        }

        RowLayout {
            id: footer
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 16 }
            height: 44
            PlasmaComponents.Button {
                text: i18n("Turn Off")
                icon.name: "system-shutdown"
                onClicked: { session.requestShutdown(); menu.visible = false; }
            }
            PlasmaComponents.Button {
                text: i18n("Log Off")
                icon.name: "system-log-out"
                onClicked: { session.requestLogout(); menu.visible = false; }
            }
            Item { Layout.fillWidth: true }
            Kirigami.Icon {
                source: kuser.faceIconUrl
                width: 24; height: 24
            }
            Text {
                text: kuser.fullName || kuser.loginName
                color: menu.textColor
                font.pixelSize: 12
            }
            Text {
                text: Style.family === "11" ? "Windows 11" : "Windows 10"
                color: menu.mutedColor
                font.pixelSize: 11
            }
        }
    }
}
