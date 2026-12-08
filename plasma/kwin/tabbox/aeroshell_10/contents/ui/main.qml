/*
    Windows 10's Alt+Tab (T58): the whole screen under a dark translucent
    cover, a grid of large live window thumbnails in the middle, each with its
    icon and title above it and the selected one in a white frame.

    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.kwin as KWin

KWin.TabBoxSwitcher {
    id: tabBox

    currentIndex: dialog.currentIndex

    PlasmaCore.Dialog {
        id: dialog
        location: PlasmaCore.Types.Floating
        visible: tabBox.visible
        backgroundHints: PlasmaCore.Types.NoBackground
        flags: Qt.BypassWindowManagerHint | Qt.WindowStaysOnTopHint | Qt.Popup

        readonly property int gap: 28
        readonly property int thumbnailWidth: 240
        readonly property int thumbnailHeight: 135
        // The number of windows comes from the model, not from the GridView:
        // when the box opens the view has not made its delegates yet, and a
        // layout built on that count stays one cell wide.
        readonly property int windowCount: Math.max(thumbnails.count,
            tabBox.model ? tabBox.model.rowCount() : 0)
        readonly property int columns: Math.max(1, Math.min(windowCount,
            Math.floor((tabBox.screenGeometry.width * 0.86 + gap) / (thumbnailWidth + gap))))
        readonly property int rows: Math.ceil(Math.max(1, windowCount) / columns)
        readonly property alias currentIndex: thumbnails.currentIndex

        x: tabBox.screenGeometry.x
        y: tabBox.screenGeometry.y

        // A PlasmaCore.Dialog takes the size of its mainItem when it is shown;
        // its own size is given here so the cover always has the whole screen.
        width: tabBox.screenGeometry.width
        height: tabBox.screenGeometry.height

        mainItem: FocusScope {
            id: dialogMainItem
            focus: true

            width: tabBox.screenGeometry.width
            height: tabBox.screenGeometry.height

            // Windows 10 dims the desktop and keeps it visible through the
            // cover; the window thumbnails are what the eye lands on.
            Rectangle {
                width: tabBox.screenGeometry.width
                height: tabBox.screenGeometry.height
                color: "#000000"
                opacity: 0.62
            }

            Item {
                id: gridArea
                anchors.centerIn: parent
                width: dialog.columns * dialog.thumbnailWidth + (dialog.columns - 1) * dialog.gap
                height: dialog.rows * (titleHeight + dialog.thumbnailHeight + 8)

                readonly property int titleHeight: 22

                GridView {
                    id: thumbnails
                    anchors.fill: parent
                    cellWidth: (gridArea.width + dialog.gap) / dialog.columns
                    cellHeight: gridArea.titleHeight + dialog.thumbnailHeight + 8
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
                            height: gridArea.titleHeight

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

                        // The selected window is framed in white, as Windows 10
                        // frames it; a hovered one only brightens.
                        Rectangle {
                            id: frame
                            x: 0
                            y: titleRow.height
                            width: dialog.thumbnailWidth
                            height: dialog.thumbnailHeight
                            color: "transparent"
                            border.width: thumbnails.currentIndex === cell.rowIndex ? 2 : 1
                            border.color: thumbnails.currentIndex === cell.rowIndex ? "#ffffff" : "#40ffffff"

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

        // A graphics reset must not take KWin down with the switcher.
        onSceneGraphError: () => {}
    }
}
