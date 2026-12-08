// SPDX-License-Identifier: GPL-2.0-or-later

// The month of Windows 11's notification centre: the month's name with the
// arrows that page through it, the week's days over it and the days of the
// month under them, today marked in the accent colour (NOTIF-003).
import QtQuick
import org.aeroshell.style

Item {
    id: calendar

    property color textColor: "#000000"
    property color mutedColor: "#5f5f5f"
    property color accentColor: "#0078d7"
    property color hoverColor: "#00000000"
    property int cellHeight: 32

    // The first day of the month that is shown; today when the window opens.
    property date shownMonth: new Date()

    signal monthChanged(date month)

    // The names of the months and the week's days come from the system's
    // language, as Windows' calendar's do; Qt.uiLanguage is the language the
    // session was started in, so a system whose LC_TIME is plain C still names
    // them in its own language rather than in English.
    readonly property var locale: Qt.uiLanguage && Qt.uiLanguage.length > 0
                                  ? Qt.locale(Qt.uiLanguage) : Qt.locale()
    readonly property date first: new Date(shownMonth.getFullYear(), shownMonth.getMonth(), 1)
    // Qt's day of week numbers Sunday as 0; the grid starts on the locale's
    // first day, as Windows' calendar does (Monday on a Russian system).
    readonly property int firstDay: locale.firstDayOfWeek
    readonly property int daysInMonth: new Date(shownMonth.getFullYear(), shownMonth.getMonth() + 1, 0).getDate()
    readonly property int leadingEmpty: (first.getDay() - firstDay + 7) % 7
    readonly property int rows: Math.ceil((leadingEmpty + daysInMonth) / 7)

    implicitHeight: header.height + weekDays.height + rows * cellHeight

    function shiftMonth(delta) {
        shownMonth = new Date(shownMonth.getFullYear(), shownMonth.getMonth() + delta, 1);
    }

    Item {
        id: header
        width: parent.width
        height: 36

        Text {
            anchors.left: parent.left
            anchors.leftMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            // Windows' calendar names the month on its own ("Декабрь 2026"),
            // not in the genitive a date would use ("декабря").
            text: calendar.locale.standaloneMonthName(calendar.shownMonth.getMonth())
                  + " " + calendar.shownMonth.getFullYear()
            color: calendar.textColor
            font.pixelSize: 12
            font.capitalization: Font.Capitalize
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Item {
                width: 28
                height: 28
                Rectangle {
                    anchors.fill: parent
                    radius: 4
                    color: calendar.hoverColor
                    opacity: previousMouse.containsMouse ? 1 : 0
                }
                Text {
                    anchors.centerIn: parent
                    text: "‹"
                    color: calendar.textColor
                    font.pixelSize: 16
                }
                MouseArea {
                    id: previousMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: calendar.shiftMonth(-1)
                }
            }
            Item {
                width: 28
                height: 28
                Rectangle {
                    anchors.fill: parent
                    radius: 4
                    color: calendar.hoverColor
                    opacity: nextMouse.containsMouse ? 1 : 0
                }
                Text {
                    anchors.centerIn: parent
                    text: "›"
                    color: calendar.textColor
                    font.pixelSize: 16
                }
                MouseArea {
                    id: nextMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: calendar.shiftMonth(1)
                }
            }
        }
    }

    Row {
        id: weekDays
        anchors.top: header.bottom
        width: parent.width
        height: 24

        Repeater {
            model: 7
            delegate: Text {
                required property int index
                width: calendar.width / 7
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                height: 24
                // The week's days from the locale's first day: "пн" first.
                text: calendar.locale.toString(new Date(2024, 0, 7 + ((calendar.firstDay + index) % 7)), "ddd")
                color: calendar.mutedColor
                font.pixelSize: 10
            }
        }
    }

    Grid {
        anchors.top: weekDays.bottom
        width: parent.width
        columns: 7

        Repeater {
            model: calendar.leadingEmpty + calendar.daysInMonth

            delegate: Item {
                required property int index
                readonly property int day: index - calendar.leadingEmpty + 1
                readonly property date date: new Date(calendar.shownMonth.getFullYear(),
                                                     calendar.shownMonth.getMonth(), day)
                readonly property bool isToday: {
                    const now = new Date();
                    return day > 0 && now.getFullYear() === calendar.shownMonth.getFullYear()
                        && now.getMonth() === calendar.shownMonth.getMonth()
                        && now.getDate() === day;
                }
                width: calendar.width / 7
                height: calendar.cellHeight
                visible: day > 0

                Rectangle {
                    anchors.centerIn: parent
                    width: 26
                    height: 26
                    radius: 13
                    color: parent.isToday ? calendar.accentColor : "transparent"
                }
                Text {
                    anchors.centerIn: parent
                    text: parent.day > 0 ? parent.day : ""
                    color: parent.isToday ? "white" : calendar.textColor
                    font.pixelSize: 11
                }
            }
        }
    }
}
