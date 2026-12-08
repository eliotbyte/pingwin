/*
    Windows 11's Alt+Tab (T58): a rounded dark panel in the middle of the
    screen, large live window thumbnails with their icon and title above each,
    and the selected one framed in a rounded frame of the accent colour.

    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.kwin as KWin
import org.aeroshell.style

KWin.TabBoxSwitcher {
    id: tabBox

    currentIndex: dialog.currentIndex

    PlasmaCore.Dialog {
        id: dialog
        location: PlasmaCore.Types.Floating
        visible: tabBox.visible
        backgroundHints: PlasmaCore.Types.NoBackground
        flags: Qt.BypassWindowManagerHint | Qt.WindowStaysOnTopHint | Qt.Popup

        readonly property int padding: 24
        readonly property int gap: 24
        readonly property int thumbnailWidth: 220
        readonly property int thumbnailHeight: 124
        // The number of windows comes from the model, not from the GridView:
        // when the box opens the view has not made its delegates yet, and a
        // layout built on that count stays one cell wide.
        readonly property int windowCount: Math.max(thumbnails.count,
            tabBox.model ? tabBox.model.rowCount() : 0)
        readonly property int columns: Math.max(1, Math.min(windowCount,
            Math.floor((tabBox.screenGeometry.width * 0.86 - padding * 2 + gap) / (thumbnailWidth + gap))))
        readonly property int rows: Math.ceil(Math.max(1, windowCount) / columns)
        readonly property color accent: Style.accent.valid ? Style.accent : "#4cc2ff"
        readonly property alias currentIndex: thumbnails.currentIndex

        x: tabBox.screenGeometry.x + Math.round((tabBox.screenGeometry.width - width) / 2)
        y: tabBox.screenGeometry.y + Math.round((tabBox.screenGeometry.height - height) / 2)

        // A PlasmaCore.Dialog takes its size when it is shown and does not
        // follow a mainItem whose size changes after that (the number of
        // windows is known a moment later); the size is therefore given here.
        width: padding * 2 + columns * thumbnailWidth + (columns - 1) * gap
        height: padding * 2 + rows * (titleHeight + thumbnailHeight + 8)
        readonly property int titleHeight: 22

        mainItem: FocusScope {
            id: dialogMainItem
            focus: true

            readonly property int titleHeight: 22

            width: dialog.padding * 2 + gridArea.width
            height: dialog.padding * 2 + gridArea.height

            // Windows 11 gathers the switcher on a rounded sheet instead of
            // dimming the whole screen.
            Rectangle {
                anchors.fill: parent
                radius: 8
                color: "#fa202020"
                border.width: 1
                border.color: "#1affffff"
            }

            Item {
                id: gridArea
                x: dialog.padding
                y: dialog.padding
                width: dialog.columns * dialog.thumbnailWidth + (dialog.columns - 1) * dialog.gap
                height: dialog.rows * (dialogMainItem.titleHeight + dialog.thumbnailHeight + 8)

                GridView {
                    id: thumbnails
                    anchors.fill: parent
                    cellWidth: (gridArea.width + dialog.gap) / dialog.columns
                    cellHeight: dialogMainItem.titleHeight + dialog.thumbnailHeight + 8
                    flow: GridView.LeftToRight
                    interactive: false
                    keyNavigationWraps: true
                    currentIndex: tabBox.currentIndex
                    model: tabBox.model

                    delegate: Item {
                        id: cell
                        width: thumbnails.cellWidth
                        height: thumbnails.cellHeight

                        property string captionText: model.caption
                        property var iconRole: model.icon
                        property var windowIdRole: model.windowId
                        property int rowIndex: index

                        Item {
                            id: titleRow
                            x: 0
                            y: 0
                            width: dialog.thumbnailWidth
                            height: dialogMainItem.titleHeight

                            Kirigami.Icon {
                                id: titleIcon
                                x: 0
                                y: Math.round((titleRow.height - height) / 2)
                                width: 16
                                height: 16
                                source: cell.iconRole
                            }

                            Text {
                                x: titleIcon.width + 8
                                width: titleRow.width - x
                                height: titleRow.height
                                text: cell.captionText
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                                color: "white"
                                font.pixelSize: 13
                            }
                        }

                        // The selected window is framed in the accent colour
                        // with rounded corners, as Windows 11 frames it.
                        Rectangle {
                            id: frame
                            x: 0
                            y: titleRow.height
                            width: dialog.thumbnailWidth
                            height: dialog.thumbnailHeight
                            radius: 6
                            color: "transparent"
                            border.width: thumbnails.currentIndex === cell.rowIndex ? 2 : 1
                            border.color: thumbnails.currentIndex === cell.rowIndex ? dialog.accent : "#26ffffff"

                            KWin.WindowThumbnail {
                                anchors.fill: parent
                                anchors.margins: 2
                                wId: cell.windowIdRole
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                if (thumbnails.currentIndex === cell.rowIndex) {
                                    tabBox.model.activate(cell.rowIndex);
                                } else {
                                    thumbnails.currentIndex = cell.rowIndex;
                                }
                            }
                        }
                    }

                    onCurrentIndexChanged: {
                        if (tabBox.currentIndex !== currentIndex) {
                            tabBox.currentIndex = currentIndex;
                        }
                    }
                }
            }

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Left) {
                    thumbnails.moveCurrentIndexLeft();
                } else if (event.key === Qt.Key_Right) {
                    thumbnails.moveCurrentIndexRight();
                } else if (event.key === Qt.Key_Up) {
                    thumbnails.moveCurrentIndexUp();
                } else if (event.key === Qt.Key_Down) {
                    thumbnails.moveCurrentIndexDown();
                } else {
                    return;
                }
                event.accepted = true;
            }
        }

        onVisibleChanged: {
            if (visible) {
                console.info("T58 11 count", windowCount, "grid", thumbnails.count,
                             "rowCount", tabBox.model ? tabBox.model.rowCount() : -1,
                             "columns", columns, "width", width);
            }
        }

        // A graphics reset must not take KWin down with the switcher.
        onSceneGraphError: () => {}
    }
}
