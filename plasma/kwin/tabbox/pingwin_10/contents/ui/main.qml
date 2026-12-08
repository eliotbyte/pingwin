/*
    Windows 10's Alt+Tab (T58): the whole screen under a dark translucent
    cover, large live window thumbnails in the middle, each with its icon and
    title above it and the selected one in a white frame.

    The thumbnails are laid out by a Flow of cells of one fixed size, so a
    row holds exactly as many as the sheet is wide for: a GridView sized by a
    formula of its own once wrapped one window too early and left the last
    thumbnail outside the sheet.

    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.kwin as KWin

KWin.TabBoxSwitcher {
    id: tabBox

    // The number of windows: KWin fills the model before it shows the box.
    readonly property int windowCount: tabBox.model ? tabBox.model.rowCount() : 0

    PlasmaCore.Dialog {
        id: dialog
        location: PlasmaCore.Types.Floating
        visible: tabBox.visible
        backgroundHints: PlasmaCore.Types.NoBackground
        flags: Qt.BypassWindowManagerHint | Qt.WindowStaysOnTopHint | Qt.Popup

        readonly property int gap: 24
        readonly property int titleHeight: 26
        readonly property int thumbnailWidth: 264
        readonly property int thumbnailHeight: 148
        readonly property int cellWidth: thumbnailWidth
        readonly property int cellHeight: titleHeight + thumbnailHeight
        readonly property int columns: Math.max(1, Math.min(Math.max(1, tabBox.windowCount),
            Math.floor((tabBox.screenGeometry.width - 80 + gap) / (cellWidth + gap))))
        readonly property int rows: Math.ceil(Math.max(1, tabBox.windowCount) / columns)

        x: tabBox.screenGeometry.x
        y: tabBox.screenGeometry.y

        // Whole screen, as Windows 10 covers it.
        width: tabBox.screenGeometry.width
        height: tabBox.screenGeometry.height

        mainItem: FocusScope {
            id: dialogMainItem
            focus: true

            width: dialog.width
            height: dialog.height

            // Windows 10 keeps the desktop visible under a dark veil, dense
            // enough that the windows behind do not show through the labels.
            Rectangle {
                anchors.fill: parent
                color: "#000000"
                opacity: 0.9
            }

            Flow {
                id: grid
                anchors.centerIn: parent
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
                                color: cell.selected ? "#ffffff" : "#e6ffffff"
                                font.pixelSize: 14
                            }
                        }

                        // The selected window is framed in white, as Windows 10
                        // frames it; the others in a faint grey.
                        Rectangle {
                            id: frame
                            x: 0
                            y: dialog.titleHeight
                            width: dialog.thumbnailWidth
                            height: dialog.thumbnailHeight
                            color: "transparent"
                            border.width: cell.selected ? 2 : 1
                            border.color: cell.selected ? "#ffffff" : "#33ffffff"

                            KWin.WindowThumbnail {
                                anchors.fill: parent
                                anchors.margins: cell.selected ? 3 : 2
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
