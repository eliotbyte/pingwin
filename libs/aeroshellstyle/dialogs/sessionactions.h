// SPDX-License-Identifier: LGPL-2.1-or-later

// The power actions of the shutdown window (T15, DLG-SHUT-001), asked over
// D-Bus the way Plasma asks them: org.kde.Shutdown for the session,
// org.freedesktop.login1 for sleep, org.freedesktop.DisplayManager for the
// greeter. The Start menus ask plasma's SessionManagement for the same things.

#pragma once

namespace Aeroshell
{

enum class PowerAction {
    SwitchUser,
    Logout,
    Suspend,
    Shutdown,
    Reboot,
};

/// Whether the action makes sense on this system right now (no greeter, no
/// logind, no session manager: hidden, as Windows hides what it cannot do).
bool powerActionAvailable(PowerAction action);

/// Asks for the action; returns false if the call itself could not be sent.
bool requestPowerAction(PowerAction action);

} // namespace Aeroshell
