// SPDX-License-Identifier: GPL-2.0-or-later

// The ">" of the Wi-Fi tile (QS-002): the list of networks, in the quick
// settings' own window. A row connects to the network it names and joins one
// that has never been used - NetworkManager's secret agent then asks for the
// password, as it does for Plasma's own network popup.
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.networkmanagement as PlasmaNM

Item {
    id: page

    required property var backends
    property color textColor: "#000000"
    property color mutedColor: "#5f5f5f"
    property color hoverColor: "#00000000"
    property color accentColor: "#0078d7"

    signal back()

    implicitHeight: column.implicitHeight + 16

    Column {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 8
        spacing: 4

        Item {
            id: header
            width: parent.width
            height: 40

            Item {
                id: backButton
                width: 32
                height: 32
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter

                Rectangle {
                    anchors.fill: parent
                    radius: 4
                    color: page.hoverColor
                    opacity: backMouse.containsMouse ? 1 : 0
                }
                Text {
                    anchors.centerIn: parent
                    text: "‹"
                    color: page.textColor
                    font.pixelSize: 20
                }
                MouseArea {
                    id: backMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: page.back()
                }
            }
            Text {
                anchors.left: backButton.right
                anchors.leftMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: i18n("Wi-Fi")
                color: page.textColor
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }
        }

        ListView {
            id: list
            width: parent.width
            height: Math.min(contentHeight, 320)
            model: page.backends.networks
            clip: true
            spacing: 0
            interactive: contentHeight > height

            delegate: Item {
                required property var model
                // Only the wireless networks that are there belong on this
                // page: the wired ones, the VPNs and the networks saved from
                // another place (a hotspot, say) are not what Windows' Wi-Fi
                // flyout lists. UnavailableConnection is NetworkModelItem's 0.
                readonly property bool wireless: model.Type === PlasmaNM.Enums.Wireless
                                                 && model.ItemType !== 0
                width: list.width
                height: wireless ? 44 : 0
                visible: wireless

                readonly property bool connected: model.ConnectionState === PlasmaNM.Enums.Activated
                readonly property bool connecting: model.ConnectionState === PlasmaNM.Enums.Activating
                    || model.ConnectionState === PlasmaNM.Enums.Deactivated && false

                Rectangle {
                    anchors.fill: parent
                    radius: 4
                    color: page.hoverColor
                    opacity: rowMouse.containsMouse ? 1 : 0
                }
                Kirigami.Icon {
                    id: rowIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16
                    source: parent.connected ? "network-wireless-signal-excellent-symbolic"
                                             : "network-wireless-symbolic"
                    color: page.textColor
                }
                Column {
                    anchors.left: rowIcon.right
                    anchors.leftMargin: 10
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1
                    Text {
                        width: parent.width
                        text: parent.parent.connected ? i18n("%1 — подключено", parent.parent.model.Ssid)
                                                      : parent.parent.model.Ssid
                        color: page.textColor
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        visible: text.length > 0
                        text: parent.parent.connected ? i18n("Нажмите, чтобы отключиться") : ""
                        color: page.mutedColor
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                }
                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        const row = parent;
                        if (row.connected) {
                            page.backends.disconnectNetwork(row.model.ConnectionPath, row.model.DevicePath);
                        } else if (row.model.Uuid) {
                            page.backends.activateNetwork(row.model.ConnectionPath, row.model.DevicePath,
                                                          row.model.SpecificPath);
                        } else {
                            page.backends.joinNetwork(row.model.DevicePath, row.model.SpecificPath);
                        }
                    }
                }
            }

            Text {
                anchors.top: parent.top
                anchors.topMargin: 12
                anchors.horizontalCenter: parent.horizontalCenter
                visible: list.count === 0 || !page.backends.wifiOn
                text: !page.backends.wifiOn ? i18n("Wi-Fi выключен") : i18n("Нет доступных сетей")
                color: page.mutedColor
                font.pixelSize: 11
            }
        }
    }
}
