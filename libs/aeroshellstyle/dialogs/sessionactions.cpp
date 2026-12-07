// SPDX-License-Identifier: LGPL-2.1-or-later

#include "sessionactions.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusVariant>

using namespace Qt::StringLiterals;

namespace
{

constexpr auto kShutdownService = "org.kde.Shutdown"_L1;
constexpr auto kShutdownPath = "/Shutdown"_L1;
constexpr auto kShutdownInterface = "org.kde.Shutdown"_L1;
constexpr auto kLogin1Service = "org.freedesktop.login1"_L1;
constexpr auto kLogin1Path = "/org/freedesktop/login1"_L1;
constexpr auto kLogin1Interface = "org.freedesktop.login1.Manager"_L1;
constexpr auto kDisplayManagerService = "org.freedesktop.DisplayManager"_L1;
constexpr auto kSeatPath = "/org/freedesktop/DisplayManager/Seat0"_L1;
constexpr auto kSeatInterface = "org.freedesktop.DisplayManager.Seat"_L1;

// org.kde.Shutdown is D-Bus activated, so it is often not running before the
// first call: a name that is only activatable counts as there.
bool serviceRegistered(const QDBusConnection &bus, const QString &service)
{
    QDBusMessage owner = QDBusMessage::createMethodCall(u"org.freedesktop.DBus"_s, u"/org/freedesktop/DBus"_s,
                                                        u"org.freedesktop.DBus"_s, u"NameHasOwner"_s);
    owner.setArguments({service});
    if (bus.call(owner).arguments().value(0).toBool()) {
        return true;
    }
    QDBusMessage activatable = QDBusMessage::createMethodCall(u"org.freedesktop.DBus"_s,
                                                              u"/org/freedesktop/DBus"_s,
                                                              u"org.freedesktop.DBus"_s,
                                                              u"ListActivatableNames"_s);
    const QDBusMessage reply = bus.call(activatable);
    return reply.type() == QDBusMessage::ReplyMessage
        && reply.arguments().value(0).toStringList().contains(service);
}

// CanSuspend is a method of logind's manager, not a property; "no"/"na" mean
// this machine cannot sleep (a VM without a suspend state, say).
bool canSuspend()
{
    QDBusMessage call = QDBusMessage::createMethodCall(kLogin1Service, kLogin1Path,
                                                       kLogin1Interface, u"CanSuspend"_s);
    const QDBusMessage reply = QDBusConnection::systemBus().call(call);
    if (reply.type() != QDBusMessage::ReplyMessage) {
        return false;
    }
    const QString answer = reply.arguments().value(0).toString();
    return answer == u"yes"_s || answer == u"challenge"_s;
}

bool call(const QDBusConnection &bus, const QString &service, const QString &path,
          const QString &interface, const QString &method, const QVariantList &arguments = {})
{
    QDBusMessage call = QDBusMessage::createMethodCall(service, path, interface, method);
    if (!arguments.isEmpty()) {
        call.setArguments(arguments);
    }
    return bus.call(call).type() == QDBusMessage::ReplyMessage;
}

} // namespace

namespace Aeroshell
{

bool powerActionAvailable(PowerAction action)
{
    switch (action) {
    case PowerAction::SwitchUser:
        return serviceRegistered(QDBusConnection::systemBus(), kDisplayManagerService);
    case PowerAction::Suspend:
        return canSuspend();
    case PowerAction::Logout:
    case PowerAction::Shutdown:
    case PowerAction::Reboot:
        return serviceRegistered(QDBusConnection::sessionBus(), kShutdownService);
    }
    return false;
}

bool requestPowerAction(PowerAction action)
{
    switch (action) {
    case PowerAction::SwitchUser:
        return call(QDBusConnection::systemBus(), kDisplayManagerService, kSeatPath,
                    kSeatInterface, u"SwitchToGreeter"_s);
    case PowerAction::Suspend:
        return call(QDBusConnection::systemBus(), kLogin1Service, kLogin1Path,
                    kLogin1Interface, u"Suspend"_s, {false});
    case PowerAction::Logout:
        return call(QDBusConnection::sessionBus(), kShutdownService, kShutdownPath,
                    kShutdownInterface, u"logout"_s);
    case PowerAction::Shutdown:
        return call(QDBusConnection::sessionBus(), kShutdownService, kShutdownPath,
                    kShutdownInterface, u"logoutAndShutdown"_s);
    case PowerAction::Reboot:
        return call(QDBusConnection::sessionBus(), kShutdownService, kShutdownPath,
                    kShutdownInterface, u"logoutAndReboot"_s);
    }
    return false;
}

} // namespace Aeroshell
