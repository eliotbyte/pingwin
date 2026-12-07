// SPDX-License-Identifier: LGPL-2.1-or-later

// The XP and 7 faces of the colour window (T32, COL-007). Windows XP shows
// "Display Properties > Appearance > Color scheme": the Luna schemes and a
// colour of one's own. Windows 7 shows "Window Color and Appearance": sixteen
// samples, "Enable transparency", the "Color intensity" slider and, folded
// away, "Show color mixer" with Hue, Saturation and Brightness.
//
// Every change is written at once (Colour, COL-004) and the preview beside the
// controls takes it at the same time; "Cancel" puts back what the window opened
// with, as Windows' does (both faces have OK / Cancel; XP also Apply).
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Layouts
import QtQuick.Window

import org.aeroshell.style

Item {
    id: view

    // The window; set by its Loader.
    property var dialog

    readonly property bool xp: Style.family === "xp"
    // XP's property sheet is Luna cream, 7's window is white; both from the
    // style's own colours (COL-003).
    readonly property color faceColour: xp ? Style.colours["start.background"] : Style.colours["start.seven.panel"]
    readonly property color textColour: Style.colours["start.text"]
    readonly property color accentColour: Style.colours["start.tile"]
    readonly property color borderColour: xp ? "#919b9c" : Style.colours["start.seven.separator"]

    implicitWidth: xp ? 400 : 460
    implicitHeight: column.implicitHeight + 24

    // The Luna schemes Windows XP offers. Ours follow the style's colour
    // inputs; only Luna Blue's artwork is in the tree (see the report), so the
    // olive and silver entries move the accent, not the Luna bitmaps.
    readonly property var xpSchemes: [
        { label: i18n("Default (Blue)"), accent: "#215dc6" },
        { label: i18n("Olive Green"), accent: "#7e8a5b" },
        { label: i18n("Silver"), accent: "#b7b7c8" }
    ]

    function schemeIndex() {
        for (let i = 0; i < xpSchemes.length; ++i) {
            if (xpSchemes[i].accent === Colour.accent) {
                return i;
            }
        }
        // No colour of the person's own: Luna Blue is the installed scheme,
        // in the dark mode too (its accent is the style's, not a choice).
        return Colour.accentChosen ? -1 : 0;
    }

    function sync() {
        // XP's list and 7's sliders show what is in force.
        if (xp) {
            schemeBox.currentIndex = schemeIndex();
        } else {
            mixHue.value = Math.round(Qt.colorEqual(Colour.accent, "transparent") ? 0 : view.hueOf(Colour.accent));
            mixSaturation.value = view.saturationOf(Colour.accent);
            mixBrightness.value = view.brightnessOf(Colour.accent);
        }
    }

    // QML's colour type has hsvHue (0..360, -1 for greys), hsvSaturation and
    // hsvValue (0..1).
    function hueOf(name) {
        const c = Qt.color(name);
        return c.hsvHue < 0 ? 0 : c.hsvHue;
    }
    function saturationOf(name) {
        return Math.round(Qt.color(name).hsvSaturation * 100);
    }
    function brightnessOf(name) {
        return Math.round(Qt.color(name).hsvValue * 100);
    }

    ColumnLayout {
        id: column
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        // ---- XP: the group box "Color scheme" of the Appearance tab ----
        Rectangle {
            visible: view.xp
            Layout.fillWidth: true
            implicitHeight: xpColumn.implicitHeight + 20
            color: "transparent"
            border.color: view.borderColour
            border.width: 1
            radius: 2

            ColumnLayout {
                id: xpColumn
                anchors.fill: parent
                anchors.margins: 9
                anchors.topMargin: 16
                spacing: 6

                Text {
                    text: i18n("Window and buttons")
                    color: view.textColour
                    font.pixelSize: 12
                }
                QQC2.ComboBox {
                    id: schemeBox
                    Layout.fillWidth: true
                    model: view.xpSchemes.map(function (s) { return s.label })
                    displayText: currentIndex >= 0 ? view.xpSchemes[currentIndex].label
                                                   : i18n("Custom color")
                    onActivated: function (index) {
                        Colour.setAccentColour(view.xpSchemes[index].accent);
                    }
                }
                RowLayout {
                    QQC2.Button {
                        text: i18n("Custom color…")
                        onClicked: colourDialog.open()
                    }
                    Item { Layout.fillWidth: true }
                }
            }
            // The group box's own title, on its top border, as Luna draws it.
            Text {
                x: 10
                y: -8
                text: i18n("Color scheme")
                color: view.textColour
                font.pixelSize: 12
                padding: 2
                Rectangle {
                    anchors.fill: parent
                    z: -1
                    color: view.faceColour
                }
            }
        }

        // ---- 7: the sixteen samples ----
        ColumnLayout {
            visible: !view.xp
            Layout.fillWidth: true
            spacing: 6

            Text {
                Layout.fillWidth: true
                text: i18n("Click a color to change the window borders, Start menu, and taskbar.")
                color: view.textColour
                font.pixelSize: 12
                wrapMode: Text.Wrap
            }
            Grid {
                columns: 8
                spacing: 4
                Repeater {
                    model: Colour.samplesSeven
                    delegate: Rectangle {
                        required property string modelData
                        width: 30
                        height: 30
                        radius: 3
                        color: modelData
                        border.width: Qt.colorEqual(Colour.accent, modelData) ? 2 : 1
                        border.color: Qt.colorEqual(Colour.accent, modelData) ? view.textColour : "#8a8a8a"
                        MouseArea {
                            anchors.fill: parent
                            onClicked: Colour.setAccentColour(modelData)
                        }
                    }
                }
            }
            QQC2.CheckBox {
                text: i18n("Enable transparency")
                checked: Colour.transparency
                onToggled: Colour.setTransparency(checked)
                palette.windowText: view.textColour
            }
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: i18n("Color intensity:")
                    color: view.textColour
                    font.pixelSize: 12
                }
                QQC2.Slider {
                    id: intensitySlider
                    Layout.fillWidth: true
                    from: 0
                    to: 100
                    value: Math.round(Colour.intensity * 100)
                    onMoved: Colour.setIntensity(value / 100)
                }
                Text {
                    text: intensitySlider.value
                    color: view.textColour
                    font.pixelSize: 12
                    Layout.preferredWidth: 28
                }
            }
            // "Show color mixer", folded away as in Windows 7: Hue,
            // Saturation and Brightness move the accent itself.
            QQC2.CheckBox {
                id: mixerBox
                text: i18n("Show color mixer")
                palette.windowText: view.textColour
            }
            GridLayout {
                visible: mixerBox.checked
                Layout.fillWidth: true
                columns: 3
                columnSpacing: 8
                rowSpacing: 2
                Text { text: i18n("Hue:"); color: view.textColour; font.pixelSize: 12 }
                QQC2.Slider {
                    id: mixHue
                    Layout.fillWidth: true
                    from: 0
                    to: 100
                    onMoved: Colour.setAccentFromHsv(mixHue.value, mixSaturation.value, mixBrightness.value)
                }
                Text { text: mixHue.value; color: view.textColour; font.pixelSize: 12 }
                Text { text: i18n("Saturation:"); color: view.textColour; font.pixelSize: 12 }
                QQC2.Slider {
                    id: mixSaturation
                    Layout.fillWidth: true
                    from: 0
                    to: 100
                    onMoved: Colour.setAccentFromHsv(mixHue.value, mixSaturation.value, mixBrightness.value)
                }
                Text { text: mixSaturation.value; color: view.textColour; font.pixelSize: 12 }
                Text { text: i18n("Brightness:"); color: view.textColour; font.pixelSize: 12 }
                QQC2.Slider {
                    id: mixBrightness
                    Layout.fillWidth: true
                    from: 0
                    to: 100
                    onMoved: Colour.setAccentFromHsv(mixHue.value, mixSaturation.value, mixBrightness.value)
                }
                Text { text: mixBrightness.value; color: view.textColour; font.pixelSize: 12 }
            }
        }

        // ---- the preview: a window and a piece of the taskbar, drawn from
        // the style's derived colours, so it follows every change ----
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 92
            color: Style.colours["start.background"]
            border.color: view.borderColour
            border.width: 1

            Column {
                anchors.fill: parent
                Rectangle {
                    width: parent.width
                    height: 24
                    color: view.accentColour
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 8
                        text: i18n("Sample window")
                        color: Style.colours["start.menu.highlightText"]
                        font.pixelSize: 12
                    }
                }
                Rectangle {
                    width: parent.width
                    height: parent.height - 26
                    color: Style.colours["start.background"]
                }
            }
            // A strip of the taskbar in the accent, as 7's and 10's show it.
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 22
                color: Qt.rgba(Qt.color(Colour.accent).r, Qt.color(Colour.accent).g, Qt.color(Colour.accent).b,
                               Colour.transparency ? 0.55 + 0.45 * Colour.intensity : 1.0)
                Text {
                    anchors.centerIn: parent
                    text: i18n("Start")
                    color: Style.colours["start.text"]
                    font.pixelSize: 11
                }
            }
        }

        Item { Layout.fillHeight: true }

        // ---- the buttons: XP has OK / Cancel / Apply, 7 Save changes / Cancel ----
        RowLayout {
            Layout.fillWidth: true
            Item { Layout.fillWidth: true }
            QQC2.Button {
                text: view.xp ? i18n("OK") : i18n("Save changes")
                onClicked: {
                    Colour.keep();
                    if (view.dialog) {
                        view.dialog.accepted = true;
                    }
                    if (view.dialog) {
                        view.dialog.close();
                    }
                }
            }
            QQC2.Button {
                text: i18n("Cancel")
                onClicked: {
                    Colour.revert();
                    if (view.dialog) {
                        view.dialog.close();
                    }
                }
            }
            QQC2.Button {
                visible: view.xp
                text: i18n("Apply")
                onClicked: Colour.keep()
            }
        }

        Text {
            visible: Colour.error
            Layout.fillWidth: true
            text: Colour.errorText
            color: "#b00020"
            font.pixelSize: 11
            wrapMode: Text.Wrap
        }
    }

    ColorDialog {
        id: colourDialog
        title: i18n("Custom color")
        onAccepted: Colour.setAccentColour(selectedColor.toString())
    }

    // The mixer's numbers follow the accent after a sample or a colour is
    // chosen, without fighting the slider under the pointer.
    Connections {
        target: Colour
        function onChanged() {
            if (!view.xp && !mixHue.pressed && !mixSaturation.pressed && !mixBrightness.pressed) {
                mixHue.value = view.hueOf(Colour.accent);
                mixSaturation.value = view.saturationOf(Colour.accent);
                mixBrightness.value = view.brightnessOf(Colour.accent);
            }
        }
    }
}
