// SPDX-License-Identifier: LGPL-2.1-or-later

#include "applyplan.h"
#include "stylecatalog.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDir>
#include <QDomDocument>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QProcess>
#include <QSaveFile>
#include <QStandardPaths>

#include <climits>

#include <KConfigGroup>
#include <KSharedConfig>

#include "style.h"

using namespace Qt::StringLiterals;

namespace Pingwin
{

namespace
{
ApplyAction run(const QString &program, const QStringList &arguments, bool required = false)
{
    ApplyAction a;
    a.kind = ApplyAction::Kind::Run;
    a.required = required;
    a.program = program;
    a.arguments = arguments;
    return a;
}

ApplyAction start(const QString &program)
{
    ApplyAction a;
    a.kind = ApplyAction::Kind::Start;
    a.program = program;
    return a;
}

ApplyAction write(const QString &file, const QString &group, const QString &key, const QString &value)
{
    ApplyAction a;
    a.kind = ApplyAction::Kind::WriteConfig;
    a.file = file;
    a.group = group;
    a.key = key;
    a.value = value;
    return a;
}

ApplyAction applet(const QString &plugin, const QString &group, const QString &key, const QString &value)
{
    ApplyAction a;
    a.kind = ApplyAction::Kind::WriteAppletConfig;
    a.plugin = plugin;
    a.group = group;
    a.key = key;
    a.value = value;
    return a;
}

ApplyAction actionProperties(const QString &component, const QStringList &entries)
{
    ApplyAction a;
    a.kind = ApplyAction::Kind::WriteActionProperties;
    a.file = component;
    a.entries = entries;
    return a;
}

ApplyAction containment(const QString &plugin, const QString &group, const QString &key, const QString &value)
{
    ApplyAction a;
    a.kind = ApplyAction::Kind::WriteContainmentConfig;
    a.plugin = plugin;
    a.group = group;
    a.key = key;
    a.value = value;
    return a;
}

const QStringList knownApplyKeys = {
    u"icons"_s,
    u"shortcuts"_s,
    u"actionShortcuts"_s,
    u"widgetStyle"_s,
    u"cursor"_s,
    u"sounds"_s,
    u"fonts"_s,
    u"windowRules"_s,
    u"effects"_s,
    u"tabbox"_s,
    u"kwinrc"_s,
    u"panel"_s,
    u"tray"_s,
    u"quiet"_s,
    u"tasks"_s,
    u"display"_s,
    u"desktop"_s,
    u"apps"_s,
};

// "fonts" key -> kdeglobals group/key
struct FontSlot {
    QLatin1StringView name;
    QLatin1StringView group;
    QLatin1StringView key;
};
constexpr FontSlot fontSlots[] = {
    {QLatin1StringView("general"), QLatin1StringView("General"), QLatin1StringView("font")},
    {QLatin1StringView("small"), QLatin1StringView("General"), QLatin1StringView("smallestReadableFont")},
    {QLatin1StringView("toolbar"), QLatin1StringView("General"), QLatin1StringView("toolBarFont")},
    {QLatin1StringView("menu"), QLatin1StringView("General"), QLatin1StringView("menuFont")},
    {QLatin1StringView("windowTitle"), QLatin1StringView("WM"), QLatin1StringView("activeFont")},
};
} // namespace

QString fontEntry(const QString &family, double pointSize, bool bold = false)
{
    // family, point size, pixel size, style hint, weight, style, underline,
    // strike out, fixed pitch, unused, capitalization, letter spacing type,
    // letter spacing, word spacing, stretch, style strategy (Qt 6 QFont::toString)
    return u"%1,%2,-1,5,%3,0,0,0,0,0,0,0,0,0,0,1"_s.arg(family, QString::number(pointSize), bold ? u"700"_s : u"400"_s);
}

QString ApplyAction::describe() const
{
    switch (kind) {
    case Kind::Run:
        return u"run %1 %2%3"_s.arg(program, arguments.join(u' '), required ? u" (required)"_s : QString());
    case Kind::Start:
        return u"start %1"_s.arg(program);
    case Kind::WriteConfig:
        return u"write %1 [%2] %3=%4"_s.arg(file, group, key, value);
    case Kind::WriteActionProperties:
        return u"shortcuts %1: %2"_s.arg(file, entries.join(u", "));
    case Kind::WriteAppletConfig:
        return u"write applet %1 [%2] %3=%4"_s.arg(plugin, group, key, value);
    case Kind::WriteContainmentConfig:
        return u"write containment %1 [%2] %3=%4"_s.arg(plugin, group, key, value);
    case Kind::DBusCall:
        return u"dbus %1 %2 %3.%4"_s.arg(service, path, interface, method)
            + (dbusArguments.isEmpty() ? QString() : u" "_s + dbusArguments.join(u' '));
    case Kind::WriteApps: {
        QStringList ids;
        for (const AppEntry &entry : apps) {
            ids << entry.id;
        }
        return u"apps %1"_s.arg(ids.join(u", "));
    }
    case Kind::SaveLastApplied:
        return u"remember style %1 %2 %3"_s.arg(family, variant, mode);
    }
    return {};
}

int DisplayState::logicalWidth() const
{
    return scale > 0.0 ? qRound(width / scale) : width;
}

DisplayState currentDisplay()
{
    DisplayState state;
    state.scaledByStyle = KConfigGroup(KSharedConfig::openConfig(u"pingwinrc"_s, KConfig::NoGlobals), u"Display"_s)
                              .readEntry(u"ScaledByStyle"_s, QString());
    // kscreen-doctor is libkscreen's own command line, and the one call that
    // works from a plain QCoreApplication: libkscreen's backends want a
    // QGuiApplication on the session's Wayland socket, which a command line
    // tool run over ssh does not have. Its JSON says everything needed.
    QProcess doctor;
    doctor.start(u"kscreen-doctor"_s, {u"-j"_s});
    if (!doctor.waitForFinished(5000) || doctor.exitCode() != 0) {
        return state;
    }
    const QJsonArray outputs = QJsonDocument::fromJson(doctor.readAllStandardOutput()).object().value(u"outputs"_s).toArray();
    QJsonObject best;
    int bestPriority = INT_MAX;
    for (const QJsonValue &value : outputs) {
        const QJsonObject output = value.toObject();
        if (!output.value(u"enabled"_s).toBool() || !output.value(u"connected"_s).toBool()) {
            continue;
        }
        // The primary screen is the one with the lowest priority (KScreen
        // numbers them from 1); an output without one goes last.
        const int priority = output.value(u"priority"_s).toInt();
        const int score = priority > 0 ? priority : INT_MAX;
        if (best.isEmpty() || score < bestPriority) {
            best = output;
            bestPriority = score;
        }
    }
    if (best.isEmpty()) {
        return state;
    }
    state.valid = true;
    state.output = best.value(u"name"_s).toString();
    state.width = best.value(u"size"_s).toObject().value(u"width"_s).toInt();
    state.scale = best.value(u"scale"_s).toDouble(1.0);
    return state;
}

ApplyPlan buildApplyPlan(const QString &family, const QString &variant, const QString &mode,
                         const QJsonObject &apply, const QJsonObject &lookandfeel, const DisplayState &display,
                         bool appNames)
{
    ApplyPlan plan;
    for (const QString &key : apply.keys()) {
        if (!knownApplyKeys.contains(key)) {
            plan.warnings << u"unknown setting 'apply.%1' ignored"_s.arg(key);
        }
    }

    // 1. Everything Plasma applies itself. Must succeed, the rest builds on it.
    plan.actions << run(u"plasma-apply-lookandfeel"_s, {u"--apply"_s, packageIdFor(family, variant, mode)}, true);

    // 2. Fonts
    const QJsonObject fonts = apply.value(u"fonts").toObject();
    bool wroteFont = false;
    for (const auto &slot : fontSlots) {
        const QJsonArray font = fonts.value(slot.name).toArray();
        // ["family", size] or ["family", size, "bold"] (XP's caption is
        // Trebuchet MS 10 bold).
        const bool weightOk = font.size() < 3 || font[2].toString() == u"bold";
        if (font.size() >= 2 && font.size() <= 3 && font[0].isString() && font[1].isDouble() && weightOk) {
            plan.actions << write(u"kdeglobals"_s, slot.group, slot.key, fontEntry(font[0].toString(), font[1].toDouble(), font.size() == 3));
            wroteFont = true;
        } else if (fonts.contains(slot.name)) {
            plan.warnings << u"apply.fonts.%1 must be [\"family\", size] or [\"family\", size, \"bold\"]"_s.arg(slot.name);
        }
    }
    // Running Qt programs - KWin's decoration among them, whose caption font
    // is [WM] activeFont - read fonts once; this is the signal Plasma's own
    // font settings send so that they read them again. Without it the window
    // titles keep the previous style's font until the next login.
    if (wroteFont) {
        plan.actions << run(u"dbus-send"_s, {u"--session"_s, u"--type=signal"_s, u"/KDEPlatformTheme"_s, u"org.kde.KDEPlatformTheme.refreshFonts"_s});
    }

    // 2b. Icon theme and Qt style. The global style writes these itself, but
    // it does so through Plasma's look-and-feel manager, which silently skips
    // files it does not know; writing them here keeps a style change working
    // even when that step does nothing (no session, an older Plasma).
    QString icons = apply.value(u"icons").toString();
    if (!icons.isEmpty()) {
        // A style's icon theme may be a package that is not installed: Windows
        // 10's pictures are Microsoft's, so they are built on the machine and
        // installed only when someone has built them. Then the style says
        // Win10 and there is no such theme, and writing the name leaves the
        // desktop without icons at all - so fall back to Breeze, the theme
        // Plasma itself names, rather than to nothing.
        if (QStandardPaths::locate(QStandardPaths::GenericDataLocation, u"icons/%1"_s.arg(icons),
                                   QStandardPaths::LocateDirectory).isEmpty()) {
            plan.warnings << u"the icon theme '%1' is not installed; Breeze icons are used"_s.arg(icons);
            icons = u"breeze"_s;
        }
        plan.actions << write(u"kdeglobals"_s, u"Icons"_s, u"Theme"_s, icons);
    }
    const QString widgetStyle = apply.value(u"widgetStyle").toString();
    if (!widgetStyle.isEmpty()) {
        plan.actions << write(u"kdeglobals"_s, u"KDE"_s, u"widgetStyle"_s, widgetStyle);
    }
    // 2c. The window decoration. Plasma's look-and-feel manager sets the
    // plugin library and the buttons but not the theme name - checked over ssh,
    // where [org.kde.kdecoration2] comes out with the library and no `theme`,
    // i.e. a style without its frame. The keys are repeated here, as the icon
    // theme and the widget style are, and step 7's reconfigure makes KWin read
    // them.
    const QJsonObject decoration = lookandfeel.value(u"kwinrc/org.kde.kdecoration2").toObject();
    for (auto key = decoration.constBegin(); key != decoration.constEnd(); ++key) {
        plan.actions << write(u"kwinrc"_s, u"org.kde.kdecoration2"_s, key.key(), key.value().toString());
    }

    // 2d. Program names and icons (T68). Our own .desktop files stand on top of
    // the system ones, so the programs themselves are untouched: the names
    // every style shares come from share/pingwin/apps.json, the style's
    // apply.apps adds what differs (its theme's pictures, its own wording).
    // Writing nothing here still removes what the previous style wrote.
    const QJsonObject apps = mergeJson(commonApps(), apply.value(u"apps").toObject());
    if (!apps.isEmpty()) {
        QVector<AppEntry> entries = makeAppEntries(apps, QLocale::system(), &plan.warnings);
        if (!appNames) {
            // One setting turns the whole thing off: pingwinrc [Apps] Names.
            entries.clear();
        }
        ApplyAction action;
        action.kind = ApplyAction::Kind::WriteApps;
        action.apps = entries;
        plan.actions << action;
    }

    // 3. Sounds
    const QString sounds = apply.value(u"sounds").toString();
    if (!sounds.isEmpty()) {
        plan.actions << write(u"kdeglobals"_s, u"Sounds"_s, u"Theme"_s, sounds);
    }

    // 4. KWin effects
    const QJsonObject effects = apply.value(u"effects").toObject();
    for (const auto &[listName, enabled] : {std::pair{u"enable"_s, true}, std::pair{u"disable"_s, false}}) {
        for (const QJsonValue &effect : effects.value(listName).toArray()) {
            plan.actions << write(u"kwinrc"_s, u"Plugins"_s, effect.toString() + u"Enabled"_s, enabled ? u"true"_s : u"false"_s);
        }
    }
    // An effect's own settings, kwinrc [Effect-<id>] key=value: a scripted
    // effect reads them through effect.readConfig() (T50's window animation
    // takes the style it belongs to this way). Numbers and switches are
    // written the way KConfig reads them back.
    const QJsonObject effectSettings = effects.value(u"config"_s).toObject();
    for (auto effect = effectSettings.constBegin(); effect != effectSettings.constEnd(); ++effect) {
        if (!effect.value().isObject()) {
            plan.warnings << u"apply.effects.config.%1 must be an object of settings"_s.arg(effect.key());
            continue;
        }
        const QJsonObject settings = effect.value().toObject();
        for (auto setting = settings.constBegin(); setting != settings.constEnd(); ++setting) {
            const QJsonValue &value = setting.value();
            QString text;
            if (value.isBool()) {
                text = value.toBool() ? u"true"_s : u"false"_s;
            } else if (value.isDouble()) {
                text = QString::number(value.toDouble(), 'g', 10);
            } else if (value.isString()) {
                text = value.toString();
            } else {
                plan.warnings << u"apply.effects.config.%1.%2 must be a string, a number or true/false"_s
                                         .arg(effect.key(), setting.key());
                continue;
            }
            plan.actions << write(u"kwinrc"_s, u"Effect-"_s + effect.key(), setting.key(), text);
        }
    }

    // 4b. The Alt+Tab switcher (T58). Each style has its own KWin QML package
    // (share/kwin/tabbox/pingwin_<family>), and KWin picks one by kwinrc
    // [TabBox] LayoutName - not the [WindowSwitcher] group an older style
    // declared, which KWin never read. Windows 7's list ends with the desktop,
    // so its model is asked for the desktop entry; Windows XP, 10 and 11 have
    // no such entry.
    const QJsonObject tabbox = apply.value(u"tabbox").toObject();
    if (!tabbox.isEmpty()) {
        const QString layout = tabbox.value(u"layout").toString();
        if (!layout.isEmpty()) {
            plan.actions << write(u"kwinrc"_s, u"TabBox"_s, u"LayoutName"_s, layout);
        } else {
            plan.warnings << u"apply.tabbox.layout must be the name of a switcher package"_s;
        }
        if (tabbox.contains(u"showDesktop")) {
            const QJsonValue desktop = tabbox.value(u"showDesktop"_s);
            if (desktop.isBool()) {
                plan.actions << write(u"kwinrc"_s, u"TabBox"_s, u"ShowDesktopMode"_s, desktop.toBool() ? u"1"_s : u"0"_s);
            } else {
                plan.warnings << u"apply.tabbox.showDesktop must be true or false"_s;
            }
        }
    }

    // 4c. KWin's own settings, kwinrc [Group] key=value: what a style needs
    // KWin to do the same way in every style and to undo what another style
    // set (T57 turns snapping off in XP, where Windows XP has none, and back
    // on in the others). An empty value removes the key, as `write` does
    // everywhere else.
    const QJsonObject kwinSettings = apply.value(u"kwinrc").toObject();
    for (auto group = kwinSettings.constBegin(); group != kwinSettings.constEnd(); ++group) {
        if (!group.value().isObject()) {
            plan.warnings << u"apply.kwinrc.%1 must be an object of settings"_s.arg(group.key());
            continue;
        }
        const QJsonObject settings = group.value().toObject();
        for (auto setting = settings.constBegin(); setting != settings.constEnd(); ++setting) {
            const QJsonValue &value = setting.value();
            QString text;
            if (value.isBool()) {
                text = value.toBool() ? u"true"_s : u"false"_s;
            } else if (value.isDouble()) {
                text = QString::number(value.toDouble(), 'g', 10);
            } else if (value.isString()) {
                text = value.toString();
            } else {
                plan.warnings << u"apply.kwinrc.%1.%2 must be a string, a number or true/false"_s
                                         .arg(group.key(), setting.key());
                continue;
            }
            plan.actions << write(u"kwinrc"_s, group.key(), setting.key(), text);
        }
    }

    // 5. Silence. Plasma shows several things of its own that Windows does
    // not: the welcome centre on the first login and after an update, the
    // yearly donation request, the "new system release" notice at every
    // login, the browser integration reminder, and the device notifier
    // flying out over the taskbar when a disk is plugged in. Each is turned
    // off through the setting of the program that shows it - nothing is
    // removed or uninstalled, and the same block is in every style.
    const QJsonObject quiet = apply.value(u"quiet").toObject();
    // kded modules: [Module-<name>] autoload=false in kded5rc (the file
    // KF6's kded6 reads, despite the name).
    for (const QJsonValue &module : quiet.value(u"kded").toArray()) {
        if (module.isString()) {
            plan.actions << write(u"kded5rc"_s, u"Module-%1"_s.arg(module.toString()), u"autoload"_s, u"false"_s);
        } else {
            plan.warnings << u"apply.quiet.kded must be a list of module names"_s;
        }
    }
    // kded6 reads the file once at start: this is what makes a switch work
    // without a new login (the same call kded's own settings page sends).
    if (quiet.value(u"kded"_s).isArray()) {
        ApplyAction reload;
        reload.kind = ApplyAction::Kind::DBusCall;
        reload.service = u"org.kde.kded6"_s;
        reload.path = u"/kded"_s;
        reload.interface = u"org.kde.kded6"_s;
        reload.method = u"reconfigure"_s;
        plan.actions << reload;
    }
    // Plain config entries: file -> group -> key, the shape apply.shortcuts
    // uses. The Discover notifier is not off: it keeps one notification
    // about updates a day (UPD-003), which is its default interval, written
    // here so that it stays so.
    const auto writeConfigTree = [&plan](const QJsonObject &tree, auto &&makeAction) {
        for (auto file = tree.constBegin(); file != tree.constEnd(); ++file) {
            const QJsonObject groups = file.value().toObject();
            for (auto group = groups.constBegin(); group != groups.constEnd(); ++group) {
                const QJsonObject keys = group.value().toObject();
                for (auto key = keys.constBegin(); key != keys.constEnd(); ++key) {
                    plan.actions << makeAction(file.key(), group.key(), key.key(), key.value().toString());
                }
            }
        }
    };
    writeConfigTree(quiet.value(u"config"_s).toObject(), [](const QString &file, const QString &group, const QString &key, const QString &value) {
        return write(file, group, key, value);
    });
    // Settings of an applet (the device notifier's popup): the applet's own
    // "Configuration" group in the shell's appletsrc, found by plugin name.
    writeConfigTree(quiet.value(u"applets"_s).toObject(), [](const QString &plugin, const QString &group, const QString &key, const QString &value) {
        return applet(plugin, group, key, value);
    });

    // 5b. The desktop's own icons (T52): "Recycle Bin" and "This PC", on the
    // wallpaper in each style. They are the desktop containment's settings, in
    // the appletsrc under its own [Configuration][General], and its switch
    // "arrangement" is the grid's flow: DESK-001 wants the icons in columns,
    // Windows' own way, not the row-first flow Plasma defaults to.
    const QJsonObject desktop = apply.value(u"desktop").toObject();
    if (!desktop.isEmpty()) {
        // A containment keeps its settings in its own group, not in the
        // [Configuration] group an applet inside one gets.
        const auto desktopKey = [&plan](const QString &key, const QString &value) {
            return containment(u"io.gitgud.wackyideas.desktopcontainment"_s, u"General"_s, key, value);
        };
        if (desktop.contains(u"arrangement")) {
            const int arrangement = desktop.value(u"arrangement").toInt(-1);
            if (arrangement == 0 || arrangement == 1) {
                plan.actions << desktopKey(u"arrangement"_s, QString::number(arrangement));
            } else {
                plan.warnings << u"apply.desktop.arrangement must be 0 (rows) or 1 (columns)"_s;
            }
        }
        for (const QString &key : {u"showTrashIcon"_s, u"showComputerIcon"_s}) {
            if (!desktop.contains(key)) {
                continue;
            }
            const QJsonValue value = desktop.value(key);
            if (value.isBool()) {
                plan.actions << desktopKey(key, value.toBool() ? u"true"_s : u"false"_s);
            } else {
                plan.warnings << u"apply.desktop.%1 must be true or false"_s.arg(key);
            }
        }
    }

    // 6. Programs for the rest
    const QJsonObject cursor = apply.value(u"cursor").toObject();
    const QString cursorTheme = cursor.value(u"theme").toString();
    if (!cursorTheme.isEmpty()) {
        QStringList args{cursorTheme};
        if (cursor.contains(u"size")) {
            args << u"--size"_s << QString::number(cursor.value(u"size").toInt());
        }
        plan.actions << run(u"plasma-apply-cursortheme"_s, args);
    }
    // 6b. Keyboard shortcuts: a Windows set of key bindings for every style,
    // written straight into kglobalshortcutsrc (group, key, "shortcut,default,name").
    const QJsonObject shortcuts = apply.value(u"shortcuts").toObject();
    for (auto file = shortcuts.constBegin(); file != shortcuts.constEnd(); ++file) {
        const QJsonObject groups = file.value().toObject();
        for (auto group = groups.constBegin(); group != groups.constEnd(); ++group) {
            const QJsonObject keys = group.value().toObject();
            for (auto key = keys.constBegin(); key != keys.constEnd(); ++key) {
                plan.actions << write(file.key(), group.key(), key.key(), key.value().toString());
            }
        }
    }
    // kglobalaccel reads the [services] group of kglobalshortcutsrc only when
    // it starts (it lives inside kwin in Plasma 6.8) and cannot be asked to
    // re-read it. A client's shortcuts are grabbed at once, so Win+E and
    // Ctrl+Shift+Esc are held by our autostarted process; start it here too,
    // or they stay dead until the next login.
    plan.actions << start(u"pingwin-shortcuts"_s);

    // 6c. Shortcuts of a KXMLGUI program. Dolphin has a ui.rc, and
    // KXMLGUIFactory reads the user's key bindings from the ActionProperties
    // section of that file (~/.local/share/kxmlgui5/dolphin/dolphinui.rc), not
    // from dolphinrc [Shortcuts]: KActionCollection::readSettings() - what
    // apply.shortcuts feeds - runs only for a client with no ui.rc at all. So
    // the Windows set of the explorer goes into the XML, and only the entries
    // named here: a key the user set in Dolphin's own shortcuts window stays.
    const QJsonObject actionShortcuts = apply.value(u"actionShortcuts").toObject();
    for (auto component = actionShortcuts.constBegin(); component != actionShortcuts.constEnd(); ++component) {
        const QJsonObject actions = component.value().toObject();
        QStringList entries;
        for (auto action = actions.constBegin(); action != actions.constEnd(); ++action) {
            if (!action.value().isString()) {
                plan.warnings << u"apply.actionShortcuts.%1.%2 must be a string"_s.arg(component.key(), action.key());
                continue;
            }
            entries << action.key() + u'=' + action.value().toString();
        }
        if (!entries.isEmpty()) {
            plan.actions << actionProperties(component.key(), entries);
        }
    }

    const QString rules = apply.value(u"windowRules").toString();
    if (!rules.isEmpty()) {
        plan.actions << run(u"aeroshell_update_default_rules"_s, {rules});
    }

    // 7. KWin picks up effects and rules
    ApplyAction reconfigure;
    reconfigure.kind = ApplyAction::Kind::DBusCall;
    reconfigure.service = u"org.kde.KWin"_s;
    reconfigure.path = u"/KWin"_s;
    reconfigure.interface = u"org.kde.KWin"_s;
    reconfigure.method = u"reconfigure"_s;
    plan.actions << reconfigure;

    // 7b. The desktop's wallpaper: the style's own wallpaper package, set
    // through the shell's scripting interface as the panel is. Plasma's
    // look-and-feel manager reads [Wallpaper] Image from the package and
    // paints it (scenes rely on that too), but over ssh - and in the first
    // moment after a style change - the desktops keep the picture they had,
    // so "the style is applied whole" was not true of the wallpaper. The
    // image plugin takes the package id and picks its contents/images_dark
    // itself when the colour scheme is dark (T18's night Bliss).
    const QString wallpaper = lookandfeel.value(u"Wallpaper"_s).toObject().value(u"Image"_s).toString();
    // The image plugin's `Image` is not the package id but the package's
    // folder as a URL (plasma-apply-wallpaperimage writes it the same way);
    // a bare name is not resolved and the picture stays as it was.
    const QString wallpaperPath = wallpaper.isEmpty()
        ? QString()
        : QStandardPaths::locate(QStandardPaths::GenericDataLocation, u"wallpapers/%1"_s.arg(wallpaper), QStandardPaths::LocateDirectory);
    if (!wallpaper.isEmpty() && wallpaperPath.isEmpty()) {
        plan.warnings << u"the wallpaper package '%1' is not installed"_s.arg(wallpaper);
    } else if (!wallpaperPath.isEmpty()) {
        // The package holds both pictures; the mode is written into the URL as
        // Plasma's "always this variant" fragment. Without it a light<->dark
        // switch inside one package (XP light -> XP dark) changes no value and
        // the desktop keeps the cached picture: the night Bliss stayed after
        // going back to light XP.
        QString quoted = u"file://%1#%2"_s.arg(wallpaperPath, mode);
        quoted.replace(u'\\', u"\\\\"_s).replace(u'\'', u"\\'"_s);
        ApplyAction setWallpaper;
        setWallpaper.kind = ApplyAction::Kind::DBusCall;
        setWallpaper.service = u"org.kde.plasmashell"_s;
        setWallpaper.path = u"/PlasmaShell"_s;
        setWallpaper.interface = u"org.kde.PlasmaShell"_s;
        setWallpaper.method = u"evaluateScript"_s;
        setWallpaper.dbusArguments = {
            u"desktops().forEach(function (d) { d.wallpaperPlugin = 'org.kde.image'; "
            u"d.currentConfigGroup = ['Wallpaper', 'org.kde.image', 'General']; "
            u"d.writeConfig('Image', '%1'); });"_s.arg(quoted)};
        plan.actions << setWallpaper;
    }

    // 8. The taskbar: its height, where its Start button sits and what its
    // right end and notification area do. Only plasmashell can change a live
    // panel, through its scripting interface. Side panels are left alone: their
    // size is a width, and Windows has no taskbar on a side. ATP's panel keeps
    // its own thickness setting and applies it on every start of the shell, so
    // that has to be written too.
    const QJsonObject panel = apply.value(u"panel").toObject();
    const QJsonObject tray = apply.value(u"tray").toObject();
    const QJsonObject tasks = apply.value(u"tasks").toObject();
    if (panel.contains(u"height") || panel.contains(u"startCentred") || panel.contains(u"showDesktopButton") || panel.contains(u"locked") || !tray.isEmpty()
        || !tasks.isEmpty()) {
        QStringList statements;
        bool valid = false;
        const auto panelKey = [&statements](const QString &key, const QString &value) {
            statements << u"if (p.type == 'io.gitgud.wackyideas.panel') { p.currentConfigGroup = ['General']; p.writeConfig('%1', %2); }"_s.arg(key, value);
        };
        const auto trayKey = [&statements](const QString &key, const QString &value) {
            statements << u"p.widgets().forEach(function (w) { if (w.type.indexOf('systemtray') >= 0) { w.currentConfigGroup = ['General']; w.writeConfig('%1', %2); } });"_s.arg(key, value);
        };
        if (panel.contains(u"height")) {
            const int height = panel.value(u"height").toInt();
            if (height > 0) {
                statements << u"p.height = %1;"_s.arg(height);
                statements << u"if (p.type == 'io.gitgud.wackyideas.panel') { p.currentConfigGroup = ['General']; p.writeConfig('panelThickness', %1); }"_s.arg(height);
                valid = true;
            } else {
                plan.warnings << u"apply.panel.height must be a positive number of pixels"_s;
            }
        }
        if (panel.contains(u"startCentred")) {
            const QJsonValue centred = panel.value(u"startCentred");
            if (centred.isBool()) {
                statements << u"if (p.type == 'io.gitgud.wackyideas.panel') { p.currentConfigGroup = ['General']; p.writeConfig('startCentred', %1); }"_s
                                  .arg(centred.toBool() ? u"true"_s : u"false"_s);
                valid = true;
            } else {
                plan.warnings << u"apply.panel.startCentred must be true or false"_s;
            }
        }
        if (panel.contains(u"showDesktopButton")) {
            const QJsonValue button = panel.value(u"showDesktopButton");
            if (button.isBool()) {
                panelKey(u"showDesktopButton"_s, button.toBool() ? u"true"_s : u"false"_s);
                valid = true;
            } else {
                plan.warnings << u"apply.panel.showDesktopButton must be true or false"_s;
            }
        }
        if (panel.contains(u"locked")) {
            const QJsonValue locked = panel.value(u"locked");
            if (locked.isBool()) {
                panelKey(u"locked"_s, locked.toBool() ? u"true"_s : u"false"_s);
                valid = true;
            } else {
                plan.warnings << u"apply.panel.locked must be true or false"_s;
            }
        }
        if (tray.contains(u"hiddenArea")) {
            const QString area = tray.value(u"hiddenArea").toString();
            if (area == u"panel" || area == u"popup") {
                trayKey(u"hiddenArea"_s, u"'%1'"_s.arg(area));
                valid = true;
            } else {
                plan.warnings << u"apply.tray.hiddenArea must be \"panel\" or \"popup\""_s;
            }
        }
        if (tray.contains(u"hideInactive")) {
            const QJsonValue hide = tray.value(u"hideInactive");
            if (hide.isBool()) {
                // Windows' wording is the opposite of Plasma's key.
                trayKey(u"showAllItems"_s, hide.toBool() ? u"false"_s : u"true"_s);
                valid = true;
            } else {
                plan.warnings << u"apply.tray.hideInactive must be true or false"_s;
            }
        }
        // The task buttons of each Windows (T21): XP shows the window title and
        // groups only when the taskbar is full; 7, 10 and 11 show icons only and
        // always group. The Aero glow that follows the mouse is 7's alone.
        const auto taskKey = [&statements](const QString &key, const QString &value) {
            statements << u"p.widgets().forEach(function (w) { if (w.type == 'io.gitgud.wackyideas.seventasks') { w.currentConfigGroup = ['General']; w.writeConfig('%1', %2); } });"_s.arg(key, value);
        };
        static const QList<std::pair<QString, QString>> taskBools = {
            {u"labels"_s, u"showLabels"_s},
            {u"groupOnlyWhenFull"_s, u"onlyGroupWhenFull"_s},
            {u"glow"_s, u"disableHottracking"_s},
        };
        for (const auto &[jsonKey, configKey] : taskBools) {
            if (!tasks.contains(jsonKey)) {
                continue;
            }
            const QJsonValue v = tasks.value(jsonKey);
            if (!v.isBool()) {
                plan.warnings << u"apply.tasks.%1 must be true or false"_s.arg(jsonKey);
                continue;
            }
            // "glow" is the opposite of the task manager's key.
            const bool on = configKey == u"disableHottracking" ? !v.toBool() : v.toBool();
            taskKey(configKey, on ? u"true"_s : u"false"_s);
            valid = true;
        }
        if (valid) {
            ApplyAction resize;
            resize.kind = ApplyAction::Kind::DBusCall;
            resize.service = u"org.kde.plasmashell"_s;
            resize.path = u"/PlasmaShell"_s;
            resize.interface = u"org.kde.PlasmaShell"_s;
            resize.method = u"evaluateScript"_s;
            resize.dbusArguments = {
                u"panels().forEach(function (p) { if (p.location != 'top' && p.location != 'bottom') return; "
                + statements.join(u' ') + u" });"_s};
            plan.actions << resize;
        }
    }

    // 9. The screen's scale (T41). XP was drawn for 96 DPI, and its own answer
    // to a large screen was Display Properties' "Large size (120 DPI)": the
    // whole interface at 125 %, not a bigger taskbar alone. Plasma has the same
    // handle - the screen scale in KScreen - and a style asks for it through
    // apply.display.scale, with the logical width below which it makes no
    // sense (at 125 % a 1920 screen reports 1536, so a person who scaled it
    // themselves is left alone; the scale is only set while it is still 100 %).
    // Going to a style that does not ask for it puts 100 % back, but only when
    // this mark says a style set the scale: a camera, DPI or the person's own
    // 125 % must survive a style change.
    const QJsonObject displaySettings = apply.value(u"display").toObject();
    const bool wantsScale = displaySettings.contains(u"scale");
    const double wantedScale = displaySettings.value(u"scale").toDouble(0.0);
    const int minWidth = displaySettings.value(u"whenLogicalWidthOver"_s).toInt(0);
    if (wantsScale && wantedScale <= 0.0) {
        plan.warnings << u"apply.display.scale must be a positive scale factor (1.25 for XP's 120 DPI)"_s;
    } else if (wantsScale && display.valid) {
        if (display.scale == 1.0 && display.logicalWidth() > minWidth) {
            QString number = QString::number(wantedScale, 'g', 4);
            // The mark after the call: a kscreen-doctor that is missing or
            // refuses leaves the screen as it was, and nothing claims a style
            // scaled it.
            plan.actions << run(u"kscreen-doctor"_s, {u"output.%1.scale.%2"_s.arg(display.output, number)});
            plan.actions << write(u"pingwinrc"_s, u"Display"_s, u"ScaledByStyle"_s, display.output);
        }
    } else if (!wantsScale && display.valid && !display.scaledByStyle.isEmpty()) {
        plan.actions << run(u"kscreen-doctor"_s, {u"output.%1.scale.1"_s.arg(display.scaledByStyle)});
        plan.actions << write(u"pingwinrc"_s, u"Display"_s, u"ScaledByStyle"_s, QString());
    }

    // 10. Remember it for when a foreign look-and-feel is applied later
    ApplyAction save;
    save.kind = ApplyAction::Kind::SaveLastApplied;
    save.family = family;
    save.variant = variant;
    save.mode = mode;
    plan.actions << save;

    return plan;
}

int runProgram(const QString &program, const QStringList &arguments)
{
    if (QStandardPaths::findExecutable(program).isEmpty()) {
        return -2;
    }
    return QProcess::execute(program, arguments);
}

namespace
{
/// Writes one setting of every applet of a given plugin into the shell's
/// appletsrc, under the applet's own [Configuration][<group>]. The panel's
/// applets are reachable from plasmashell's scripting, but the tray's nested
/// items (the device notifier among them) are not: they live in the tray
/// applet's own [Applets][N] group, so the file is walked for the plugin name.
bool writeAppletConfig(const QString &plugin, const QString &groupName, const QString &key, const QString &value)
{
    bool found = false;
    const QStringList files = QDir(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation))
                                  .entryList({u"plasma-*-appletsrc"_s}, QDir::Files);
    for (const QString &name : files) {
        auto config = KSharedConfig::openConfig(name, KConfig::NoGlobals);
        bool changed = false;
        const std::function<void(const KConfigGroup &)> walk = [&](const KConfigGroup &group) {
            if (group.readEntry(u"plugin"_s, QString()) == plugin) {
                KConfigGroup target = group.group(u"Configuration"_s).group(groupName);
                target.writeEntry(key, value, KConfig::Notify);
                found = changed = true;
            }
            const QStringList children = group.groupList();
            for (const QString &child : children) {
                walk(group.group(child));
            }
        };
        for (const QString &name : config->groupList()) {
            walk(config->group(name));
        }
        if (changed) {
            config->sync();
        }
    }
    return found;
}
/// The same for a containment: Plasma keeps a containment's own settings in
/// the containment's group itself ("[Containments][1][General]"), while an
/// applet inside one is under "[Configuration][...]". Writing the applet's
/// shape for a containment leaves the style's settings where nothing reads
/// them (T52).
bool writeContainmentConfig(const QString &plugin, const QString &groupName, const QString &key, const QString &value)
{
    bool found = false;
    const QStringList files = QDir(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation))
                                  .entryList({u"plasma-*-appletsrc"_s}, QDir::Files);
    for (const QString &name : files) {
        auto config = KSharedConfig::openConfig(name, KConfig::NoGlobals);
        bool changed = false;
        const std::function<void(const KConfigGroup &)> walk = [&](const KConfigGroup &group) {
            if (group.readEntry(u"plugin"_s, QString()) == plugin) {
                KConfigGroup target = group.group(groupName);
                target.writeEntry(key, value, KConfig::Notify);
                found = changed = true;
            }
            const QStringList children = group.groupList();
            for (const QString &child : children) {
                walk(group.group(child));
            }
        };
        for (const QString &name : config->groupList()) {
            walk(config->group(name));
        }
        if (changed) {
            config->sync();
        }
    }
    return found;
}
/// Writes action shortcuts into an app's local KXMLGUI file, keeping whatever
/// is already there: Dolphin's own shortcuts window saves the whole merged
/// document there, so the file is edited, not replaced. A shortcut list is
/// written as KDE writes it ("Ctrl+L; Alt+D" - QKeySequence::listToString joins
/// with "; ", not ", ", and QKeySequence::fromString reads only the first key
/// of a ", "-separated list); an empty one as an empty attribute,
/// which clears the key (`none` would be read as a key sequence of its own and
/// collide with the next emptied action - Dolphin then starts with "Два
/// действия ... привязаны к одной комбинации клавиш").
bool writeActionProperties(const QString &component, const QStringList &entries)
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + u"/kxmlgui5/"_s + component;
    const QString path = dir + u'/' + component + u"ui.rc"_s;
    QDomDocument doc;
    QFile existing(path);
    if (existing.exists()) {
        if (!existing.open(QIODevice::ReadOnly) || !doc.setContent(&existing)) {
            return false;
        }
    }
    QDomElement root = doc.documentElement();
    if (root.isNull()) {
        root = doc.createElement(u"gui"_s);
        root.setAttribute(u"version"_s, u"1"_s);
        root.setAttribute(u"name"_s, component);
        doc.appendChild(root);
    }
    QDomElement properties;
    for (QDomElement e = root.firstChildElement(); !e.isNull(); e = e.nextSiblingElement()) {
        if (e.tagName() == u"ActionProperties"_s
            && (e.attribute(u"scheme"_s, u"Default"_s) == u"Default"_s)) {
            properties = e;
            break;
        }
    }
    if (properties.isNull()) {
        properties = doc.createElement(u"ActionProperties"_s);
        properties.setAttribute(u"scheme"_s, u"Default"_s);
        root.appendChild(properties);
    }
    for (const QString &entry : entries) {
        const qsizetype eq = entry.indexOf(u'=');
        if (eq <= 0) {
            continue;
        }
        const QString name = entry.left(eq);
        QString shortcut = entry.mid(eq + 1).trimmed();
        if (shortcut == u"none"_s) {
            shortcut.clear(); // KConfig's way of saying "no key"; the XML says it with an empty attribute
        }
        QDomElement action;
        for (QDomElement e = properties.firstChildElement(); !e.isNull(); e = e.nextSiblingElement()) {
            if (e.attribute(u"name"_s) == name) {
                action = e;
                break;
            }
        }
        if (action.isNull()) {
            action = doc.createElement(u"Action"_s);
            action.setAttribute(u"name"_s, name);
            properties.appendChild(action);
        }
        action.setAttribute(u"shortcut"_s, shortcut);
    }
    QDir().mkpath(dir);
    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly)) {
        return false;
    }
    file.write(doc.toByteArray(4));
    return file.commit();
}
} // namespace

