/*
    Windows XP's Alt+Tab (T58): a small grey window in the middle of the
    screen, a row of 32 px window icons with the selected one in a blue frame,
    and the title of the selected window under them - as Windows XP draws it.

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

        readonly property int padding: 8
        readonly property int iconSize: 32
        readonly property int cellWidth: 52
        readonly property int cellHeight: 48
        readonly property int columns: Math.max(1, Math.min(
            Math.max(icons.count, tabBox.model ? tabBox.model.rowCount() : 0),
            Math.floor((tabBox.screenGeometry.width * 0.8 - padding * 2) / cellWidth)))
        readonly property int rows: Math.ceil(Math.max(1, Math.max(icons.count,
            tabBox.model ? tabBox.model.rowCount() : 0)) / columns)
        readonly property alias currentIndex: icons.currentIndex

        x: tabBox.screenGeometry.x + Math.round((tabBox.screenGeometry.width - width) / 2)
        y: tabBox.screenGeometry.y + Math.round((tabBox.screenGeometry.height - height) / 2)

        // A PlasmaCore.Dialog takes its size when it is shown and does not
        // follow a mainItem that grows once the window list is known; the size
        // is therefore tied to the box's own size.
        width: dialogMainItem.width
        height: dialogMainItem.height

        mainItem: FocusScope {
            id: dialogMainItem
            focus: true

            width: Math.min(Math.max(icons.width, caption.implicitWidth), tabBox.screenGeometry.width * 0.8) + dialog.padding * 2
            height: icons.height + caption.implicitHeight + dialog.padding * 2 + 4

            // Windows XP's own colours: the face of a dialog box, the dark
            // blue of its frame and the blue of a selected item.
            Rectangle {
                anchors.fill: parent
                color: "#ece9d8"
                border.width: 1
                border.color: "#0a246a"
                radius: 3
            }

            GridView {
                id: icons
                x: dialog.padding
                y: dialog.padding
                width: dialog.columns * dialog.cellWidth
                height: dialog.rows * dialog.cellHeight
                cellWidth: dialog.cellWidth
                cellHeight: dialog.cellHeight
                flow: GridView.LeftToRight
                interactive: false
                keyNavigationWraps: true
                currentIndex: tabBox.currentIndex
                model: tabBox.model

                delegate: Item {
                    id: cell
                    width: icons.cellWidth
                    height: icons.cellHeight

                    property string captionText: model.caption
                    property var iconRole: model.icon
                    property int rowIndex: index

                    Rectangle {
                        anchors.centerIn: parent
                        width: dialog.iconSize + 12
                        height: dialog.iconSize + 10
                        radius: 2
                        color: icons.currentIndex === cell.rowIndex ? "#c1d2ee" : "transparent"
                        border.width: icons.currentIndex === cell.rowIndex ? 1 : 0
                        border.color: "#316ac5"
                    }

                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: dialog.iconSize
                        height: dialog.iconSize
                        source: cell.iconRole
                        smooth: false
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            if (icons.currentIndex === cell.rowIndex) {
                                tabBox.model.activate(cell.rowIndex);
                            } else {
                                icons.currentIndex = cell.rowIndex;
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

            Text {
                id: caption
                x: dialog.padding
                y: icons.y + icons.height + 4
                width: dialogMainItem.width - dialog.padding * 2
                height: implicitHeight
                text: icons.currentItem ? icons.currentItem.captionText : ""
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                color: "black"
                font.pixelSize: 11
            }

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Left) {
                    icons.moveCurrentIndexLeft();
                } else if (event.key === Qt.Key_Right) {
                    icons.moveCurrentIndexRight();
                } else if (event.key === Qt.Key_Up) {
                    icons.moveCurrentIndexUp();
                } else if (event.key === Qt.Key_Down) {
                    icons.moveCurrentIndexDown();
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
