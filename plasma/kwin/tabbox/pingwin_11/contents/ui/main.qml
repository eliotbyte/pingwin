/*
    Windows 11's Alt+Tab (T58): a rounded panel in the middle of the
    screen, large live window thumbnails with their icon and title above each,
    and the selected one framed in a rounded frame of the accent colour. The
    panel is dark grey in the dark styles and near white in the light ones.

    The panel's size is computed from the number of windows KWin hands over,
    and the cells are laid out by a Flow of one fixed size each, so a row holds
    exactly the cells the panel was sized for (a GridView sized by a formula of
    its own once wrapped one window too early and left the last thumbnail
    outside the panel).

    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.kwin as KWin
import org.aeroshell.style

KWin.TabBoxSwitcher {
    id: tabBox

    // The number of windows: KWin fills the model before it shows the box.
    readonly property int windowCount: tabBox.model ? tabBox.model.rowCount() : 0
    readonly property color accent: Style.accent.valid ? Style.accent : "#4cc2ff"

    PlasmaCore.Dialog {
        id: dialog
        location: PlasmaCore.Types.Floating
        visible: tabBox.visible
        backgroundHints: PlasmaCore.Types.NoBackground
        flags: Qt.BypassWindowManagerHint | Qt.WindowStaysOnTopHint | Qt.Popup

        readonly property int padding: 20
        readonly property int gap: 20
        readonly property int titleHeight: 24
        readonly property int thumbnailWidth: 236
        readonly property int thumbnailHeight: 132
        readonly property int cellWidth: thumbnailWidth
        readonly property int cellHeight: titleHeight + thumbnailHeight
        readonly property int columns: Math.max(1, Math.min(Math.max(1, tabBox.windowCount),
            Math.floor((tabBox.screenGeometry.width * 0.86 - padding * 2 + gap) / (cellWidth + gap))))
        readonly property int rows: Math.ceil(Math.max(1, tabBox.windowCount) / columns)

        x: tabBox.screenGeometry.x + Math.round((tabBox.screenGeometry.width - width) / 2)
        y: tabBox.screenGeometry.y + Math.round((tabBox.screenGeometry.height - height) / 2)

        width: padding * 2 + columns * cellWidth + (columns - 1) * gap
        height: padding * 2 + rows * cellHeight + (rows - 1) * gap

        mainItem: FocusScope {
            id: dialogMainItem
            focus: true

            width: dialog.width
            height: dialog.height

            // A soft shadow under the sheet, so it stands off a bright window
            // behind it.
            Rectangle {
                anchors.fill: parent
                anchors.margins: -6
                anchors.topMargin: -2
                radius: 16
                color: "#4d000000"
            }

            // Windows 11 gathers the switcher on one rounded sheet instead of
            // dimming the whole screen: dark grey in the dark styles, near
            // white in the light ones.
            Rectangle {
                anchors.fill: parent
                radius: 12
                color: Style.dark ? "#f21f1f1f" : "#f2f9f9f9"
                border.width: 1
                border.color: Style.dark ? "#1affffff" : "#1a000000"
            }

            Flow {
                id: grid
                x: dialog.padding
                y: dialog.padding
                width: dialog.columns * dialog.cellWidth + (dialog.columns - 1) * dialog.gap
                height: dialog.rows * dialog.cellHeight + (dialog.rows - 1) * dialog.gap
                spacing: dialog.gap

                Repeater {
                    model: tabBox.model

                    delegate: Item {
                        id: cell
                        width: dialog.cellWidth
                        height: dialog.cellHeight

                        readonly property bool selected: index === tabBox.currentIndex

                        Row {
                            id: titleRow
                            x: 0
                            y: 0
                            width: cell.width
                            height: dialog.titleHeight
                            spacing: 8

                            Kirigami.Icon {
                                y: Math.round((titleRow.height - height) / 2)
                                width: 18
                                height: 18
                                source: model.icon
                            }

                            Text {
                                width: titleRow.width - titleRow.spacing - 18
                                height: titleRow.height
                                text: model.caption
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                                color: cell.selected
                                        ? (Style.dark ? "#ffffff" : "#1a1a1a")
                                        : (Style.dark ? "#e0ffffff" : "#e0000000")
                                font.pixelSize: 14
                            }
                        }

                        // The selected window is framed in the accent colour
                        // with rounded corners, as Windows 11 frames it.
                        Rectangle {
                            id: frame
                            x: 0
                            y: dialog.titleHeight
                            width: dialog.thumbnailWidth
                            height: dialog.thumbnailHeight
                            radius: 8
                            color: "transparent"
                            border.width: cell.selected ? 2 : 1
                            border.color: cell.selected ? tabBox.accent
                                    : (Style.dark ? "#26ffffff" : "#26000000")

                            KWin.WindowThumbnail {
                                anchors.fill: parent
                                anchors.margins: cell.selected ? 4 : 2
                                wId: model.windowId
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                if (cell.selected) {
                                    tabBox.model.activate(index);
                                } else {
                                    tabBox.currentIndex = index;
                                }
                            }
                        }
                    }
                }
            }

            Keys.onPressed: event => {
                const last = Math.max(0, tabBox.windowCount - 1);
                let next = tabBox.currentIndex;
                if (event.key === Qt.Key_Left || event.key === Qt.Key_Up) {
                    next = next > 0 ? next - 1 : last;
                } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down) {
                    next = next < last ? next + 1 : 0;
                } else {
                    return;
                }
                tabBox.currentIndex = next;
                event.accepted = true;
            }
        }

        // A graphics reset must not take KWin down with the switcher.
        onSceneGraphError: () => {}
    }
}
