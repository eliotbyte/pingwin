// SPDX-License-Identifier: GPL-2.0-or-later

// The Windows XP Start menu (Luna Blue): user header, programs on white,
// places on light blue, Log Off / Turn Off at the bottom. Sizes and colours
// from docs/research/xp-luna.md; everything is drawn here.
pragma ComponentBehavior: Bound

import QtQuick
import QtCore
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.private.kicker as Kicker
import org.kde.plasma.private.sessions as Sessions
import org.kde.coreaddons as KCoreAddons
import org.kde.kirigami as Kirigami
import org.aeroshell.style

PlasmaCore.Dialog {
    id: menu

    required property var plasmoidItem
    required property var favorites
    required property Item button

    property bool allPrograms: false
    property bool searching: searchField.text.length > 0

    readonly property string uiFont: "Tahoma"

    // The colours of this layout, from the style (ST-017, COL-003): every
    // styles/*.json describes the two-column menu's own colours as
    // "start.xp.*", so XP's menu in another style is drawn in that style's
    // colours and no colour of a style lives in this file. In the XP style
    // they are the measured Luna ones (light and dark).
    readonly property var theme: ({
        body: Style.colours["start.xp.body"],
        header: [Style.colours["start.xp.header0"], Style.colours["start.xp.header1"],
                 Style.colours["start.xp.header2"], Style.colours["start.xp.header3"],
                 Style.colours["start.xp.header4"], Style.colours["start.xp.header5"]],
        headerText: Style.colours["start.xp.headerText"],
        avatarFrame: Style.colours["start.xp.avatarFrame"],
        separator: Style.colours["start.xp.separator"],
        shadow: Style.colours["start.xp.shadow"],
        panelBg: Style.colours["start.xp.panel"],
        fieldBg: Style.colours["start.xp.field"],
        fieldBorder: Style.colours["start.xp.fieldBorder"],
        itemText: Style.colours["start.xp.text"],
        hover: Style.colours["start.xp.hover"],
        hoverText: Style.colours["start.xp.hoverText"],
        arrow: Style.colours["start.xp.arrow"],
        placesBg: Style.colours["start.xp.places"],
        placesDivider: Style.colours["start.xp.placesDivider"],
        placesLine: Style.colours["start.xp.placesLine"],
        placesText: Style.colours["start.xp.placesText"],
        footer: [Style.colours["start.xp.footer0"], Style.colours["start.xp.footer1"],
                 Style.colours["start.xp.footer2"]],
        footerText: Style.colours["start.xp.footerText"],
        accentLine: Style.colours["start.xp.accentLine"]
    })

    location: PlasmaCore.Types.Floating
    flags: Qt.WindowStaysOnTopHint
    hideOnWindowDeactivate: true
    appletInterface: plasmoidItem
    backgroundHints: PlasmaCore.Types.NoBackground
    title: "aeroshell-menurepresentation"

    function place() {
        const pos = button.mapToGlobal(0, 0);
        x = pos.x;
        y = pos.y - height;
    }

    onVisibleChanged: {
        if (visible) {
            allPrograms = false;
            searchField.text = "";
            place();
            requestActivate();
            searchField.forceActiveFocus();
        }
    }
    onHeightChanged: place()

    function run(command) {
        executable.connectSource(command);
        menu.visible = false;
    }
    function openFolder(location) {
        Qt.openUrlExternally(location);
        menu.visible = false;
    }

    mainItem: Rectangle {
        id: body
        width: 380
        height: 478
        color: menu.theme.body
        topLeftRadius: 8
        topRightRadius: 8

        focus: true
        Keys.onEscapePressed: menu.visible = false

        KCoreAddons.KUser { id: kuser }
        Sessions.SessionManagement { id: session }
        Plasma5Support.DataSource {
            id: executable
            engine: "executable"
            connectedSources: []
            onNewData: sourceName => disconnectSource(sourceName)
        }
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
        Kicker.RunnerModel {
            id: runnerModel
            appletInterface: menu.plasmoidItem
            favoritesModel: menu.favorites
            mergeResults: true
        }

        // ---- user header ----
        Rectangle {
            id: header
            x: 0
            width: parent.width
            height: 64
            topLeftRadius: 8
            topRightRadius: 8
            gradient: Gradient {
                GradientStop { position: 0.0; color: menu.theme.header[0] }
                GradientStop { position: 0.03; color: menu.theme.header[1] }
                GradientStop { position: 0.07; color: menu.theme.header[2] }
                GradientStop { position: 0.2; color: menu.theme.header[3] }
                GradientStop { position: 0.55; color: menu.theme.header[4] }
                GradientStop { position: 1.0; color: menu.theme.header[5] }
            }

            Rectangle {
                x: 7; y: 7
                width: 52; height: 52
                radius: 3
                color: menu.theme.avatarFrame
                border { color: menu.theme.headerText; width: 2 }
                Image {
                    id: face
                    anchors { fill: parent; margins: 2 }
                    source: kuser.faceIconUrl
                    sourceSize: Qt.size(48, 48)
                    visible: status === Image.Ready
                }
                Kirigami.Icon {
                    anchors { fill: parent; margins: 2 }
                    source: "user-identity"
                    visible: !face.visible
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                x: 68
                width: parent.width - x - 8
                elide: Text.ElideRight
                text: kuser.fullName || kuser.loginName
                color: menu.theme.headerText
                style: Text.Raised
                styleColor: menu.theme.shadow
                font { family: "Franklin Gothic Medium"; pixelSize: 19; bold: true }
            }
        }

        // The orange line under the header.
        Rectangle {
            id: accent
            anchors.top: header.bottom
            x: 2
            width: parent.width - 4
            height: 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: menu.theme.separator }
                GradientStop { position: 0.5; color: menu.theme.accentLine }
                GradientStop { position: 1.0; color: menu.theme.separator }
            }
        }

        // ---- programs ----
        Rectangle {
            id: left
            anchors { top: accent.bottom; bottom: footer.top }
            x: 2
            width: 188
            color: menu.theme.panelBg

            PlasmaComponents.TextField {
                id: searchField
                visible: Plasmoid.configuration.showSearch
                anchors { top: parent.top; left: parent.left; right: parent.right; margins: 4 }
                height: visible ? 24 : 0
                placeholderText: i18n("Search programs and files")
                font { family: menu.uiFont; pixelSize: 12 }
                background: Rectangle {
                    color: menu.theme.fieldBg
                    border { color: menu.theme.fieldBorder; width: 1 }
                }
                onTextChanged: {
                    runnerModel.query = text;
                }
            }
            ListView {
                anchors { top: searchField.visible ? searchField.bottom : parent.top; left: parent.left; right: parent.right; bottom: menu.searching ? parent.bottom : allRow.top; margins: 4 }
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: menu.searching ? (runnerModel.count > 0 ? runnerModel.modelForRow(0) : null)
                                      : (menu.allPrograms ? (programs.count > 0 ? programs.modelForRow(0) : null) : menu.favorites)
                PlasmaComponents.ScrollBar.vertical: PlasmaComponents.ScrollBar {}

                delegate: XpStartItem {
                    required property int index
                    required property var model
                    width: ListView.view.width
                    height: menu.searching ? 32 : (menu.allPrograms ? 24 : (menu.plasmoidItem.startLargeIcons ? 40 : 24))
                    iconSize: menu.searching ? 24 : (menu.allPrograms ? 16 : (menu.plasmoidItem.startLargeIcons ? 32 : 16))
                    icon: model.decoration
                    text: model.display
                    textColor: menu.theme.itemText
                    onClicked: {
                        if (menu.searching) {
                            const results = runnerModel.modelForRow(0);
                            if (results && results.trigger) {
                                results.trigger(index, "", null);
                            }
                        } else {
                            ListView.view.model.trigger(index, "", null);
                        }
                        menu.visible = false;
                    }
                }
            }

            Rectangle {
                anchors { bottom: allRow.top; horizontalCenter: parent.horizontalCenter }
                width: parent.width - 16
                height: 1
                color: menu.theme.placesDivider
            }
            XpStartItem {
                id: allRow
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 4 }
                visible: !menu.searching
                height: 30
                centered: true
                bold: true
                textColor: menu.theme.itemText
                text: menu.allPrograms ? i18n("Back") : i18n("All Programs")
                arrow: menu.allPrograms ? "◀" : "▶"
                onClicked: menu.allPrograms = !menu.allPrograms
            }
        }

        // ---- places ----
        Rectangle {
            anchors { top: accent.bottom; bottom: footer.top; left: left.right; right: parent.right; rightMargin: 2 }
            color: menu.theme.placesBg
            Rectangle { width: 1; height: parent.height; color: menu.theme.placesLine }

            Column {
                anchors { fill: parent; margins: 4 }

                component Place: XpStartItem {
                    width: parent.width
                    height: 30
                    iconSize: 24
                    textColor: menu.theme.placesText
                }
                component Separator: Item {
                    width: parent.width
                    height: 8
                    Rectangle { anchors.centerIn: parent; width: parent.width - 20; height: 1; color: menu.theme.placesLine }
                }

                Place { bold: true; icon: "folder-documents"; text: i18n("My Documents"); onClicked: menu.openFolder(StandardPaths.writableLocation(StandardPaths.DocumentsLocation)) }
                Place { bold: true; icon: "folder-pictures"; text: i18n("My Pictures"); onClicked: menu.openFolder(StandardPaths.writableLocation(StandardPaths.PicturesLocation)) }
                Place { bold: true; icon: "folder-music"; text: i18n("My Music"); onClicked: menu.openFolder(StandardPaths.writableLocation(StandardPaths.MusicLocation)) }
                Place { bold: true; icon: "computer"; text: i18n("My Computer"); onClicked: menu.openFolder("file:///") }
                Separator {}
                Place { icon: "preferences-system"; text: i18n("Control Panel"); onClicked: menu.run("systemsettings") }
                Place { icon: "printer"; text: i18n("Printers and Faxes"); onClicked: menu.run("systemsettings kcm_printer_manager") }
                Separator {}
                Place { icon: "help-browser"; text: i18n("Help and Support"); onClicked: menu.openFolder("https://docs.kde.org/") }
                Place { icon: "system-run"; text: i18n("Run..."); onClicked: menu.run("krunner") }
            }
        }

        // ---- log off / turn off ----
        Rectangle {
            id: footer
            anchors.bottom: parent.bottom
            width: parent.width
            height: 41
            gradient: Gradient {
                GradientStop { position: 0.0; color: menu.theme.footer[0] }
                GradientStop { position: 0.45; color: menu.theme.footer[1] }
                GradientStop { position: 1.0; color: menu.theme.footer[2] }
            }

            component PowerButton: XpStartItem {
                height: 30
                width: implicitWidth
                iconSize: 24
                textColor: menu.theme.footerText
            }

            Row {
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                spacing: 10
                PowerButton { icon: "system-log-out"; text: i18n("Log Off"); onClicked: { menu.visible = false; session.requestLogout(); } }
                PowerButton { icon: "system-shutdown"; text: i18n("Turn Off Computer"); onClicked: { menu.visible = false; menu.plasmoidItem.runPowerAction(); } }
            }
        }
    }
}
