/*
 *    SPDX-FileCopyrightText: 2026 eliotbyte <eliotbyte@proton.me>
 *
 *    SPDX-License-Identifier: GPL-2.0-or-later
 */

// T23: whether there are updates to install at the next boot, for the power
// menus of every Start layout.
//
// The state is PackageKit's own offline update, the one Plasma's Discover
// notifier uses ("Install Updates and Shut Down…" in its tray menu): Discover
// downloads the updates and PackageKit keeps them prepared
// (/var/lib/PackageKit/prepared-update); the next boot installs them, and the
// Trigger call decides what happens after the install - a shutdown
// ("power-off") or a restart ("reboot"). Nothing here installs anything by
// itself: the property is only read, and the menu offers its two items only
// while the person has already agreed to the updates (UPD-001), one click
// away from the shutdown Windows puts them in (UPD-002).
//
// A machine without PackageKit, or one whose backend cannot prepare offline
// updates (APT cannot - see the task's report), answers false and the power
// menu stays exactly as it was (QUIET).
import QtQuick
import org.kde.plasma.workspace.dbus as DBus

QtObject {
    id: updates

    // Downloaded and waiting for the next boot, and the trigger already
    // written. Either one means the two items belong in the menu.
    property bool prepared: false
    property bool triggered: false

    readonly property bool ready: prepared || triggered

    // The menus ask again whenever one of them opens. This is for a menu left
    // standing while Discover finishes the download in the background.
    property Timer timer: Timer {
        interval: 60000
        repeat: true
        running: true
        onTriggered: updates.refresh()
    }

    Component.onCompleted: refresh()

    function refresh() {
        readProperty("UpdatePrepared", function (value) {
            updates.prepared = value;
        });
        readProperty("UpdateTriggered", function (value) {
            updates.triggered = value;
        });
    }

    function readProperty(name, done) {
        DBus.SystemBus.asyncCall({
            service: "org.freedesktop.PackageKit",
            path: "/org/freedesktop/PackageKit",
            iface: "org.freedesktop.DBus.Properties",
            member: "Get",
            arguments: [new DBus.string("org.freedesktop.PackageKit.Offline"),
                        new DBus.string(name)],
            signature: "(ss)"
        }, function (reply) {
            done(reply.value === true);
        }, function (error) {
            done(false);
        });
    }

    // "power-off" or "reboot": PackageKit's Offline.Trigger. `then` runs once
    // PackageKit has taken the trigger, so the machine is not shut down before
    // the next boot knows what to do. A refusal (no prepared update, no
    // permission) leaves the session alone.
    function trigger(action, then) {
        DBus.SystemBus.asyncCall({
            service: "org.freedesktop.PackageKit",
            path: "/org/freedesktop/PackageKit",
            iface: "org.freedesktop.PackageKit.Offline",
            member: "Trigger",
            arguments: [new DBus.string(action)],
            signature: "(s)"
        }, function () {
            updates.triggered = true;
            if (then) {
                then();
            }
        }, function (error) {
            console.warn("T23: PackageKit refused the offline update:",
                         error.error ? error.error.message : "");
        });
    }
}
