// SPDX-License-Identifier: GPL-2.0-or-later

// One notification of the centre (NOTIF-002): the program's icon and name, the
// title, the text, a picture if it brought one, up to three action buttons and
// - when the program takes an answer - a field to type it in. The cross closes
// it, a click on the card opens the program (its default action).
import QtQuick
import org.kde.kirigami as Kirigami
import org.aeroshell.style

Rectangle {
    id: card

    property string applicationName: ""
    property string applicationIconName: ""
    property string iconName: ""
    property string summary: ""
    property string body: ""
    property string image: ""
    property string time: ""
    property var actions: []
    property bool hasReply: false
    property string replyPlaceholderText: ""
    property int notificationId: 0

    property color cardColor: "#ffffff"
    property color textColor: "#000000"
    property color mutedColor: "#5f5f5f"
    property color hoverColor: "#00000000"
    property color accentColor: "#0078d7"
    property color borderColor: "#00000000"

    signal dismissed()
    signal activated()
    signal actionInvoked(string actionName)
    signal replied(string text)

    radius: 4
    color: cardMouse.containsMouse ? hoverColor : cardColor
    border.width: borderColor.a > 0 ? 1 : 0
    border.color: borderColor

    implicitHeight: content.implicitHeight + 20

    MouseArea {
        id: cardMouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: card.activated()
    }

    Column {
        id: content
        x: 10
        width: parent.width - 20 - (picture.visible ? picture.width + 8 : 0)
        y: 10
        spacing: 4

        // The program's name over the title, with its icon - Windows' own order.
        Row {
            spacing: 6
            height: 16
            Kirigami.Icon {
                width: 16
                height: 16
                anchors.verticalCenter: parent.verticalCenter
                source: card.applicationIconName.length > 0 ? card.applicationIconName : card.iconName
                visible: card.applicationIconName.length > 0 || card.iconName.length > 0
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: card.applicationName
                color: card.mutedColor
                font.pixelSize: 10
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: card.time
                color: card.mutedColor
                font.pixelSize: 10
                visible: text.length > 0
            }
        }

        Text {
            width: parent.width
            text: card.summary
            color: card.textColor
            font.pixelSize: 12
            font.weight: Font.DemiBold
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }
        Text {
            width: parent.width
            text: card.body
            color: card.textColor
            font.pixelSize: 11
            opacity: 0.85
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            visible: text.length > 0
        }

        // NOTIF-002's up to three action buttons.
        Row {
            spacing: 6
            visible: card.actions.length > 0
            Repeater {
                model: card.actions
                delegate: Rectangle {
                    required property var modelData
                    width: actionText.implicitWidth + 20
                    height: 26
                    radius: 4
                    color: actionMouse.containsMouse ? Qt.rgba(card.accentColor.r, card.accentColor.g,
                                                              card.accentColor.b, 0.12) : "transparent"
                    Text {
                        id: actionText
                        anchors.centerIn: parent
                        text: modelData.label
                        color: card.accentColor
                        font.pixelSize: 11
                    }
                    MouseArea {
                        id: actionMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: card.actionInvoked(modelData.name)
                    }
                }
            }
        }

        // NOTIF-002's field to answer in.
        Row {
            width: parent.width
            spacing: 6
            visible: card.hasReply
            Rectangle {
                width: parent.width - send.width - 6
                height: 28
                radius: 4
                color: "transparent"
                border.width: 1
                border.color: Qt.rgba(card.textColor.r, card.textColor.g, card.textColor.b, 0.25)
                TextInput {
                    id: replyField
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    verticalAlignment: TextInput.AlignVCenter
                    color: card.textColor
                    font.pixelSize: 11
                    clip: true
                    onAccepted: if (text.length > 0) {
                        card.replied(text);
                        text = "";
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 8
                    text: card.replyPlaceholderText.length > 0 ? card.replyPlaceholderText : i18n("Ответить")
                    color: card.mutedColor
                    font.pixelSize: 11
                    visible: replyField.text.length === 0
                }
            }
            Rectangle {
                id: send
                width: sendText.implicitWidth + 20
                height: 28
                radius: 4
                color: Qt.rgba(card.accentColor.r, card.accentColor.g, card.accentColor.b, 0.12)
                Text {
                    id: sendText
                    anchors.centerIn: parent
                    text: i18n("Отправить")
                    color: card.accentColor
                    font.pixelSize: 11
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: if (replyField.text.length > 0) {
                        card.replied(replyField.text);
                        replyField.text = "";
                    }
                }
            }
        }
    }

    // The picture a notification brings (NOTIF-002).
    Image {
        id: picture
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.top: parent.top
        anchors.topMargin: 10
        width: 48
        height: 48
        fillMode: Image.PreserveAspectCrop
        source: card.image
        visible: card.image.length > 0 && status === Image.Ready
        sourceSize.width: 96
        sourceSize.height: 96
    }

    // The cross that closes it.
    Item {
        anchors.right: parent.right
        anchors.top: parent.top
        width: 24
        height: 24
        visible: !picture.visible
        Rectangle {
            anchors.fill: parent
            radius: 4
            color: card.hoverColor
            opacity: closeMouse.containsMouse ? 1 : 0
        }
        Text {
            anchors.centerIn: parent
            text: "✕"
            color: card.mutedColor
            font.pixelSize: 10
        }
        MouseArea {
            id: closeMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: card.dismissed()
        }
    }
}
