// SPDX-License-Identifier: GPL-2.0-or-later

// The row of quick actions of the notification centre (10) and the grid of the
// quick settings (11), with every tile wired to the service behind it
// (QuickSettingsBackends.qml). Windows 10 puts six of them under the
// notifications and shows the rest behind "Развернуть"; Windows 11 puts six in
// two rows of three above its sliders.
//
// The labels are the Russian Windows wording; what a service cannot do on this
// machine draws its tile grey (QS-001).
import QtQuick
import org.aeroshell.style

Column {
    id: actions

    // The window's state object (QuickSettingsBackends.qml).
    required property var backends
    // 10's quick actions are flat squares with the accent when on, 11's are
    // rounded cards.
    property bool ten: false
    // 10's action centre keeps the rest of its actions behind "Развернуть".
    property bool expanded: false

    property color faceColor: "#ffffff"
    property color faceCheckedColor: "#0078d7"
    property color borderColor: "transparent"
    property color textColor: "#000000"
    property color mutedColor: "#6d6d6d"
    property int tileHeight: 64
    property int tileColumns: 3

    signal detailsRequested(string kind)

    spacing: 6

    readonly property var allActions: [
        { kind: "wifi", label: i18n("Wi-Fi"), icon: "network-wireless-symbolic" },
        { kind: "bluetooth", label: i18n("Bluetooth"), icon: "bluetooth-symbolic" },
        { kind: "airplane", label: i18n("Режим «В самолёте»"), icon: "network-flightmode-on-symbolic" },
        { kind: "nightlight", label: i18n("Ночной свет"), icon: "redshift-status-on-symbolic" },
        { kind: "energy", label: i18n("Энергосбережение"), icon: "battery-good-symbolic" },
        { kind: "dnd", label: actions.ten ? i18n("Фокусировка") : i18n("Не беспокоить"),
          icon: "notifications-disabled-symbolic" },
        // The rest of 10's action centre, behind "Развернуть" (Windows puts
        // its own remaining actions there).
        { kind: "project", label: i18n("Проецирование"), icon: "preferences-desktop-display-randr-symbolic" },
        { kind: "settings", label: i18n("Все параметры"), icon: "preferences-system-symbolic" }
    ]
    // "Все параметры" is the last tile of 10's action centre; 11 has the same
    // door as the gear in its footer, not as a tile.
    readonly property var shownActions: ten && !expanded ? allActions.slice(0, 6)
                                  : ten ? allActions : allActions.slice(0, 6)

    readonly property real tileWidth: (width - (tileColumns - 1) * spacing) / tileColumns
    // The grid's own height, for the windows that place it: a Column's
    // implicitHeight is not there yet when its first bindings run.
    readonly property real desiredHeight: {
        const rows = Math.ceil(shownActions.length / tileColumns);
        return rows * tileHeight + Math.max(0, rows - 1) * spacing;
    }

    function isAvailable(kind) {
        switch (kind) {
        case "wifi": return backends.wifiAvailable;
        case "bluetooth": return backends.bluetoothAvailable;
        case "airplane": return backends.airplaneAvailable;
        case "nightlight": return backends.nightLightAvailable;
        case "energy": return backends.energySavingAvailable;
        case "dnd": return backends.notificationsAvailable;
        case "project": return true;
        case "settings": return true;
        }
        return false;
    }
    function isChecked(kind) {
        switch (kind) {
        case "wifi": return backends.wifiOn;
        case "bluetooth": return backends.bluetoothOn;
        case "airplane": return backends.airplaneOn;
        case "nightlight": return backends.nightLightOn;
        case "energy": return backends.energySavingOn;
        case "dnd": return backends.doNotDisturb;
        }
        return false;
    }
    function sublabelOf(kind) {
        if (!isAvailable(kind)) {
            return i18n("Недоступно");
        }
        switch (kind) {
        // Windows puts the network's name under "Wi-Fi" and "Подключено"
        // under Bluetooth.
        case "wifi": return backends.wifiOn ? (backends.wifiName.length > 0
                                               ? backends.wifiName : i18n("Подключено")) : i18n("Отключено");
        case "bluetooth": return backends.bluetoothOn ? i18n("Подключено") : i18n("Отключено");
        case "airplane": return backends.airplaneOn ? i18n("Включён") : "";
        case "nightlight": return backends.nightLightOn ? i18n("Включён") : "";
        case "energy": return backends.energySavingOn ? i18n("Включено") : "";
        case "dnd": return backends.doNotDisturb ? i18n("Включено") : "";
        case "project": return "";
        case "settings": return "";
        }
        return "";
    }
    function toggle(kind) {
        if (!isAvailable(kind)) {
            return;
        }
        switch (kind) {
        case "wifi": backends.setWifi(!backends.wifiOn); break;
        case "bluetooth": backends.setBluetooth(!backends.bluetoothOn); break;
        case "airplane": backends.setAirplane(!backends.airplaneOn); break;
        case "nightlight": backends.setNightLight(!backends.nightLightOn); break;
        case "energy": backends.setEnergySaving(!backends.energySavingOn); break;
        case "dnd": backends.setDoNotDisturb(!backends.doNotDisturb); break;
        case "project": Qt.openUrlExternally("systemsettings://kcm_kscreen"); break;
        case "settings": Qt.openUrlExternally("systemsettings://systemsettings"); break;
        }
    }

    Grid {
        width: parent.width
        columns: actions.tileColumns
        spacing: actions.spacing

        Repeater {
            model: actions.shownActions

            delegate: QuickTile {
                required property var modelData
                width: actions.tileWidth
                height: actions.tileHeight
                rounded: !actions.ten
                icon: modelData.icon
                label: modelData.label
                sublabel: actions.sublabelOf(modelData.kind)
                checked: actions.isChecked(modelData.kind)
                available: actions.isAvailable(modelData.kind)
                showArrow: modelData.kind === "wifi"
                faceColor: actions.faceColor
                faceCheckedColor: actions.faceCheckedColor
                borderColor: actions.borderColor
                textColor: actions.textColor
                mutedColor: actions.mutedColor
                labelFontSize: actions.ten ? 11 : 11
                iconSize: actions.ten ? 18 : 20
                onClicked: actions.toggle(modelData.kind)
                onDetails: actions.detailsRequested(modelData.kind)
            }
        }
    }
}
