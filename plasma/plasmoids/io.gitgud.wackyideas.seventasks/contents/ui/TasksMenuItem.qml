/*
    SPDX-FileCopyrightText: 2012-2016 Eike Hein <hein@kde.org>
    SPDX-FileCopyrightText: 2016 Kai Uwe Broulik <kde@privat.broulik.de>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid

import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents

import org.kde.taskmanager as TaskManager

import "code/layoutmetrics.js" as LayoutManager
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg
import org.aeroshell.style

Item {
    id: tasksMenuItem

    signal clicked

    property var iconSource: ""
    property var menuText: ""
    property bool selected: false
    property QtObject wrapperItem: tasksMenuItem.parent

    // The dark jump lists of 7, 10 and 11 (T19, T20).
    readonly property bool darkChrome: Style.dark && (Style.family === "7" || Style.family === "10" || Style.family === "11")

    onSelectedChanged: {
        if(selected) {
            toolTipTimer.start()
        } else {
            toolTipTimer.stop();
            toolTip.hideToolTip();
        }
    }

    KSvg.FrameSvgItem {
        id: texture
        z: -1
        anchors.fill: parent
        imagePath: Qt.resolvedUrl("svgs/jumplistitem.svg")
        prefix: "hover"
        // Dark styles wash the row flat: the jump list's highlight is light art.
        visible: !darkChrome && (tasksMA.containsMouse || selected) && parent.enabled
        opacity: selected ? 1.0 : 0.6
    }
    Rectangle {
        z: -1
        anchors.fill: parent
        // A dark style's highlight is a flat wash, not the light hover art -
        // and only under the pointer, as in the light style: a row with no
        // highlight must not look like a button of its own. 7's wash is the
        // Aero one, 10's and 11's the grey Windows uses in the dark (T20).
        visible: tasksMenuItem.darkChrome && (tasksMA.containsMouse || selected) && parent.enabled
        color: Style.family === "7" ? "#2affffff" : "#1fffffff"
        opacity: texture.opacity
    }
    Timer {
        id: toolTipTimer
        interval: Kirigami.Units.longDuration*2
        onTriggered: {
            toolTip.showToolTip();
        }
    }
    PlasmaCore.ToolTipArea {
        id: toolTip

        anchors {
            fill: parent
        }

        active: menuTitle.truncated
        interactive: false

        mainText: menuTitle.text
    }

    MouseArea {
        id: tasksMA
        z: 1
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        enabled: !tasksMenu.sliderAnimation.running
        onClicked: {
            tasksMenu.setCurrentItem(wrapperItem);
            tasksMenuItem.clicked();
            tasksMenu.closeMenu();
        }
        onPositionChanged: {
            tasksMenu.setCurrentItem(wrapperItem);
        }

        onEntered: {
            tasksMenu.setCurrentItem(wrapperItem);
            //tasksMenu.clearIndices();
        }
        onExited: {
            tasksMenu.clearIndices();
        }
    }
    Kirigami.Icon {
        id: menuIcon
        z: -1
        anchors {
            left: parent.left
            top: parent.top
            topMargin: Kirigami.Units.smallSpacing/2
            leftMargin: Kirigami.Units.smallSpacing/2
            verticalCenter: parent.verticalCenter
        }
        width: Kirigami.Units.iconSizes.small
        height: width
        opacity: parent.enabled ? 1 : 0.5
        source: iconSource
        active: false
        //enabled: parent.enabled || tasksMenu.sliderAnimation.running
    }
    PlasmaComponents.Label {
        id: menuTitle
        z: -1
        anchors {
            left: menuIcon.right
            right: parent.right
            leftMargin: Kirigami.Units.smallSpacing
            rightMargin: Kirigami.Units.smallSpacing*2
        }
        height: parent.height
        text: menuText
        font.pointSize: 9 //9.3
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignLeft
        verticalAlignment: Text.AlignVCenter
        opacity: parent.enabled ? 1 : 0.75
        color: (Style.dark && (Style.family === "7" || Style.family === "10" || Style.family === "11"))
                   ? (Style.family === "7" ? "#f0f0f0" : "#ffffff") : "black"
        style: Text.Sunken
        styleColor: "transparent"
    }
    PlasmaComponents.Label {
        id: menuTitle_highlight
        z: -1
        anchors {
            left: menuIcon.right
            right: parent.right
            leftMargin: Kirigami.Units.smallSpacing
            rightMargin: Kirigami.Units.smallSpacing*2
        }
        height: parent.height
        text: menuText
        font.pointSize: 9 //9.3
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignLeft
        verticalAlignment: Text.AlignVCenter
        opacity: 0.66
        color: "transparent"
        style: Text.Sunken
        styleColor: "transparent"
    }
}
