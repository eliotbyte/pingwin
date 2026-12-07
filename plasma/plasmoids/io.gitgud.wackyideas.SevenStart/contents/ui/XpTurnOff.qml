// SPDX-License-Identifier: GPL-2.0-or-later

// Windows XP's "Выключить компьютер" window (T23): Luna's log-off screen with
// its three buttons - Stand By, Turn Off, Restart. While PackageKit has
// updates prepared for the next boot, the Turn Off button carries Windows' own
// second line under its label, "Установка обновлений и выключение", and the
// update's shield: that click installs them and then shuts down (UPD-002).
// Windows XP's Start menu footer keeps its two buttons; the Turn Off one opens
// this window (XpStartMenu.qml's openTurnOff()).
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.sessions as Sessions
import org.aeroshell.style

Window {
    id: dialog

    // The SevenStart applet (main.qml): updatesReady and updateThenPower().
    property var plasmoidItem

    readonly property bool updatesReady: plasmoidItem !== undefined && plasmoidItem.updatesReady

    // The colours of the XP layout, as the Start menu reads them: the window is
    // drawn in the style's own colours too (ST-017, COL-003).
    readonly property var theme: ({
        top: Style.colours["start.xp.header2"],
        bottom: Style.colours["start.xp.footer2"],
        text: Style.colours["start.xp.footerText"]
    })

    flags: Qt.Dialog
    modality: Qt.ApplicationModal
    title: i18nc("Window title of the XP turn off window", "Turn Off Computer")
    width: 430
    height: 250
    // Windows XP's window is fixed-size; a binding of these to width would
    // loop (the clamp writes width back).
    minimumWidth: 430
    minimumHeight: 250
    maximumWidth: 430
    maximumHeight: 250

    Sessions.SessionManagement { id: session }

    function open() {
        visible = true;
        raise();
        requestActivate();
    }

    function shutDown(reboot) {
        visible = false;
        if (reboot) {
            session.requestReboot();
        } else {
            session.requestShutdown();
        }
    }

    // Windows closes such a window with Esc.
    Shortcut {
        sequences: ["Escape"]
        onActivated: dialog.visible = false
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: dialog.theme.top }
            GradientStop { position: 1.0; color: dialog.theme.bottom }
        }
    }

    // One button of the log-off screen: its icon, its label, and - only while
    // there are updates to install - the caption Windows puts under it.
    component Tile: Item {
        id: tile

        property string text
        property string caption: ""
        property var iconSource

        signal clicked()

        width: 124
        height: 140

        Rectangle {
            anchors.fill: parent
            radius: 5
            color: mouse.containsMouse ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.12)
            border { color: Qt.rgba(1, 1, 1, mouse.containsMouse ? 0.75 : 0.45); width: 1 }
        }
        Column {
            anchors { top: parent.top; topMargin: 10; horizontalCenter: parent.horizontalCenter }
            spacing: 5

            Kirigami.Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 48
                height: 48
                source: tile.iconSource
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: tile.text
                color: dialog.theme.text
                font { family: "Tahoma"; pixelSize: 12; bold: true }
            }
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: tile.caption !== ""
                spacing: 2

                Kirigami.Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 14
                    height: 14
                    source: "security-high"
                }
                Text {
                    width: tile.width - 8
                    text: tile.caption
                    color: dialog.theme.text
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    font { family: "Tahoma"; pixelSize: 10 }
                }
            }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: tile.clicked()
        }
    }

    Row {
        anchors { top: parent.top; topMargin: 36; horizontalCenter: parent.horizontalCenter }
        spacing: 16

        Tile {
            visible: session.canSuspend
            text: i18n("Stand By")
            iconSource: "system-suspend"
            onClicked: { dialog.visible = false; session.requestSuspend(); }
        }
        Tile {
            text: i18n("Turn Off Computer")
            iconSource: "system-shutdown"
            caption: dialog.updatesReady ? i18n("Install updates and shut down") : ""
            onClicked: {
                if (dialog.updatesReady) {
                    dialog.visible = false;
                    dialog.plasmoidItem.updateThenPower(false);
                } else {
                    dialog.shutDown(false);
                }
            }
        }
        Tile {
            visible: session.canReboot
            text: i18n("Restart")
            iconSource: "system-reboot"
            onClicked: dialog.shutDown(true)
        }
    }

    QQC2.Button {
        anchors { right: parent.right; bottom: parent.bottom; margins: 12 }
        text: i18n("Cancel")
        onClicked: dialog.visible = false
    }
}
