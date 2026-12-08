/*
    Copyright (C) 2011  Martin Gräßlin <mgraesslin@kde.org>
    Copyright (C) 2012  Gregor Taetzner <gregor@freenet.de>
    Copyright 2014 Sebastian Kügler <sebas@kde.org>
    Copyright (C) 2015-2018  Eike Hein <hein@kde.org>

    This program is free software; you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation; either version 2 of the License, or
    (at your option) any later version.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    GNU General Public License for more details.

    You should have received a copy of the GNU General Public License along
    with this program; if not, write to the Free Software Foundation, Inc.,
    51 Franklin Street, Fifth Floor, Boston, MA 02110-1301 USA.
*/

//This is the generic item delegate used by FavoritesView, RecentlyUsedView and SearchView. 

import QtQuick 2.0
import org.kde.plasma.plasmoid
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.draganddrop 2.0

import org.kde.kirigami as Kirigami
import org.aeroshell.style
import org.kde.ksvg as KSvg

import "code/tools.js" as Tools

Item {
    id: listItem

    enabled: !model.disabled && !(model.display === "")
    visible: !(model.display === "")
    width: parentLayout.width
    implicitHeight: model.display === "" ? 0 : ((Kirigami.Units.smallSpacing / (small ? 2 : 1)) + Math.max(elementIcon.height, titleElement.implicitHeight) + (small ? 1 : 0))

    property int pressX: -1
    property int pressY: -1
    signal reset
    signal addBreadcrumb(var model, string title)

    property alias toolTip: toolTip
    property alias toolTipTimer: toolTipTimer
	property bool smallIcon: true
    readonly property int itemIndex: model.index
    readonly property string url: model.url || ""
    readonly property var decoration: model.decoration || ""

    property bool dropEnabled: false
    property bool appView: false
    property bool modelChildren: model.hasChildren || false
    property bool isCurrent: parentLayout.childItem === listItem;
    property bool showAppsByName: Plasmoid.configuration.showAppsByName

    property bool hasActionList: ((model.favoriteId !== null)
        || (("hasActionList" in model) && (model.hasActionList === true)))
    property bool expanded: listItem.parentLayout.delegateItem.expanded
    property var childModel
    property var listView
    property var parentLayout

    // Windows' right click on a program (ST-008, T54): the same menu of the
    // style every other row of the menus opens (StartProgramMenu.qml).
    function openProgramMenu(x, y) {
        const pos = listItem.mapToGlobal(x === undefined ? 0 : x, y === undefined ? 0 : y);
        kicker.openProgramMenu(listItem, pos.x, pos.y, {
            favoriteId: model.favoriteId,
            url: listItem.url,
            name: model.display,
            icon: model.decoration,
            launch: function() { listItem.activate(); },
            frequent: false
        });
    }

    function activate() {
        var view = listView;

        if (model.hasChildren) {
            childModel = view.model.modelForRow(index);
            listItem.expanded = !listItem.expanded;
        } else {
            childModel.trigger(model.index, "", null);
            listItem.reset();
            Plasmoid.expanded = false;
        }
    }

    KSvg.FrameSvgItem {
        id: newHighlight

        anchors.fill: background

        imagePath: Qt.resolvedUrl("svgs/menuitem.svg")
        prefix: "new"

        visible: model?.isNewlyInstalled ?? false

        Rectangle {
            anchors.fill: parent

            color: Style.colours["start.seven.newHighlight"]

            visible: listItem.smallIcon
        }
    }

    KSvg.FrameSvgItem {
        id: background
        imagePath: Qt.resolvedUrl("svgs/menuitem.svg")
        prefix: "hover"
        // As KickoffItem: dark 7 uses a flat wash, not the light Aero art (T19).
        visible: !(Style.family === "7" && Style.dark)
        opacity: {
            if(ma.containsMouse) return 1;
            if(listItem.parentLayout.childIndex === model.index) return 0.5;
            return 0;
        }
        anchors {
            fill: parent
            leftMargin: listItem.smallIcon ? Kirigami.Units.smallSpacing/2+1 : Kirigami.Units.smallSpacing
            rightMargin: listItem.smallIcon ? Kirigami.Units.smallSpacing/2+1 : Kirigami.Units.smallSpacing

        }
    }

    Rectangle {
        anchors.fill: background
        color: Style.colours["start.seven.itemHover"]
        visible: Style.family === "7" && Style.dark
        opacity: background.opacity
    }

    Kirigami.Icon {
        id: elementIcon

        anchors {
            left: parent.left
            leftMargin: Kirigami.Units.largeSpacing*3
            verticalCenter: parent.verticalCenter
        }
		width: smallIcon ? Kirigami.Units.iconSizes.small : Kirigami.Units.iconSizes.medium
        height: width

        animated: false

        source: model.decoration
    }

    PlasmaComponents.Label {
        id: titleElement

        y: Math.round((parent.height - titleElement.height - ( (subTitleElement.text != "") ? subTitleElement.implicitHeight : 0) ) / 2)
        anchors {
            left: elementIcon.right
            right: parent.right
            leftMargin: Kirigami.Units.mediumSpacing-1
            rightMargin: Kirigami.Units.smallSpacing * 2
        }
        height: implicitHeight //undo PC2 height override, remove when porting to PC3
        // TODO: games should always show the by name!
        text: model.display
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignLeft
        color: Style.colours["start.seven.text"]
    }

    PlasmaComponents.Label {
        id: subTitleElement

        anchors {
            left: titleElement.left
            right: parent.right
            top: titleElement.bottom
        }
        height: implicitHeight
        color: Style.colours["start.seven.text"]
        text: ""//model.description || ""
        opacity: listItem.isCurrent ? 0.8 : 0.6
        font: Kirigami.Theme.smallFont
        elide: Text.ElideMiddle
        horizontalAlignment: Text.AlignLeft
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Menu) {
            event.accepted = true;
            openProgramMenu();
        } else if ((event.key === Qt.Key_Enter || event.key === Qt.Key_Return)) {
            event.accepted = true;
            listItem.activate();
        }
    }
    PlasmaCore.ToolTipArea {
        id: toolTip

        anchors.fill: parent
        active: titleElement.truncated
        interactive: false
        mainText: model.display
        location: {
            var result = PlasmaCore.Types.Floating
            if(ma.containsMouse) result |= PlasmaCore.Types.Desktop;
            return result;
        }

    }

    onIsCurrentChanged: {
        if(isCurrent && !ma.containsMouse) {
            toolTipTimer.start();
        } else {
            toolTipTimer.stop();
            toolTip.hideImmediately();
        }
    }
    Timer {
        id: toolTipTimer
        interval: Kirigami.Units.longDuration*2
        onTriggered: {
            toolTip.showToolTip();
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onEntered: {
            if(listItem.parentLayout.childItem && listItem.parentLayout.childItem === listItem) {
                listItem.parentLayout.childItem.toolTipTimer.stop();
                listItem.parentLayout.childItem.toolTip.hideToolTip();
            }
            listItem.parentLayout.childItem = listItem;
            Qt.callLater(() => toolTipTimer.start());
        }
        onExited: {
            toolTipTimer.stop();
            toolTip.hideToolTip();
            listItem.parentLayout.childItem = null;
            listItem.pressX = -1;
            listItem.pressY = -1;
        }
        onPressed: mouse => {
            if(mouse.button === Qt.LeftButton) {
                listItem.pressX = mouse.x;
                listItem.pressY = mouse.y;
            }

        }
        onPositionChanged: mouse => {
                if(listItem.pressX != -1 && model.url && dragHelper.isDrag(listItem.pressX, listItem.pressY, mouse.x, mouse.y)) {
                    kicker.dragSource = listItem;
                    dragHelper.dragIconSize = Kirigami.Units.iconSizes.small;
                    dragHelper.startDrag(kicker, model.url, model.decoration);
                }
        }
        onReleased: mouse => {
            if(mouse.button === Qt.LeftButton) {
                if (mouse.source == Qt.MouseEventSynthesizedByQt) {
                    positionChanged(mouse);
                }
                listItem.pressX = -1;
                listItem.pressY = -1;
            }
        }
        onClicked: mouse => {
            if(mouse.button === Qt.LeftButton) {
                listItem.activate();
                root.visible = false;
            } else if(mouse.button === Qt.RightButton) {
                listItem.openProgramMenu(mouse.x, mouse.y);
            }
        }

    }
}