ApplyResult executeApplyPlan(const ApplyPlan &plan, const ProgramRunner &runner)
{
    ApplyResult result;
    QList<KSharedConfigPtr> written;

    auto flush = [&written] {
        for (const auto &config : std::as_const(written)) {
            config->sync();
        }
        written.clear();
    };

    for (const ApplyAction &action : plan.actions) {
        switch (action.kind) {
        case ApplyAction::Kind::Run: {
            flush(); // programs may read what we wrote
            const int code = runner(action.program, action.arguments);
            if (code != 0) {
                const QString why = code == -2 ? u"not found"_s : u"exit code %1"_s.arg(code);
                result.messages << u"%1: %2"_s.arg(action.program, why);
                if (action.required) {
                    result.ok = false;
                    return result;
                }
            }
            break;
        }
        case ApplyAction::Kind::Start: {
            flush();
            if (!QProcess::startDetached(action.program, action.arguments)) {
                result.messages << u"%1: not found"_s.arg(action.program);
            }
            break;
        }
        case ApplyAction::Kind::WriteConfig: {
            auto config = KSharedConfig::openConfig(action.file, KConfig::NoGlobals);
            // Nested groups are written "outer][inner", the way a look-and-feel
            // `defaults` file names them ([services][org.kde.dolphin.desktop]);
            // KConfigGroup escapes a "]" in one name, so they are chained.
            const QStringList parts = action.group.split(u"]["_s);
            KConfigGroup group(config, parts.first());
            for (qsizetype i = 1; i < parts.size(); ++i) {
                group = group.group(parts.at(i));
            }
            // An empty value removes the key: that is how a mark is taken
            // back (pingwinrc [Display] ScaledByStyle, T41).
            if (action.value.isEmpty()) {
                group.deleteEntry(action.key);
            } else {
                group.writeEntry(action.key, action.value, KConfig::Notify);
            }
            if (!written.contains(config)) {
                written << config;
            }
            break;
        }
        case ApplyAction::Kind::WriteActionProperties: {
            if (!writeActionProperties(action.file, action.entries)) {
                result.messages << u"%1: could not write the shortcuts into its ui.rc"_s.arg(action.file);
            }
            break;
        }
        case ApplyAction::Kind::WriteContainmentConfig: {
            if (!writeContainmentConfig(action.plugin, action.group, action.key, action.value)) {
                result.messages << u"%1: no such containment, %2 not written"_s.arg(action.plugin, action.key);
            }
            break;
        }
        case ApplyAction::Kind::WriteAppletConfig: {            if (!writeAppletConfig(action.plugin, action.group, action.key, action.value)) {
                result.messages << u"%1: no such applet, %2 not written"_s.arg(action.plugin, action.key);
            }
            break;
        }
        case ApplyAction::Kind::DBusCall: {
            flush();
            auto message = QDBusMessage::createMethodCall(action.service, action.path, action.interface, action.method);
            for (const QString &argument : action.dbusArguments) {
                message << argument;
            }
            if (!QDBusConnection::sessionBus().send(message)) {
                result.messages << u"D-Bus call %1.%2 failed"_s.arg(action.interface, action.method);
            }
            break;
        }
        case ApplyAction::Kind::WriteApps: {
            if (writeAppEntries(action.apps, &result.messages)) {
                // Plasma's menus, the search and the task buttons read the
                // programs through KService's cache: without this the old names
                // and pictures stay until the next login.
                if (runner(u"kbuildsycoca6"_s, {}) != 0) {
                    result.messages << u"kbuildsycoca6: the new names show after the next login"_s;
                }
            }
            break;
        }
        case ApplyAction::Kind::SaveLastApplied: {
            StyleInfo info;
            info.family = action.family;
            info.variant = action.variant;
            info.mode = action.mode;
            saveLastApplied(KSharedConfig::openConfig(u"pingwinrc"_s, KConfig::NoGlobals), info);
            break;
        }
        }
    }
    flush();
    return result;
}

} // namespace Pingwin
