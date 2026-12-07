// SPDX-License-Identifier: GPL-2.0-or-later

// The Windows XP face of Start: the green "start" button and its menu. Lies
// over the 7 orb and is only there while the current style is XP, so
// CompactRepresentation just has to make room for it and forward activation.
import QtQuick
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.aeroshell.style

Item {
    id: root

    required property var plasmoidItem
    required property var favorites

    readonly property bool active: Style.family === "xp"
    // The word on the button is the Windows resource string 578, lower case
    // as the English one, and translated per system language (Windows XP
    // Russian says "пуск").
    readonly property string label: i18nc("Label of the Windows XP Start button, lowercase as in Windows", "start")

    // T45: Windows' own button carries the word; the narrow one the flag
    // alone, centred. The settings window writes the key ("Start button").
    readonly property bool flagOnly: plasmoidItem !== null && plasmoidItem.startButtonFlagOnly === true

    // Windows sizes the button from the label: luna.msstyles' Window::StartButton
    // keeps 6 px on the left and 52 on the right as they are and stretches the
    // middle, and the word sits in the strip left by CONTENTMARGINS (10 px from
    // the left, 24 from the right). Measured on the stand, the English "start"
    // advances 44 px and gives the picture's own 99: 10 px content edge + the
    // 25 px flag + a 1 px gap + the word + 20 px on the right. Qt's advance
    // already carries its synthetic bold (about a pixel a letter).
    readonly property int labelWidth: Math.max(59, 55 + Math.ceil(labelMetrics.advanceWidth))
    // The flag-only face (T45): the same 6 px left and 52 px right ends with
    // the middle cut down to the flag's 25 px, the flag centred on the button.
    readonly property int flagWidth: 6 + 25 + 52
    readonly property int buttonWidth: customPicture ? 99
                                                     : (flagOnly ? flagWidth : labelWidth)

    // A picture of the user's own (ST-019) fills this button's place instead
    // of the face; that place keeps the 99 px it had before the label sized
    // the button, as the picture's own proportion, not the word, sets it.
    readonly property bool customPicture: plasmoidItem !== null && plasmoidItem.startButtonImage !== undefined
                                          && plasmoidItem.startButtonImage.length > 0

    // The face's own font, measured with the same settings as the Text below.
    TextMetrics {
        id: labelMetrics
        font { family: "Franklin Gothic Medium"; pixelSize: 19; italic: true; bold: true }
        text: root.label
    }

    property var menu: null

    function toggle() {
        if (!menu) {
            menu = menuComponent.createObject(root);
        }
        menu.visible = !menu.visible;
    }

    visible: active
    onActiveChanged: if (!active && menu) menu.visible = false

    Component {
        id: menuComponent
        XpStartMenu {
            plasmoidItem: root.plasmoidItem
            favorites: root.favorites
            button: root
        }
    }

    // The Luna button itself: the three frames of Window::StartButton from
    // luna.msstyles (99x33), stretched like Windows stretches them - the 6 px
    // left and 52 px right ends fixed, the middle under the flag and the word -
    // with the flag and the word drawn on top.
    BorderImage {
        id: face
        anchors.fill: parent
        readonly property bool pressed: mouse.pressed || (root.menu !== null && root.menu.visible)
        source: pressed ? "images/start-pressed.png"
                        : (mouse.containsMouse ? "images/start-hot.png" : "images/start-normal.png")
        border { left: 6; right: 52; top: 4; bottom: 4 }
    }

    // The screen's ratio, and the button's own height on whole device pixels:
    // on a fractional ratio a flag at a fractional x or y is resampled, and
    // the raster it draws is not the flag's own.
    // The window's own ratio, not the attached Screen's: on this stand
    // (Plasma 6.8, Wayland, a 1366x768 screen at 125 %) Screen.devicePixelRatio
    // says 2 while the panel is drawn at 1.25, and a @2x flag would be squeezed
    // into half the pixels it has (the same value Panel.qml reads).
    readonly property real ratio: root.Window.window
                                  ? root.Window.window.devicePixelRatio : Screen.devicePixelRatio
    function onDevice(value) {
        return ratio === 1 ? value : Math.round(value * ratio) / ratio;
    }

    // The panel does not always sit on whole device pixels: on a 768 px screen
    // at 125 % its 40 px bar starts at y 718 and its 30 px button at 724.25,
    // so a flag drawn from the button's own centre falls between two pixels
    // and is resampled. `snapped()` puts the flag on the device grid; the
    // nudge is under one device pixel and is not visible.
    function snapped(x, y) {
        if (ratio === 1) {
            return Qt.point(x, y);
        }
        const at = root.mapToItem(null, x, y);
        return Qt.point(x - (at.x * ratio - Math.round(at.x * ratio)) / ratio,
                        y - (at.y * ratio - Math.round(at.y * ratio)) / ratio);
    }

    // XP's flag is BITMAP 143 of explorer.exe, drawn pixel for pixel at 100 %
    // (tool: tools/decorations/build_startflag.py). At 125, 150 and 200 % the
    // same drawing is used at that size, keyed by the screen's ratio, and
    // drawn one device pixel to one raster pixel: no blow-up of the 25x20
    // bitmap.
    Image {
        id: flag
        readonly property real ratio: root.ratio
        // 10 px from the button's left edge on Windows' own face (measured on
        // the reference XP screenshots); the flag-only face centres it.
        x: root.snapped(root.flagOnly ? (root.width - width) / 2 : 10, 0).x
        // 20 px tall, centred in the face (XP has it at y 5 of its 30 px bar).
        y: root.snapped(0, (root.height - height) / 2).y
        source: ratio >= 1.75 ? "images/flag@2x.png"
                : ratio >= 1.4 ? "images/flag@1.5x.png"
                : ratio > 1.05 ? "images/flag@1.25x.png" : "images/flag.png"
        width: Math.round(25 * ratio) / ratio
        height: Math.round(20 * ratio) / ratio
        // No sourceSize: the raster is the texture as it is, and the item's
        // size above is that texture's size in device pixels divided by the
        // ratio, so it is drawn one raster pixel to one device pixel.
        fillMode: Image.Pad
        smooth: false
    }

    // The word: XP's own gap, 1 px after the 25 px flag (the word starts at
    // 36 on the reference screenshots).
    Text {
        readonly property real ratio: root.ratio
        x: root.onDevice(36)
        y: root.onDevice((root.height - height) / 2)
        visible: !root.flagOnly
        text: root.label
        color: "white"
        style: Text.Raised
        styleColor: "#454c10"
        font { family: "Franklin Gothic Medium"; pixelSize: 19; italic: true; bold: true }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.toggle()
    }
}
