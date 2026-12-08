// SPDX-License-Identifier: LGPL-2.1-or-later

#pragma once

#include "appentries.h"

#include <QJsonObject>
#include <QList>
#include <QString>
#include <QStringList>

#include <functional>

namespace Pingwin
{

/// One step of applying a style.
struct ApplyAction {
    enum class Kind {
        Run, ///< run a program
        Start, ///< start a program and leave it running
        WriteConfig, ///< write one config entry (with change notification)
        WriteActionProperties, ///< write action shortcuts into an app's local KXMLGUI ui.rc
        WriteAppletConfig, ///< write one setting of an applet, by its plugin name
        WriteContainmentConfig, ///< write one setting of a containment, by its plugin name
        DBusCall, ///< call a D-Bus method on the session bus
        SaveLastApplied, ///< remember the style in pingwinrc
        WriteApps, ///< write our .desktop overrides of programs' names and icons
    };

    Kind kind = Kind::Run;
    /// Run: stop applying if the program fails or is missing.
    bool required = false;

    // Run, Start
    QString program;
    QStringList arguments;
    // WriteConfig; an empty value removes the key.
    QString file;
    QString group;
    QString key;
    QString value;
    // WriteActionProperties: the component whose <component>ui.rc is written
    // (file), and "action=shortcut" entries; an empty shortcut clears the key.
    QStringList entries;
    // WriteAppletConfig, WriteContainmentConfig
    QString plugin; ///< the applet's or containment's plugin name, e.g. org.kde.plasma.devicenotifier
    // DBusCall
    QString service;
    QString path;
    QString interface;
    QString method;
    QStringList dbusArguments; ///< string arguments, if the method takes any
    // WriteApps: the programs this style names, with their name and icon
    QVector<AppEntry> apps;
    // SaveLastApplied
    QString family;
    QString variant;
    QString mode;

    QString describe() const;
};

struct ApplyPlan {
    QList<ApplyAction> actions;
    QStringList warnings; ///< unknown settings in the style description
};

/**
 * The screen as KScreen sees it (T41), and whether a style scaled it.
 *
 * A default-constructed state is "no screen known": nothing about the scale is
 * planned, which is what every caller that does not care gets.
 */
struct DisplayState {
    bool valid = false; ///< an output was found
    QString output; ///< its KScreen name, e.g. "Virtual-1" (the name kscreen-doctor takes)
    int width = 0; ///< the current mode's width in device pixels
    qreal scale = 1.0; ///< KScreen's scale for it (1.0 = 100 %)
    QString scaledByStyle; ///< pingwinrc [Display] ScaledByStyle: the output a style scaled

    /// The width the screen shows at its current scale.
    int logicalWidth() const;
};

/// Asks kscreen-doctor for the screen and reads pingwinrc's mark.
DisplayState currentDisplay();

/**
 * Builds the steps to apply a style: the look-and-feel package first, then
 * everything from the style's "apply" section Plasma cannot apply itself.
 */
/// The "lookandfeel" section, for the settings Plasma's look-and-feel manager
/// drops (the decoration's theme name); empty: those steps are not planned.
ApplyPlan buildApplyPlan(const QString &family, const QString &variant, const QString &mode,
                         const QJsonObject &applySettings, const QJsonObject &lookandfeelSettings = {},
                         const DisplayState &display = {}, bool appNames = true);

/// Font entry in the kdeglobals format ("Segoe UI,9,-1,5,400,0,...").
QString fontEntry(const QString &family, double pointSize);

struct ApplyResult {
    bool ok = true;
    QStringList messages;
};

/// Runs a program, returns its exit code (-2 if it could not be started).
using ProgramRunner = std::function<int(const QString &program, const QStringList &arguments)>;

/// Executes the plan. A failed required step stops it; others only warn.
ApplyResult executeApplyPlan(const ApplyPlan &plan, const ProgramRunner &runner);

/// Runner using QProcess::execute.
int runProgram(const QString &program, const QStringList &arguments);

} // namespace Pingwin
