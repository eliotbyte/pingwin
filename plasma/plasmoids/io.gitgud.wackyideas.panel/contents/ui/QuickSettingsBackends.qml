// SPDX-License-Identifier: GPL-2.0-or-later

// The services behind the quick settings and the notification centre (T56).
//
// Every switch of the two windows reads and writes the session's own service,
// never a copy of its state: Wi-Fi and airplane mode are NetworkManager through
// plasma-nm's QML model, brightness is PowerDevil's own D-Bus interface, night
// light is KWin's (its "Toggle Night Color" action, as the switch of System
// Settings does), "Do not disturb" is the notification server's own inhibition
// (NOTIF-004), and the volume is Plasma's default sink. What the machine has
// not, the definition of `*Available` below says so and the tile is drawn grey
// (QS-001: "чего нет на стенде — честно серым").
//
// The tile looks are in QuickTile.qml, the windows in QuickSettings.qml and
// NotificationCenter.qml; this item is invisible and only carries the state.
import QtQuick
import org.kde.plasma.networkmanagement as PlasmaNM
import org.kde.plasma.private.volume as PulseAudio
import org.kde.plasma.private.battery
import org.kde.plasma.private.batterymonitor
import org.kde.plasma.private.brightnesscontrolplugin
import org.kde.plasma.workspace.dbus as DBus
import org.kde.notificationmanager as NotificationManager
import org.kde.plasma.plasma5support as Plasma5Support

