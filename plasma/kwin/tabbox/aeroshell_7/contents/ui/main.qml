/*
    Windows 7's Alt+Tab (T58): Aero glass in the middle of the screen, a row of
    live window thumbnails with the title of the selected window above them,
    the selected thumbnail in a glass frame, and the desktop as the last item.

    KWin's window list has no desktop entry on a Plasma Wayland session: its
    desktopClient() wants a window whose isClient() is true, and the shell's
    desktop is a layer-shell surface. The desktop tile is therefore ours: the
    style's wallpaper as its picture, "Рабочий стол" as its title, and KWin's
    own MinimizeAll shortcut (what the shell's Show Desktop button calls) when
    it is chosen.

    KWin itself moves through the windows of its model with Tab and Shift+Tab;
    the desktop tile is reached with the arrow keys or the mouse, one step
    after the last window.

    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.kwin as KWin
import org.kde.plasma.workspace.dbus as DBus
import org.aeroshell.style

KWin.TabBoxSwitcher {
    id: tabBox

    // The entry the person has on screen: 0..count-1 are the windows of KWin's
    // model, count is the desktop tile.
    property int current: currentIndex

    PlasmaCore.Dialog {
        id: dialog
        location: PlasmaCore.Types.Floating
        visible: tabBox.visible
        backgroundHints: PlasmaCore.Types.NoBackground
        flags: Qt.BypassWindowManagerHint | Qt.WindowStaysOnTopHint | Qt.Popup

        readonly property int padding: 12
        readonly property int gap: 6
        readonly property int thumbnailWidth: 144
        readonly property int thumbnailHeight: 81
        readonly property int cellWidth: thumbnailWidth + 8
        readonly property int cellHeight: thumbnailHeight + 8
        readonly property int windowCount: windows.count > 0 ? windows.count
            : (tabBox.model ? tabBox.model.rowCount() : 0)
        readonly property int itemCount: windowCount + 1
        readonly property int columns: Math.max(1, Math.min(itemCount,
            Math.floor((tabBox.screenGeometry.width * 0.8 - padding * 2 + gap) / (cellWidth + gap))))
        readonly property int rows: Math.ceil(itemCount / columns)

        // The style's own wallpaper, light or dark, as the desktop tile's
        // picture (plasma/wallpapers/Seven).
        readonly property string desktopPicture: "file:///usr/share/wallpapers/Seven/contents/"
            + (Style.dark ? "images_dark" : "images") + "/1920x1200.jpg"

        x: tabBox.screenGeometry.x + Math.round((tabBox.screenGeometry.width - width) / 2)
        y: tabBox.screenGeometry.y + Math.round((tabBox.screenGeometry.height - height) / 2)

        // A PlasmaCore.Dialog takes its size when it is shown and does not
        // follow a mainItem that grows once the window list is known; the size
        // is therefore tied to the sheet's own size.
        width: dialogMainItem.width
        height: dialogMainItem.height

        mainItem: FocusScope {
            id: dialogMainItem
            focus: true

            // The delegates put their captions here; the title above the
            // thumbnails shows the current one.
            property var windowCaptions: ({})

            width: dialog.columns * dialog.cellWidth + (dialog.columns - 1) * dialog.gap + dialog.padding * 2
            height: title.implicitHeight + 8 + dialog.rows * dialog.cellHeight + dialog.padding * 2

            // A soft shadow under the glass, so the sheet stands off a bright
            // window behind it as Windows 7's does.
            Rectangle {
                anchors.fill: parent
                anchors.margins: -3
                anchors.topMargin: 1
                radius: 8
                color: "#38000000"
            }

            // Aero glass: a pale translucent sheet, brightest at the top, in a
            // white frame - what Windows 7's Alt+Tab is made of.
            Rectangle {
                anchors.fill: parent
                radius: 6
                border.width: 1
                border.color: "#c8ffffff"
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#eef6fdff" }
                    GradientStop { position: 0.45; color: "#e3eaf5fa" }
                    GradientStop { position: 0.55; color: "#ddd6e6f5" }
                    GradientStop { position: 1.0; color: "#e3bfd4ec" }
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: 5
                    color: "transparent"
                    border.width: 1
                    border.color: "#5a8fb4d8"
                }
            }

            Text {
                id: title
                x: dialog.padding
                y: dialog.padding
                width: dialogMainItem.width - dialog.padding * 2
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                color: "#0b1a2b"
                font.pixelSize: 15
                text: tabBox.current === dialog.itemCount - 1
                        ? i18nd("aeroshell-tabbox", "Desktop")
                        : (dialogMainItem.windowCaptions[tabBox.currentIndex] || "")
                style: Text.Outline
                styleColor: "#66ffffff"
            }

            Flow {
                id: thumbnails
                x: dialog.padding
                y: title.y + title.implicitHeight + 8
                width: dialog.columns * dialog.cellWidth + (dialog.columns - 1) * dialog.gap
                height: dialog.rows * dialog.cellHeight
                spacing: dialog.gap

                Repeater {
                    id: windows
                    model: tabBox.model

                    delegate: Item {
                        id: cell
                        width: dialog.cellWidth
                        height: dialog.cellHeight

                        property int rowIndex: index
                        property string captionText: model.caption

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 4
                            radius: 4
                            color: tabBox.currentIndex === cell.rowIndex ? "#4dffffff" : "transparent"
                            border.width: tabBox.currentIndex === cell.rowIndex ? 1 : 0
                            border.color: "#f8ffffff"
                        }

                        Item {
                            x: 8
                            y: 8
                            width: dialog.thumbnailWidth
                            height: dialog.thumbnailHeight

                            KWin.WindowThumbnail {
                                anchors.fill: parent
                                wId: model.windowId
                            }

                            Kirigami.Icon {
                                width: 16
                                height: 16
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.rightMargin: -4
                                anchors.bottomMargin: -4
                                source: model.icon
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                if (tabBox.currentIndex === cell.rowIndex) {
                                    tabBox.model.activate(cell.rowIndex);
                                } else {
                                    tabBox.current = cell.rowIndex;
                                    tabBox.currentIndex = cell.rowIndex;
                                }
                            }
                        }

                        Component.onCompleted: {
                            const captions = dialogMainItem.windowCaptions;
                            captions[cell.rowIndex] = cell.captionText;
                            dialogMainItem.windowCaptions = captions;
                        }
                    }
                }

                // The desktop, last as in Windows 7.
                Item {
                    id: desktopCell
                    width: dialog.cellWidth
                    height: dialog.cellHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 4
                        radius: 4
                        color: tabBox.current === dialog.itemCount - 1 ? "#4dffffff" : "transparent"
                        border.width: tabBox.current === dialog.itemCount - 1 ? 1 : 0
                        border.color: "#f8ffffff"
                    }

                    Item {
                        x: 8
                        y: 8
                        width: dialog.thumbnailWidth
                        height: dialog.thumbnailHeight

                        Image {
                            anchors.fill: parent
                            source: dialog.desktopPicture
                            fillMode: Image.PreserveAspectCrop
                        }

                        Kirigami.Icon {
                            width: 16
                            height: 16
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.rightMargin: -4
                            anchors.bottomMargin: -4
                            source: "user-desktop"
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            if (tabBox.current === dialog.itemCount - 1) {
                                tabBox.visible = false;
                            } else {
                                tabBox.current = dialog.itemCount - 1;
                            }
                        }
                    }
                }
            }

            function step(delta) {
                const last = dialog.itemCount - 1;
                const cur = tabBox.current === last ? last : tabBox.currentIndex;
                let next = cur + delta;
                if (next > last) {
                    next = 0;
                } else if (next < 0) {
                    next = last;
                }
                tabBox.current = next;
                if (next !== last) {
                    tabBox.currentIndex = next;
                }
            }

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Left || event.key === Qt.Key_Up) {
                    step(-1);
                } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down) {
                    step(1);
                } else if (event.key === Qt.Key_Tab) {
                    step(1);
                } else if (event.key === Qt.Key_Backtab) {
                    step(-1);
                } else {
                    return;
                }
                event.accepted = true;
            }

            // Tab and Shift+Tab are KWin's own: they move through the windows of
            // its model, and the box follows.
            Connections {
                target: tabBox
                function onCurrentIndexChanged() {
                    if (tabBox.currentIndex >= 0 && tabBox.currentIndex < dialog.windowCount) {
                        tabBox.current = tabBox.currentIndex;
                    }
                }
            }
        }

        // KWin hides the box when Alt is released; a chosen desktop tile shows
        // the desktop, as Windows 7 does (Esc while it is selected does the
        // same - KWin reports no difference).
        onVisibleChanged: {
            if (!visible && dialog.windowCount > 0 && tabBox.current === dialog.itemCount - 1) {
                DBus.SessionBus.asyncCall({
                    service: "org.kde.kglobalaccel",
                    path: "/component/kwin",
                    iface: "org.kde.kglobalaccel.Component",
                    member: "invokeShortcut",
                    arguments: [new DBus.string("MinimizeAll")],
                    signature: "(s)"
                });
                tabBox.current = tabBox.currentIndex >= 0 ? tabBox.currentIndex : 0;
            }
        }

        // A graphics reset must not take KWin down with the switcher.
        onSceneGraphError: () => {}
    }
}