Item {
    id: backends
    visible: false
    width: 0
    height: 0

    // A command whose result nobody waits for: the session's programs answer
    // in their own time and the switch reads its state from the service.
    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: sourceName => disconnectSource(sourceName)
    }
    function run(command) {
        executable.connectSource(command);
    }

    // ---- Wi-Fi and airplane mode: NetworkManager through plasma-nm ----
    PlasmaNM.Handler { id: networkHandler }
    PlasmaNM.EnabledConnections { id: enabledConnections }
    PlasmaNM.AvailableDevices { id: availableDevices }
    PlasmaNM.NetworkStatus { id: networkStatus }
    PlasmaNM.NetworkModel { id: networkModel }

    readonly property bool wifiAvailable: enabledConnections.wirelessHwEnabled
                                         && availableDevices.wirelessDeviceAvailable
    readonly property bool wifiOn: enabledConnections.wirelessEnabled
    readonly property bool airplaneAvailable: availableDevices.wirelessDeviceAvailable
                                              || availableDevices.modemDeviceAvailable
    readonly property bool airplaneOn: PlasmaNM.Configuration.airplaneModeEnabled
    // Under "Wi-Fi": the network it is on, as Windows shows it.
    readonly property string wifiName: networkStatus.activeConnections
    // The list the ">" of the Wi-Fi tile shows (QS-002): every connection
    // NetworkManager knows, the wireless ones drawn by WifiDetailsPage.
    readonly property var networks: networkModel

    function activateNetwork(connectionPath, devicePath, specificPath) {
        networkHandler.activateConnection(connectionPath, devicePath, specificPath);
    }
    function disconnectNetwork(connectionPath, devicePath) {
        networkHandler.deactivateConnection(connectionPath, devicePath);
    }
    // A network nobody has used yet: NetworkManager makes the connection and
    // its secret agent asks for the password when the network wants one.
    function joinNetwork(devicePath, specificPath) {
        networkHandler.addAndActivateConnection(devicePath, specificPath);
    }

    function setWifi(on) {
        networkHandler.enableWireless(on);
    }
    function setAirplane(on) {
        networkHandler.enableAirplaneMode(on);
        PlasmaNM.Configuration.airplaneModeEnabled = on;
    }

    // ---- Bluetooth: BlueZ's adapter over the system bus ----
    // A machine without BlueZ (the stand) has no such object and the tile is
    // grey. Powered is a property of the adapter, so turning it on or off is a
    // property write: busctl does it, because a QML D-Bus call builds no
    // variant argument for Properties.Set.
    property var bluetoothReply: null
    readonly property var bluetoothProperties: propertiesOf(bluetoothReply)
    readonly property bool bluetoothAvailable: bluetoothProperties.Powered !== undefined
    readonly property bool bluetoothOn: bluetoothProperties.Powered === true
    function setBluetooth(on) {
        run("busctl set-property org.bluez /org/bluez/hci0 org.bluez.Adapter1 Powered b "
            + (on ? "true" : "false"));
    }

    // ---- Night light: KWin's Night Color ----
    property var nightLightReply: null
    readonly property var nightLightProperties: propertiesOf(nightLightReply)
    readonly property bool nightLightAvailable: nightLightProperties.available === true
    readonly property bool nightLightOn: nightLightProperties.enabled === true
    // KWin owns the state; its own action is what flips it, the same way the
    // Night Light switch of System Settings does.
    function setNightLight(on) {
        if (nightLightOn === on) {
            return;
        }
        DBus.SessionBus.asyncCall({
            service: "org.kde.kglobalaccel",
            path: "/component/kwin",
            iface: "org.kde.kglobalaccel.Component",
            member: "invokeShortcut",
            arguments: [new DBus.string("Toggle Night Color")],
            signature: "(s)"
        });
    }

    // ---- Energy saving: the power profile of power-profiles-daemon ----
    PowerProfilesControl { id: powerProfiles }
    readonly property var powerProfileNames: powerProfiles.profiles
    readonly property string powerProfile: powerProfiles.activeProfile
    readonly property bool energySavingAvailable: powerProfiles.profiles.length > 1
    readonly property bool energySavingOn: powerProfiles.activeProfile === "power-saver"
    function setEnergySaving(on) {
        DBus.SystemBus.asyncCall({
            service: "org.kde.Solid.PowerManagement",
            path: "/org/kde/Solid/PowerManagement/Actions/PowerProfile",
            iface: "org.kde.Solid.PowerManagement.Actions.PowerProfile",
            member: "setProfile",
            arguments: [new DBus.string(on ? "power-saver" : "balanced")],
            signature: "(s)"
        });
    }

    // ---- Do not disturb: the notification server's own inhibition ----
    readonly property bool doNotDisturb: NotificationManager.Server.inhibited
    function setDoNotDisturb(on) {
        NotificationManager.Server.inhibited = on;
    }
    readonly property bool notificationsAvailable: NotificationManager.Server.valid

    // ---- Volume: Plasma's default output ----
    readonly property bool volumeAvailable: PulseAudio.PreferredDevice.sink !== null
    readonly property int volumePercent: backends.volumeAvailable
        ? Math.round(PulseAudio.PreferredDevice.sink.volume / PulseAudio.NormalVolume * 100)
        : 0
    readonly property bool muted: backends.volumeAvailable
        ? PulseAudio.PreferredDevice.sink.muted : true
    function setVolume(percent) {
        if (!backends.volumeAvailable) {
            return;
        }
        const sink = PulseAudio.PreferredDevice.sink;
        sink.muted = false;
        sink.volume = Math.round(Math.max(0, Math.min(100, percent)) / 100 * PulseAudio.NormalVolume);
    }

    // ---- Brightness: PowerDevil's screen brightness ----
    // The Display interface of org.kde.ScreenBrightness has the values as
    // properties and one method that takes a number (no variant argument).
    property var brightnessReply: null
    readonly property var brightnessProperties: propertiesOf(brightnessReply)
    readonly property int brightnessMax: brightnessProperties.MaxBrightness !== undefined
        ? brightnessProperties.MaxBrightness : 0
    readonly property bool brightnessAvailable: backends.brightnessMax > 0
    readonly property int brightnessPercent: backends.brightnessAvailable
        ? Math.round(brightnessProperties.Brightness / backends.brightnessMax * 100) : 100
    function setBrightness(percent) {
        if (!backends.brightnessAvailable) {
            return;
        }
        const value = Math.round(Math.max(0, Math.min(100, percent)) / 100 * backends.brightnessMax);
        DBus.SessionBus.asyncCall({
            service: "org.kde.ScreenBrightness",
            path: "/org/kde/ScreenBrightness/display0",
            iface: "org.kde.ScreenBrightness.Display",
            member: "SetBrightness",
            arguments: [value, 0],
            signature: "(iu)"
        });
    }

    // ---- a service's state, read when it is wanted ----
    // Properties.GetAll answers with one map, so a service whose interface is
    // all properties needs no watcher: the reply is kept and the values are
    // read out of it. The three places that use it read it again whenever the
    // flyouts open (refresh()).
    function propertiesOf(reply) {
        if (!reply || reply.isError || !reply.isFinished) {
            return {};
        }
        return reply.value ? reply.value : {};
    }
    function readProperties(systemBus, service, path, iface) {
        const bus = systemBus ? DBus.SystemBus : DBus.SessionBus;
        return bus.asyncCall({
            service: service,
            path: path,
            iface: "org.freedesktop.DBus.Properties",
            member: "GetAll",
            arguments: [new DBus.string(iface)],
            signature: "(s)"
        });
    }
    function fetchServices() {
        brightnessReply = readProperties(false, "org.kde.ScreenBrightness",
                                          "/org/kde/ScreenBrightness/display0",
                                          "org.kde.ScreenBrightness.Display");
        nightLightReply = readProperties(false, "org.kde.KWin", "/org/kde/KWin/NightLight",
                                          "org.kde.KWin.NightLight");
        bluetoothReply = readProperties(true, "org.bluez", "/org/bluez/hci0", "org.bluez.Adapter1");
    }
    // The flyout is opened long after the panel started: the state is read
    // again there, so a service that was not there at the start answers now.
    function refresh() {
        fetchServices();
    }
    Component.onCompleted: fetchServices()

    // ---- Battery ----
    BatteryControlModel { id: batteryModel }
    readonly property bool batteryAvailable: batteryModel.hasBatteries
    readonly property int batteryPercent: batteryModel.percent
    readonly property bool batteryPluggedIn: batteryModel.pluggedIn
}
