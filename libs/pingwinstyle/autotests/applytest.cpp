// SPDX-License-Identifier: LGPL-2.1-or-later

#include <QDomDocument>
#include <QDir>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QMap>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QTest>

#include <KConfigGroup>
#include <KSharedConfig>

#include "applyplan.h"
#include "stylecatalog.h"

using namespace Pingwin;
using namespace Qt::StringLiterals;

namespace
{
QList<ApplyAction> ofKind(const ApplyPlan &plan, ApplyAction::Kind kind)
{
    QList<ApplyAction> out;
    for (const auto &a : plan.actions) {
        if (a.kind == kind) {
            out << a;
        }
    }
    return out;
}

const ApplyAction *findWrite(const ApplyPlan &plan, const QString &file, const QString &group, const QString &key)
{
    for (const auto &a : plan.actions) {
        if (a.kind == ApplyAction::Kind::WriteConfig && a.file == file && a.group == group && a.key == key) {
            return &a;
        }
    }
    return nullptr;
}

const ApplyAction *findApplet(const ApplyPlan &plan, const QString &plugin, const QString &group, const QString &key)
{
    for (const auto &a : plan.actions) {
        if (a.kind == ApplyAction::Kind::WriteAppletConfig && a.plugin == plugin && a.group == group && a.key == key) {
            return &a;
        }
    }
    return nullptr;
}

const ApplyAction *findContainment(const ApplyPlan &plan, const QString &plugin, const QString &group, const QString &key)
{
    for (const auto &a : plan.actions) {
        if (a.kind == ApplyAction::Kind::WriteContainmentConfig && a.plugin == plugin && a.group == group && a.key == key) {
            return &a;
        }
    }
    return nullptr;
}

// Without D-Bus calls, so tests never reconfigure the running KWin, and
// without starting programs, so they never leave a process behind.
ApplyPlan withoutDBus(ApplyPlan plan)
{
    plan.actions.removeIf([](const ApplyAction &a) {
        return a.kind == ApplyAction::Kind::DBusCall || a.kind == ApplyAction::Kind::Start;
    });
    return plan;
}

QString readEntry(const QString &file, const QString &group, const QString &key)
{
    auto config = KSharedConfig::openConfig(file, KConfig::NoGlobals);
    config->reparseConfiguration();
    return KConfigGroup(config, group).readEntry(key, QString());
}
} // namespace

class ApplyTest : public QObject
{
    Q_OBJECT

    StyleCatalog m_repoCatalog; // the real styles/ of the repository

private Q_SLOTS:
    void initTestCase()
    {
        QStandardPaths::setTestModeEnabled(true);
        m_repoCatalog.load({QStringLiteral(STYLES_DIR)});
        QVERIFY(m_repoCatalog.errors().isEmpty());
        // The shell's appletsrc, as far as the applier sees it: the tray's
        // nested items are applets of their own, stored under the tray applet.
        QDir().mkpath(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation));
        // The wallpaper packages the styles name, as far as the applier looks
        // for them: it writes the package's folder as the desktop's Image.
        for (const auto &name : {u"XPLuna"_s, u"Seven"_s, u"Ten"_s, u"Eleven"_s}) {
            QDir().mkpath(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + u"/wallpapers/" + name);
        }
        // The programs' names (T68): the repository's, whether installed or not.
        const QString apps = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + u"/pingwin"_s;
        QVERIFY(QDir().mkpath(apps));
        QFile::remove(apps + u"/apps.json"_s);
        QVERIFY(QFile::copy(QStringLiteral(STYLES_DIR "/../misc/apps.json"), apps + u"/apps.json"_s));
        // The icon themes the styles name, as far as the applier looks for them
        // (T73): a style whose icon theme is not installed falls back to Breeze.
        for (const auto &name : {u"XPLuna"_s, u"Win10"_s}) {
            QDir().mkpath(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + u"/icons/" + name);
        }
        QFile appletsrc(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + u"/plasma-test-appletsrc"_s);
        QVERIFY(appletsrc.open(QIODevice::WriteOnly));
        appletsrc.write("[Containments][1]\nplugin=io.gitgud.wackyideas.desktopcontainment\n\n"
                        "[Containments][2][Applets][5]\nplugin=io.gitgud.wackyideas.systemtray\n\n"
                        "[Containments][2][Applets][5][Applets][9]\nplugin=org.kde.plasma.devicenotifier\n");
        appletsrc.close();
    }

    void cleanup()
    {
        for (const auto &name : {u"kdeglobals"_s, u"kwinrc"_s, u"pingwinrc"_s, u"kded5rc"_s, u"PlasmaDiscoverUpdates"_s}) {
            QFile::remove(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + u'/' + name);
            KSharedConfig::openConfig(name, KConfig::NoGlobals)->reparseConfiguration();
        }
        KSharedConfig::openConfig(u"plasma-test-appletsrc"_s, KConfig::NoGlobals)->reparseConfiguration();
        // Our .desktop overrides, should a test have stopped before removing
        // them itself (T68).
        const QString applications = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + u"/applications"_s;
        for (const QFileInfo &info : QDir(applications).entryInfoList({u"*.desktop"_s}, QDir::Files)) {
            QFile file(info.filePath());
            if (file.open(QIODevice::ReadOnly) && QString::fromUtf8(file.readAll()).contains(u"X-Pingwin-App="_s)) {
                file.close();
                QFile::remove(info.filePath());
            }
        }
    }

    void merge()
    {
        const QJsonObject base{{u"a"_s, 1}, {u"o"_s, QJsonObject{{u"x"_s, 1}, {u"y"_s, 2}}}, {u"l"_s, QJsonArray{1, 2}}};
        const QJsonObject over{{u"o"_s, QJsonObject{{u"y"_s, 3}}}, {u"l"_s, QJsonArray{9}}, {u"b"_s, 2}};
        const QJsonObject expected{{u"a"_s, 1}, {u"b"_s, 2}, {u"o"_s, QJsonObject{{u"x"_s, 1}, {u"y"_s, 3}}}, {u"l"_s, QJsonArray{9}}};
        QCOMPARE(mergeJson(base, over), expected);
    }

    void repoCatalog()
    {
        QVERIFY(m_repoCatalog.families().contains(u"7"_s));
        QCOMPARE(m_repoCatalog.familyName(u"7"_s), u"Windows 7"_s);
        QCOMPARE(m_repoCatalog.variants(u"7"_s), QStringList{u"aero"_s});
        QCOMPARE(m_repoCatalog.modes(u"7"_s, u"aero"_s), (QStringList{u"dark"_s, u"light"_s}));
        QVERIFY(m_repoCatalog.contains(u"7"_s, u"aero"_s, u"light"_s));
        QVERIFY(m_repoCatalog.contains(u"7"_s, u"aero"_s, u"dark"_s));
        QCOMPARE(packageIdFor(u"7"_s, u"aero"_s, u"light"_s), u"org.pingwin.7.aero.light"_s);
        QCOMPARE(packageIdFor(u"7"_s, u"aero"_s, u"dark"_s), u"org.pingwin.7.aero.dark"_s);

        QVERIFY(m_repoCatalog.families().contains(u"xp"_s));
        QCOMPARE(m_repoCatalog.familyName(u"xp"_s), u"Windows XP"_s);
        QCOMPARE(m_repoCatalog.variants(u"xp"_s), QStringList{u"blue"_s});
        const QStringList xpModes = m_repoCatalog.modes(u"xp"_s, u"blue"_s);
        const QStringList expectedXpModes{u"dark"_s, u"light"_s};
        QCOMPARE(xpModes, expectedXpModes);
        QVERIFY(m_repoCatalog.contains(u"xp"_s, u"blue"_s, u"light"_s));
        QVERIFY(m_repoCatalog.contains(u"xp"_s, u"blue"_s, u"dark"_s));
        QCOMPARE(packageIdFor(u"xp"_s, u"blue"_s, u"light"_s), u"org.pingwin.xp.blue.light"_s);
    }

    void catalogLayersAndErrors()
    {
        QTemporaryDir dir;
        auto writeFile = [&dir](const QString &name, const QByteArray &data) {
            QFile f(dir.filePath(name));
            QVERIFY(f.open(QIODevice::WriteOnly));
            f.write(data);
        };
        writeFile(u"xp.json"_s, R"({"family":"xp","name":"Windows XP",
            "apply":{"sounds":"XP","cursor":{"theme":"xp","size":32}},
            "variants":{"silver":{"apply":{"sounds":"Windows 7"},
              "modes":{"dark":{"apply":{"sounds":"Windows 7 Dark","cursor":{"size":48}}},"light":{}}}}})");
        writeFile(u"broken.json"_s, "{ nope");

        StyleCatalog catalog;
        catalog.load({dir.path()});
        QCOMPARE(catalog.errors().size(), 1);
        QCOMPARE(catalog.families(), QStringList{u"xp"_s});

        const QJsonObject dark = catalog.applySettings(u"xp"_s, u"silver"_s, u"dark"_s);
        QCOMPARE(dark.value(u"sounds").toString(), u"Windows 7 Dark"_s);
        QCOMPARE(dark.value(u"cursor").toObject().value(u"theme").toString(), u"xp"_s);
        QCOMPARE(dark.value(u"cursor").toObject().value(u"size").toInt(), 48);
        QCOMPARE(catalog.applySettings(u"xp"_s, u"silver"_s, u"light"_s).value(u"sounds").toString(), u"Windows 7"_s);
    }

    void plan7()
    {
        const ApplyPlan plan = buildApplyPlan(u"7"_s, u"aero"_s, u"light"_s, m_repoCatalog.applySettings(u"7"_s, u"aero"_s, u"light"_s));
        QVERIFY2(plan.warnings.isEmpty(), qPrintable(plan.warnings.join(u'\n')));

        // look-and-feel first, required
        const ApplyAction &first = plan.actions.first();
        QCOMPARE(first.kind, ApplyAction::Kind::Run);
        QCOMPARE(first.program, u"plasma-apply-lookandfeel"_s);
        QCOMPARE(first.arguments, (QStringList{u"--apply"_s, u"org.pingwin.7.aero.light"_s}));
        QVERIFY(first.required);

        // remembering the style last, after KWin is reconfigured
        QCOMPARE(plan.actions.last().kind, ApplyAction::Kind::SaveLastApplied);
        QCOMPARE(plan.actions.at(plan.actions.size() - 2).kind, ApplyAction::Kind::DBusCall);

        // 40 px taskbar, set after KWin is reconfigured
        const ApplyAction &resize = plan.actions.at(plan.actions.size() - 2);
        QCOMPARE(resize.service, u"org.kde.plasmashell"_s);
        QCOMPARE(resize.method, u"evaluateScript"_s);
        QCOMPARE(resize.dbusArguments.size(), 1);
        QVERIFY(resize.dbusArguments.first().contains(u"p.height = 40;"_s));
        // ... and kept by ATP's panel, which would restore its own thickness
        QVERIFY(resize.dbusArguments.first().contains(u"writeConfig('panelThickness', 40)"_s));

        // fonts as atpootb wrote them
        const auto *font = findWrite(plan, u"kdeglobals"_s, u"General"_s, u"font"_s);
        QVERIFY(font);
        QCOMPARE(font->value, u"Segoe UI,9,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"_s);
        QCOMPARE(findWrite(plan, u"kdeglobals"_s, u"General"_s, u"smallestReadableFont"_s)->value, u"Segoe UI,8,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"_s);
        QVERIFY(findWrite(plan, u"kdeglobals"_s, u"WM"_s, u"activeFont"_s));
        QCOMPARE(findWrite(plan, u"kdeglobals"_s, u"Sounds"_s, u"Theme"_s)->value, u"Windows 7"_s);

        // effects: 13 on / 16 off. Style 7 animates its windows with
        // AeroThemePlasma's own Aero effects (aeroglide for opening and closing
        // - the slight perspective tilt of Vista/7 - and squashaero for
        // minimize/restore); T50's own effect is on for the one action those do
        // not do, maximize and restore (T55), and XP's frame outline is off.
        int on = 0, off = 0;
        for (const auto &a : ofKind(plan, ApplyAction::Kind::WriteConfig)) {
            if (a.file == u"kwinrc" && a.group == u"Plugins") {
                (a.value == u"true" ? on : off)++;
            }
        }
        QCOMPARE(on, 13);
        QCOMPARE(off, 16);
        QCOMPARE(findWrite(plan, u"kwinrc"_s, u"Plugins"_s, u"aeroglassblurEnabled"_s)->value, u"true"_s);
        QCOMPARE(findWrite(plan, u"kwinrc"_s, u"Plugins"_s, u"blurEnabled"_s)->value, u"false"_s);
        QCOMPARE(findWrite(plan, u"kwinrc"_s, u"Plugins"_s, u"aeroglideEnabled"_s)->value, u"true"_s);
        QCOMPARE(findWrite(plan, u"kwinrc"_s, u"Plugins"_s, u"squashaeroEnabled"_s)->value, u"true"_s);
        QCOMPARE(findWrite(plan, u"kwinrc"_s, u"Plugins"_s, u"pingwin-windowanimEnabled"_s)->value, u"true"_s);
        QCOMPARE(findWrite(plan, u"kwinrc"_s, u"Plugins"_s, u"pingwin-xp-outlineEnabled"_s)->value, u"false"_s);
        QCOMPARE(findWrite(plan, u"kwinrc"_s, u"Plugins"_s, u"squashEnabled"_s)->value, u"false"_s);
        QCOMPARE(findWrite(plan, u"kwinrc"_s, u"Plugins"_s, u"libkwin_effect_smodsnapEnabled"_s)->value, u"true"_s);
        QCOMPARE(findWrite(plan, u"kwinrc"_s, u"Plugins"_s, u"pingwin-snapassistEnabled"_s)->value, u"false"_s);
        QCOMPARE(findWrite(plan, u"kwinrc"_s, u"Effect-pingwin-windowanim"_s, u"Style"_s)->value, u"7"_s);
        // Alt+Tab is 7's own switcher. KWin reads the layout from [TabBox],
        // not from the [WindowSwitcher] group the style used to name; its own
        // desktop entry stays off, because 7's switcher draws the desktop tile
        // itself (KWin's list only sometimes has a desktop client on Wayland).
        QCOMPARE(findWrite(plan, u"kwinrc"_s, u"TabBox"_s, u"LayoutName"_s)->value, u"pingwin_7"_s);
        QCOMPARE(findWrite(plan, u"kwinrc"_s, u"TabBox"_s, u"ShowDesktopMode"_s)->value, u"0"_s);
        QVERIFY(m_repoCatalog.lookandfeelSettings(u"7"_s, u"aero"_s, u"light"_s)
                    .value(u"kwinrc/WindowSwitcher"_s).toObject().isEmpty());
        // T57: 7 snaps (SMOD Snap draws its glass hint), so KWin's own quick
        // tiling stays as Windows has it
        QCOMPARE(findWrite(plan, u"kwinrc"_s, u"Windows"_s, u"ElectricBorderTiling"_s)->value, u"true"_s);
        QCOMPARE(findWrite(plan, u"kwinrc"_s, u"Windows"_s, u"ElectricBorderMaximize"_s)->value, u"true"_s);

        // programs atpootb ran
        QStringList programs;
        for (const auto &a : ofKind(plan, ApplyAction::Kind::Run)) {
            programs << a.program + u' ' + a.arguments.join(u' ');
        }
        QCOMPARE(programs,
                 (QStringList{
                     u"plasma-apply-lookandfeel --apply org.pingwin.7.aero.light"_s,
                     u"dbus-send --session --type=signal /KDEPlatformTheme org.kde.KDEPlatformTheme.refreshFonts"_s,
                     u"plasma-apply-cursortheme aero-drop --size 32"_s,
                     u"aeroshell_update_default_rules aeroshell.rules"_s,
                 }));
        // Style 7 draws Qt programs with our QStyle, as XP, 10 and 11 do. The
        // look-and-feel package itself cannot name a widget style: Plasma's
        // manager rewrites the [kdeglobals][KDE] group from contents/defaults
        // and drops widgetStyle, so styles/7.json leaves that group out and
        // the applier writes the key.
        QCOMPARE(findWrite(plan, u"kdeglobals"_s, u"KDE"_s, u"widgetStyle"_s)->value, u"pingwin"_s);
        QVERIFY(m_repoCatalog.lookandfeelSettings(u"7"_s, u"aero"_s, u"light"_s)
                    .value(u"kdeglobals/KDE"_s).toObject().isEmpty());
    }

    void plan7Dark()
    {
        const ApplyPlan plan = buildApplyPlan(u"7"_s, u"aero"_s, u"dark"_s, m_repoCatalog.applySettings(u"7"_s, u"aero"_s, u"dark"_s),
                                              m_repoCatalog.lookandfeelSettings(u"7"_s, u"aero"_s, u"dark"_s));
        QVERIFY2(plan.warnings.isEmpty(), qPrintable(plan.warnings.join(u'\n')));

        // the dark package of the same family and variant, applied first
        QCOMPARE(plan.actions.first().kind, ApplyAction::Kind::Run);
        QCOMPARE(plan.actions.first().program, u"plasma-apply-lookandfeel"_s);
        QCOMPARE(plan.actions.first().arguments, (QStringList{u"--apply"_s, u"org.pingwin.7.aero.dark"_s}));
        QVERIFY(plan.actions.first().required);

        // Aero Dark: the file id, not its display name (AGENTS.md, "Colour scheme")
        const QJsonObject lf = m_repoCatalog.lookandfeelSettings(u"7"_s, u"aero"_s, u"dark"_s);
        QCOMPARE(lf.value(u"kdeglobals/General"_s).toObject().value(u"ColorScheme"_s).toString(), u"AeroDark"_s);
        // the panel theme is dark in both modes; dark 7 needs no second one
        QCOMPARE(lf.value(u"plasmarc/Theme"_s).toObject().value(u"name"_s).toString(), u"Seven-Black"_s);
        QCOMPARE(lf.value(u"Wallpaper"_s).toObject().value(u"Image"_s).toString(), u"Seven"_s);
        // the SMOD frame and the Aero cursors stay: the task darkens windows,
        // menus and panels, not the glass
        QCOMPARE(lf.value(u"kwinrc/org.kde.kdecoration2"_s).toObject().value(u"library"_s).toString(), u"org.smod.smod"_s);
        QCOMPARE(lf.value(u"kcminputrc/Mouse"_s).toObject().value(u"cursorTheme"_s).toString(), u"aero-drop"_s);

        // Qt programs still take our QStyle, now in its dark tokens
        QCOMPARE(findWrite(plan, u"kdeglobals"_s, u"KDE"_s, u"widgetStyle"_s)->value, u"pingwin"_s);
        QCOMPARE(findWrite(plan, u"kdeglobals"_s, u"General"_s, u"font"_s)->value,
                 u"Segoe UI,9,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"_s);

        // the wallpaper URL names the mode, which is how the image plugin finds
        // contents/images_dark in the same package
        bool darkWallpaper = false;
        for (const auto &call : ofKind(plan, ApplyAction::Kind::DBusCall)) {
            darkWallpaper = darkWallpaper || call.dbusArguments.value(0).contains(u"wallpapers/Seven#dark'"_s);
        }
        QVERIFY(darkWallpaper);

        // the taskbar is the same 40 px panel, and the applied style is remembered as dark
        QCOMPARE(plan.actions.at(plan.actions.size() - 2).kind, ApplyAction::Kind::DBusCall);
        QVERIFY(plan.actions.at(plan.actions.size() - 2).dbusArguments.value(0).contains(u"p.height = 40;"_s));
        QCOMPARE(plan.actions.last().kind, ApplyAction::Kind::SaveLastApplied);
        QCOMPARE(plan.actions.last().mode, u"dark"_s);
    }

    void planXP()
    {
        const ApplyPlan plan = buildApplyPlan(u"xp"_s, u"blue"_s, u"light"_s, m_repoCatalog.applySettings(u"xp"_s, u"blue"_s, u"light"_s),
                                              m_repoCatalog.lookandfeelSettings(u"xp"_s, u"blue"_s, u"light"_s));
        QVERIFY2(plan.warnings.isEmpty(), qPrintable(plan.warnings.join(u'\n')));

        QCOMPARE(plan.actions.first().program, u"plasma-apply-lookandfeel"_s);
        QCOMPARE(plan.actions.first().arguments, (QStringList{u"--apply"_s, u"org.pingwin.xp.blue.light"_s}));

        // The frame: the applier repeats the look-and-feel's decoration keys
        // itself, because the manager writes the library and the buttons but
        // leaves the theme name out - and a theme with no name has no frame.
        // The window's icon at the left of the caption is the button that opens
        // the window menu (M), as on Windows.
        const ApplyAction *theme = findWrite(plan, u"kwinrc"_s, u"org.kde.kdecoration2"_s, u"theme"_s);
        QVERIFY(theme);
        QCOMPARE(theme->value, u"__aurorae__svg__XPLuna"_s);
        QCOMPARE(findWrite(plan, u"kwinrc"_s, u"org.kde.kdecoration2"_s, u"library"_s)->value, u"org.kde.kwin.aurorae.v2"_s);
        QCOMPARE(findWrite(plan, u"kwinrc"_s, u"org.kde.kdecoration2"_s, u"ButtonsOnLeft"_s)->value, u"M"_s);

        // Luna typography: Tahoma 8 pt everywhere, Trebuchet MS 10 pt bold titles
        QCOMPARE(findWrite(plan, u"kdeglobals"_s, u"General"_s, u"font"_s)->value, u"Tahoma,8,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"_s);
        QCOMPARE(findWrite(plan, u"kdeglobals"_s, u"General"_s, u"smallestReadableFont"_s)->value, u"Tahoma,8,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"_s);
        QCOMPARE(findWrite(plan, u"kdeglobals"_s, u"WM"_s, u"activeFont"_s)->value, u"Trebuchet MS,10,-1,5,700,0,0,0,0,0,0,0,0,0,0,1"_s);

        // T57: Windows XP has no snapping at all - no half beside the edge, no
        // maximize from a drag to the top edge
        QCOMPARE(findWrite(plan, u"kwinrc"_s, u"Windows"_s, u"ElectricBorderTiling"_s)->value, u"false"_s);
        QCOMPARE(findWrite(plan, u"kwinrc"_s, u"Windows"_s, u"ElectricBorderMaximize"_s)->value, u"false"_s);

        // XP has icons, a Qt style, cursors and a sound scheme
        QCOMPARE(findWrite(plan, u"kdeglobals"_s, u"Icons"_s, u"Theme"_s)->value, u"XPLuna"_s);
        QCOMPARE(findWrite(plan, u"kdeglobals"_s, u"KDE"_s, u"widgetStyle"_s)->value, u"pingwin"_s);
        QVERIFY(m_repoCatalog.lookandfeelSettings(u"xp"_s, u"blue"_s, u"light"_s)
                    .value(u"kdeglobals/KDE"_s).toObject().isEmpty());
        QCOMPARE(findWrite(plan, u"kdeglobals"_s, u"Sounds"_s, u"Theme"_s)->value, u"XPLuna"_s);

        // Alt+Tab: XP's own switcher, with no desktop entry in the list (T58)
        QCOMPARE(findWrite(plan, u"kwinrc"_s, u"TabBox"_s, u"LayoutName"_s)->value, u"pingwin_xp"_s);
        QCOMPARE(findWrite(plan, u"kwinrc"_s, u"TabBox"_s, u"ShowDesktopMode"_s)->value, u"0"_s);

        // The Windows keyboard set: the [services] entries are emptied (kglobalaccel
        // reads them only at its start; pingwin-shortcuts holds the keys)
        QCOMPARE(findWrite(plan, u"kglobalshortcutsrc"_s, u"services][org.kde.dolphin.desktop"_s, u"_launch"_s)->value,
                 u"none,none,Home Folder"_s);
        QCOMPARE(findWrite(plan, u"kglobalshortcutsrc"_s, u"services][org.kde.plasma-systemmonitor.desktop"_s, u"_launch"_s)->value,
                 u"none,none,System Monitor"_s);
        QStringList programs;
        for (const auto &a : ofKind(plan, ApplyAction::Kind::Run)) {
            programs << a.program;
        }
        // fonts are written, so running programs are told to read them again
        QCOMPARE(programs, (QStringList{u"plasma-apply-lookandfeel"_s, u"dbus-send"_s, u"plasma-apply-cursortheme"_s}));
        const auto cursor = ofKind(plan, ApplyAction::Kind::Run).last();
        QCOMPARE(cursor.arguments, (QStringList{u"XPLuna-Cursors"_s, u"--size"_s, u"32"_s}));

        // still reconfigured and remembered: the look-and-feel package carries the theme
        const auto calls = ofKind(plan, ApplyAction::Kind::DBusCall);
        // kded for the quiet settings, KWin, the wallpaper, then the taskbar
        QCOMPARE(calls.size(), 4);
        QCOMPARE(calls.first().service, u"org.kde.kded6"_s);
        QCOMPARE(calls.at(1).service, u"org.kde.KWin"_s);
        // The desktop's picture is part of the style: the shell is told to take
        // the style's own wallpaper package, not only what the look-and-feel
        // manager paints
        QCOMPARE(calls.at(2).method, u"evaluateScript"_s);
        QVERIFY(calls.at(2).dbusArguments.value(0).contains(u"d.wallpaperPlugin = 'org.kde.image'"_s));
        QVERIFY(calls.at(2).dbusArguments.value(0).contains(u"wallpapers/XPLuna#light'"_s));
        QCOMPARE(calls.last().service, u"org.kde.plasmashell"_s);
        QVERIFY(calls.last().dbusArguments.value(0).contains(u"p.height = 30;"_s));
        // XP's task buttons carry the window title and group only when the
        // taskbar is full; no Aero glow (T21)
        QVERIFY(calls.last().dbusArguments.value(0).contains(u"w.writeConfig('showLabels', true)"_s));
        QVERIFY(calls.last().dbusArguments.value(0).contains(u"w.writeConfig('onlyGroupWhenFull', true)"_s));
        QVERIFY(calls.last().dbusArguments.value(0).contains(u"w.writeConfig('disableHottracking', true)"_s));
        // XP keeps Start at the left, and the script says so, so that coming
        // from a centred style puts it back
        QVERIFY(calls.last().dbusArguments.value(0).contains(u"writeConfig('startCentred', false)"_s));
        // ... and its notification area: icons come out in the taskbar itself,
        // unused ones are hidden; no Show Desktop strip at the right edge
        // (XP had "Show Desktop" only in Quick Launch, from Windows 7 on it
        // is the end of the taskbar)
        QVERIFY(calls.last().dbusArguments.value(0).contains(u"writeConfig('hiddenArea', 'panel')"_s));
        QVERIFY(calls.last().dbusArguments.value(0).contains(u"writeConfig('showAllItems', false)"_s));
        QVERIFY(calls.last().dbusArguments.value(0).contains(u"writeConfig('showDesktopButton', false)"_s));
        // ... and the taskbar is locked, as Windows has it by default
        QVERIFY(calls.last().dbusArguments.value(0).contains(u"writeConfig('locked', true)"_s));
        QCOMPARE(plan.actions.last().kind, ApplyAction::Kind::SaveLastApplied);
        QCOMPARE(plan.actions.last().family, u"xp"_s);
    }

    void planTenEleven()
    {
        // 10 and 11 have their own Aurorae frames, and their captions carry the
        // window's icon at the left: it is the menu button (M) a click opens the
        // window menu from, as on Windows. Both styles used to have no left
        // button at all.
        const ApplyPlan tenPlan = buildApplyPlan(u"10"_s, u"default"_s, u"light"_s, m_repoCatalog.applySettings(u"10"_s, u"default"_s, u"light"_s),
                                                 m_repoCatalog.lookandfeelSettings(u"10"_s, u"default"_s, u"light"_s));
        QVERIFY2(tenPlan.warnings.isEmpty(), qPrintable(tenPlan.warnings.join(u'\n')));
        const ApplyAction *tenTheme = findWrite(tenPlan, u"kwinrc"_s, u"org.kde.kdecoration2"_s, u"theme"_s);
        QVERIFY(tenTheme);
        QCOMPARE(tenTheme->value, u"__aurorae__svg__Win10"_s);
        QCOMPARE(findWrite(tenPlan, u"kwinrc"_s, u"org.kde.kdecoration2"_s, u"library"_s)->value, u"org.kde.kwin.aurorae.v2"_s);
        QCOMPARE(findWrite(tenPlan, u"kwinrc"_s, u"org.kde.kdecoration2"_s, u"ButtonsOnLeft"_s)->value, u"M"_s);
        QCOMPARE(findWrite(tenPlan, u"kwinrc"_s, u"org.kde.kdecoration2"_s, u"ButtonsOnRight"_s)->value, u"IAX"_s);
        // 10's Alt+Tab is its own switcher, the desktop not in the list (T58)
        QCOMPARE(findWrite(tenPlan, u"kwinrc"_s, u"TabBox"_s, u"LayoutName"_s)->value, u"pingwin_10"_s);
        QCOMPARE(findWrite(tenPlan, u"kwinrc"_s, u"TabBox"_s, u"ShowDesktopMode"_s)->value, u"0"_s);

        const ApplyPlan elevenPlan = buildApplyPlan(u"11"_s, u"default"_s, u"light"_s, m_repoCatalog.applySettings(u"11"_s, u"default"_s, u"light"_s),
                                                    m_repoCatalog.lookandfeelSettings(u"11"_s, u"default"_s, u"light"_s));
        QVERIFY2(elevenPlan.warnings.isEmpty(), qPrintable(elevenPlan.warnings.join(u'\n')));
        const ApplyAction *elevenTheme = findWrite(elevenPlan, u"kwinrc"_s, u"org.kde.kdecoration2"_s, u"theme"_s);
        QVERIFY(elevenTheme);
        QCOMPARE(elevenTheme->value, u"__aurorae__svg__Win11"_s);
        QCOMPARE(findWrite(elevenPlan, u"kwinrc"_s, u"org.kde.kdecoration2"_s, u"ButtonsOnLeft"_s)->value, u"M"_s);
        // 11's Alt+Tab is its own switcher, the desktop not in the list (T58)
        QCOMPARE(findWrite(elevenPlan, u"kwinrc"_s, u"TabBox"_s, u"LayoutName"_s)->value, u"pingwin_11"_s);
        QCOMPARE(findWrite(elevenPlan, u"kwinrc"_s, u"TabBox"_s, u"ShowDesktopMode"_s)->value, u"0"_s);

        // As in 7 and XP: the look-and-feel package carries no [kdeglobals][KDE]
        // group. Plasma's manager rewrites that group from contents/defaults and
        // drops widgetStyle, which also ate the key the applier had just written,
        // so 10 and 11 alternated pingwin/absent over repeated applies.
        for (const ApplyPlan *plan : {&tenPlan, &elevenPlan}) {
            const QString family = plan == &tenPlan ? u"10"_s : u"11"_s;
            QCOMPARE(findWrite(*plan, u"kdeglobals"_s, u"KDE"_s, u"widgetStyle"_s)->value, u"pingwin"_s);
            QVERIFY(m_repoCatalog.lookandfeelSettings(family, u"default"_s, u"light"_s)
                        .value(u"kdeglobals/KDE"_s).toObject().isEmpty());
            // ... and each style's own wallpaper, not the previous one's
            // T57: the edge is a half, the screen's corner a quarter, the top
            // edge a maximize - and Snap Assist (only 10 and 11) offers the
            // other windows beside a snapped one
            QCOMPARE(findWrite(*plan, u"kwinrc"_s, u"Windows"_s, u"ElectricBorderTiling"_s)->value, u"true"_s);
            QCOMPARE(findWrite(*plan, u"kwinrc"_s, u"Windows"_s, u"ElectricBorderCornerRatio"_s)->value, u"0.25"_s);
            QCOMPARE(findWrite(*plan, u"kwinrc"_s, u"Plugins"_s, u"pingwin-snapassistEnabled"_s)->value, u"true"_s);
            QCOMPARE(findWrite(*plan, u"kwinrc"_s, u"Effect-pingwin-snapassist"_s, u"Style"_s)->value, family);
            QCOMPARE(findWrite(*plan, u"kwinrc"_s, u"Plugins"_s, u"libkwin_effect_smodsnapEnabled"_s)->value, u"false"_s);
            const QString wallpaper = family == u"10"_s ? u"Ten"_s : u"Eleven"_s;
            bool found = false;
            for (const auto &call : ofKind(*plan, ApplyAction::Kind::DBusCall)) {
                found = found || call.dbusArguments.value(0).contains(u"wallpapers/%1#light'"_s.arg(wallpaper));
            }
            QVERIFY2(found, qPrintable(family));
        }
    }

    void planTenElevenDark()
    {
        // T20: 10 and 11 have a dark mode of their own. Each names its own
        // dark colour scheme and its dark Plasma theme - the light theme's
        // popups and buttons are white pictures, which dark 10/11 would show
        // as white blobs.
        const QPair<QString, QString> schemes[] = {{u"10"_s, u"PingwinWindows10Dark"_s}, {u"11"_s, u"PingwinWindows11Dark"_s}};
        for (const auto &[family, scheme] : schemes) {
            const ApplyPlan plan = buildApplyPlan(family, u"default"_s, u"dark"_s, m_repoCatalog.applySettings(family, u"default"_s, u"dark"_s),
                                                  m_repoCatalog.lookandfeelSettings(family, u"default"_s, u"dark"_s));
            QVERIFY2(plan.warnings.isEmpty(), qPrintable(plan.warnings.join(u'\n')));

            QCOMPARE(plan.actions.first().kind, ApplyAction::Kind::Run);
            QCOMPARE(plan.actions.first().program, u"plasma-apply-lookandfeel"_s);
            QCOMPARE(plan.actions.first().arguments, (QStringList{u"--apply"_s, u"org.pingwin.%1.default.dark"_s.arg(family)}));
            QVERIFY(plan.actions.first().required);

            const QJsonObject lf = m_repoCatalog.lookandfeelSettings(family, u"default"_s, u"dark"_s);
            QCOMPARE(lf.value(u"kdeglobals/General"_s).toObject().value(u"ColorScheme"_s).toString(), scheme);
            QCOMPARE(lf.value(u"plasmarc/Theme"_s).toObject().value(u"name"_s).toString(),
                     family == u"10"_s ? u"Win10Dark"_s : u"Win11Dark"_s);
            // 11's wallpaper package holds a dark picture; 10's has only the
            // light one (the dark one is the owner's to give), so both name
            // the package as they do in light
            QCOMPARE(lf.value(u"Wallpaper"_s).toObject().value(u"Image"_s).toString(),
                     family == u"10"_s ? u"Ten"_s : u"Eleven"_s);
            // the frames stay; the task darkens windows, menus and panels
            QCOMPARE(lf.value(u"kwinrc/org.kde.kdecoration2"_s).toObject().value(u"theme"_s).toString(),
                     family == u"10"_s ? u"__aurorae__svg__Win10"_s : u"__aurorae__svg__Win11"_s);

            // Qt programs draw in the dark tokens, not the light ones
            QCOMPARE(findWrite(plan, u"kdeglobals"_s, u"KDE"_s, u"widgetStyle"_s)->value, u"pingwin"_s);
            // the desktop's picture is asked for the dark variant (the image
            // plugin picks contents/images_dark, or keeps the one picture)
            bool darkWallpaper = false;
            for (const auto &call : ofKind(plan, ApplyAction::Kind::DBusCall)) {
                darkWallpaper = darkWallpaper
                    || call.dbusArguments.value(0).contains(u"wallpapers/%1#dark'"_s.arg(family == u"10"_s ? u"Ten"_s : u"Eleven"_s));
            }
            QVERIFY2(darkWallpaper, qPrintable(family));

            QCOMPARE(plan.actions.last().kind, ApplyAction::Kind::SaveLastApplied);
            QCOMPARE(plan.actions.last().mode, u"dark"_s);
        }
    }

    void planQuiet()
    {
        const ApplyPlan plan = buildApplyPlan(u"7"_s, u"aero"_s, u"light"_s, m_repoCatalog.applySettings(u"7"_s, u"aero"_s, u"light"_s));
        QVERIFY2(plan.warnings.isEmpty(), qPrintable(plan.warnings.join(u'\n')));

        // Plasma's own windows and reminders, off through the kded modules'
        // setting: the welcome centre, the donation request, the new release
        // notice at every login and the browser integration reminder
        for (const auto &module : {u"donationmessage"_s, u"distroreleasenotifier"_s, u"kded_plasma_welcome"_s, u"browserintegrationreminder"_s}) {
            const ApplyAction *action = findWrite(plan, u"kded5rc"_s, u"Module-%1"_s.arg(module), u"autoload"_s);
            QVERIFY2(action, qPrintable(module));
            QCOMPARE(action->value, u"false"_s);
        }

        // Discover keeps its notifier: one notification about available
        // updates a day, as UPD-003 asks
        const ApplyAction *interval = findWrite(plan, u"PlasmaDiscoverUpdates"_s, u"Global"_s, u"RequiredNotificationInterval"_s);
        QVERIFY(interval);
        QCOMPARE(interval->value, u"86400"_s);

        // The device notifier no longer flies out over the taskbar when a
        // disk is plugged in; opening it by hand still shows the disks
        const ApplyAction *popup = findApplet(plan, u"org.kde.plasma.devicenotifier"_s, u"General"_s, u"popupOnNewDevice"_s);
        QVERIFY(popup);
        QCOMPARE(popup->value, u"false"_s);
    }

    void quietIsTheSameInEveryStyle()
    {
        QJsonObject first;
        for (const QString &family : m_repoCatalog.families()) {
            const QString variant = m_repoCatalog.variants(family).value(0);
            const QString mode = m_repoCatalog.modes(family, variant).value(0);
            const QJsonObject quiet = m_repoCatalog.applySettings(family, variant, mode).value(u"quiet"_s).toObject();
            QVERIFY2(!quiet.isEmpty(), qPrintable(family));
            if (first.isEmpty()) {
                first = quiet;
            } else {
                QVERIFY2(quiet == first, qPrintable(family));
            }
        }
    }

    void iconThemeFallback()
    {
        // T73: Windows 10's pictures are Microsoft's and are built on the
        // machine, so a style may name an icon theme that is not installed.
        // Writing that name would leave the desktop with no icons at all;
        // the applier falls back to Breeze and says so.
        QJsonObject apply;
        apply[u"icons"_s] = u"NoSuchTheme"_s;
        const ApplyPlan missing = buildApplyPlan(u"10"_s, u"default"_s, u"light"_s, apply);
        QCOMPARE(findWrite(missing, u"kdeglobals"_s, u"Icons"_s, u"Theme"_s)->value, u"breeze"_s);
        QVERIFY2(!missing.warnings.filter(u"NoSuchTheme"_s).isEmpty(), qPrintable(missing.warnings.join(u", "_s)));

        const ApplyPlan installed = buildApplyPlan(u"10"_s, u"default"_s, u"light"_s,
                                                   m_repoCatalog.applySettings(u"10"_s, u"default"_s, u"light"_s));
        QCOMPARE(findWrite(installed, u"kdeglobals"_s, u"Icons"_s, u"Theme"_s)->value, u"Win10"_s);
    }

    void planDesktopIcons()
    {
        // Windows' two desktop icons and the column-first grid (T52): the
        // containment's own settings, found by its plugin name.
        const ApplyPlan plan = buildApplyPlan(u"10"_s, u"default"_s, u"light"_s,
                                              m_repoCatalog.applySettings(u"10"_s, u"default"_s, u"light"_s));
        const ApplyAction *arrangement = findContainment(plan, u"io.gitgud.wackyideas.desktopcontainment"_s, u"General"_s, u"arrangement"_s);
        QVERIFY(arrangement);
        QCOMPARE(arrangement->value, u"1"_s);
        const ApplyAction *bin = findContainment(plan, u"io.gitgud.wackyideas.desktopcontainment"_s, u"General"_s, u"showTrashIcon"_s);
        QVERIFY(bin);
        QCOMPARE(bin->value, u"true"_s);
        // DESK-001: 10 and 11 have the bin alone on a clean desktop, the
        // computer is switched on in the desktop's settings (T52 round 2).
        const ApplyAction *computer = findContainment(plan, u"io.gitgud.wackyideas.desktopcontainment"_s, u"General"_s, u"showComputerIcon"_s);
        QVERIFY(computer);
        QCOMPARE(computer->value, u"false"_s);

        for (const QString &family : m_repoCatalog.families()) {
            const QString variant = m_repoCatalog.variants(family).value(0);
            const QString mode = m_repoCatalog.modes(family, variant).value(0);
            const QJsonObject desktop = m_repoCatalog.applySettings(family, variant, mode).value(u"desktop"_s).toObject();
            QCOMPARE(desktop.value(u"arrangement"_s).toInt(), 1);
            QCOMPARE(desktop.value(u"showTrashIcon"_s).toBool(), true);
            // DESK-001: "Этот компьютер" on the desktop by default in XP and 7.
            const bool showsComputer = family == u"xp"_s || family == u"7"_s;
            QVERIFY2(desktop.value(u"showComputerIcon"_s).toBool() == showsComputer, qPrintable(family));
        }

        const QJsonObject bad{{u"desktop"_s, QJsonObject{{u"arrangement"_s, 7}, {u"showTrashIcon"_s, u"yes"_s}}}};
        const ApplyPlan badPlan = buildApplyPlan(u"xp"_s, u"blue"_s, u"light"_s, bad);
        QCOMPARE(badPlan.warnings.size(), 2);
    }

    void planPanelStartNotABool()
    {
        const QJsonObject apply{{u"panel"_s, QJsonObject{{u"startCentred"_s, u"yes"_s}}}};
        const ApplyPlan plan = buildApplyPlan(u"xp"_s, u"blue"_s, u"light"_s, apply);
        QCOMPARE(plan.warnings.size(), 1);
        QVERIFY(plan.warnings.first().contains(u"startCentred"_s));
        // just the reconfigure: no script with a made-up value
        QCOMPARE(ofKind(plan, ApplyAction::Kind::DBusCall).size(), 1);
    }

    void planPanelLockNotABool()
    {
        const QJsonObject apply{{u"panel"_s, QJsonObject{{u"locked"_s, u"yes"_s}}}};
        const ApplyPlan plan = buildApplyPlan(u"xp"_s, u"blue"_s, u"light"_s, apply);
        QCOMPARE(plan.warnings.size(), 1);
        QVERIFY(plan.warnings.first().contains(u"locked"_s));
        QCOMPARE(ofKind(plan, ApplyAction::Kind::DBusCall).size(), 1);
    }

    void panelDefaultsFromStyle()
    {
        const QJsonObject ten = m_repoCatalog.applySettings(u"10"_s, u"default"_s, u"light"_s);
        // Windows 10 keeps Start at the left; only 11 centres it
        QCOMPARE(ten.value(u"panel"_s).toObject().value(u"startCentred"_s).toBool(), false);
        const QJsonObject eleven = m_repoCatalog.applySettings(u"11"_s, u"default"_s, u"light"_s);
        QCOMPARE(eleven.value(u"panel"_s).toObject().value(u"height"_s).toInt(), 48);
        QCOMPARE(eleven.value(u"panel"_s).toObject().value(u"startCentred"_s).toBool(), true);
        const QJsonObject xp = m_repoCatalog.applySettings(u"xp"_s, u"blue"_s, u"light"_s);
        QCOMPARE(xp.value(u"panel"_s).toObject().value(u"startCentred"_s).toBool(), false);

        // Every style locks the taskbar, as Windows does out of the box
        QCOMPARE(xp.value(u"panel"_s).toObject().value(u"locked"_s).toBool(), true);
        QCOMPARE(eleven.value(u"panel"_s).toObject().value(u"locked"_s).toBool(), true);

        // The notification area: XP's icons come out in the taskbar, 7/10/11
        // open a window; unused icons are hidden in all four
        QCOMPARE(xp.value(u"tray"_s).toObject().value(u"hiddenArea"_s).toString(), u"panel"_s);
        QCOMPARE(eleven.value(u"tray"_s).toObject().value(u"hiddenArea"_s).toString(), u"popup"_s);
        QCOMPARE(ten.value(u"tray"_s).toObject().value(u"hideInactive"_s).toBool(), true);
    }

    void planTrayHiddenAreaMustBeKnown()
    {
        const QJsonObject apply{{u"tray"_s, QJsonObject{{u"hiddenArea"_s, u"sideways"_s}}}};
        const ApplyPlan plan = buildApplyPlan(u"xp"_s, u"blue"_s, u"light"_s, apply);
        QCOMPARE(plan.warnings.size(), 1);
        QVERIFY(plan.warnings.first().contains(u"hiddenArea"_s));
        QCOMPARE(ofKind(plan, ApplyAction::Kind::DBusCall).size(), 1);
    }

    void planBadPanelHeight()
    {
        const QJsonObject apply{{u"panel"_s, QJsonObject{{u"height"_s, u"tall"_s}}}};
        const ApplyPlan plan = buildApplyPlan(u"xp"_s, u"blue"_s, u"light"_s, apply);
        QCOMPARE(plan.warnings.size(), 1);
        // look-and-feel, shortcuts, reconfigure, remember, and the programs'
        // names (T68)
        QCOMPARE(plan.actions.size(), 5); // no script with a made-up height
    }

    void planWarnings()
    {
        const QJsonObject apply{{u"wallpaper"_s, u"x"_s}, {u"fonts"_s, QJsonObject{{u"general"_s, u"Tahoma"_s}}}};
        const ApplyPlan plan = buildApplyPlan(u"xp"_s, u"blue"_s, u"light"_s, apply);
        QCOMPARE(plan.warnings.size(), 2);
        QVERIFY(!findWrite(plan, u"kdeglobals"_s, u"General"_s, u"font"_s));
        // minimal plan: look-and-feel, the shortcuts client, reconfigure,
        // remember and the programs' names (T68)
        QCOMPARE(plan.actions.size(), 5);
    }

    void planFontWeightMustBeBold()
    {
        const QJsonObject apply{{u"fonts"_s, QJsonObject{{u"windowTitle"_s, QJsonArray{u"Trebuchet MS"_s, 10, u"heavy"_s}}}}};
        const ApplyPlan plan = buildApplyPlan(u"xp"_s, u"blue"_s, u"light"_s, apply);
        QCOMPARE(plan.warnings.size(), 1);
        QVERIFY(!findWrite(plan, u"kdeglobals"_s, u"WM"_s, u"activeFont"_s));
    }

    void planDisplayScale()
    {
        // T41: XP asks for the screen's 125 % (Windows' "Large size (120 DPI)")
        // instead of a bigger taskbar alone; a style without the setting takes
        // that back, but only when its own mark says a style set the scale.
        const auto scaleRun = [](const ApplyPlan &plan) -> QString {
            for (const auto &a : ofKind(plan, ApplyAction::Kind::Run)) {
                if (a.program == u"kscreen-doctor"_s) {
                    return a.arguments.value(0);
                }
            }
            return {};
        };
        const auto xpPlan = [this](const DisplayState &display) {
            return buildApplyPlan(u"xp"_s, u"blue"_s, u"light"_s, m_repoCatalog.applySettings(u"xp"_s, u"blue"_s, u"light"_s), {}, display);
        };
        const auto tenPlan = [this](const DisplayState &display) {
            return buildApplyPlan(u"10"_s, u"default"_s, u"light"_s, m_repoCatalog.applySettings(u"10"_s, u"default"_s, u"light"_s), {}, display);
        };

        DisplayState wide;
        wide.valid = true;
        wide.output = u"Virtual-1"_s;
        wide.width = 1920;
        wide.scale = 1.0;
        const ApplyPlan xp = xpPlan(wide);
        QCOMPARE(scaleRun(xp), u"output.Virtual-1.scale.1.25"_s);
        const ApplyAction *mark = findWrite(xp, u"pingwinrc"_s, u"Display"_s, u"ScaledByStyle"_s);
        QVERIFY(mark);
        QCOMPARE(mark->value, u"Virtual-1"_s);

        // The person's own scale is left alone: 150 % is not 100 % ...
        DisplayState person = wide;
        person.scale = 1.5;
        QVERIFY(scaleRun(xpPlan(person)).isEmpty());
        QVERIFY(!findWrite(xpPlan(person), u"pingwinrc"_s, u"Display"_s, u"ScaledByStyle"_s));
        // ... and neither is a 125 % that is already there (1920 reports 1536).
        person.scale = 1.25;
        QCOMPARE(person.logicalWidth(), 1536);
        QVERIFY(scaleRun(xpPlan(person)).isEmpty());

        // A screen of the stand's own width gets nothing.
        DisplayState small = wide;
        small.width = 1366;
        QVERIFY(scaleRun(xpPlan(small)).isEmpty());
        QVERIFY(!findWrite(xpPlan(small), u"pingwinrc"_s, u"Display"_s, u"ScaledByStyle"_s));

        // Going to 10 puts 100 % back, and erases the mark.
        DisplayState marked = wide;
        marked.scaledByStyle = u"Virtual-1"_s;
        const ApplyPlan ten = tenPlan(marked);
        QCOMPARE(scaleRun(ten), u"output.Virtual-1.scale.1"_s);
        const ApplyAction *clear = findWrite(ten, u"pingwinrc"_s, u"Display"_s, u"ScaledByStyle"_s);
        QVERIFY(clear);
        QVERIFY(clear->value.isEmpty());
        // Without the mark, 10 keeps whatever scale the person chose.
        QVERIFY(scaleRun(tenPlan(wide)).isEmpty());
        QVERIFY(!findWrite(tenPlan(wide), u"pingwinrc"_s, u"Display"_s, u"ScaledByStyle"_s));

        // The empty write really removes the key; an empty value left behind
        // would read as a mark of an output named "".
        auto config = KSharedConfig::openConfig(u"pingwinrc"_s, KConfig::NoGlobals);
        KConfigGroup(config, u"Display"_s).writeEntry(u"ScaledByStyle"_s, u"Virtual-1"_s);
        config->sync();
        const ApplyResult result = executeApplyPlan(withoutDBus(ten), [](const QString &, const QStringList &) {
            return 0;
        });
        QVERIFY(result.ok);
        auto after = KSharedConfig::openConfig(u"pingwinrc"_s, KConfig::NoGlobals);
        after->reparseConfiguration();
        QVERIFY(!KConfigGroup(after, u"Display"_s).hasKey(u"ScaledByStyle"_s));
    }

    void planWallpaperMustBeInstalled()
    {
        // The desktop's picture is the style's wallpaper package; a name that
        // is not installed is a warning, not a script that would set an
        // unusable value (the picture would silently stay the previous one's).
        const ApplyPlan plan = buildApplyPlan(u"xp"_s, u"blue"_s, u"light"_s, {},
                                              QJsonObject{{u"Wallpaper"_s, QJsonObject{{u"Image"_s, u"NoSuchWallpaper"_s}}}});
        QCOMPARE(plan.warnings.size(), 1);
        QVERIFY(plan.warnings.first().contains(u"NoSuchWallpaper"_s));
        for (const auto &call : ofKind(plan, ApplyAction::Kind::DBusCall)) {
            QVERIFY(!call.dbusArguments.value(0).contains(u"'Image'"_s));
        }
    }

    void planDolphinShortcuts()
    {
        // Dolphin is a KXMLGUI program: its Windows key set goes into the
        // ActionProperties of its local ui.rc, not into dolphinrc [Shortcuts].
        const auto findShortcuts = [](const ApplyPlan &plan) -> const ApplyAction * {
            for (const auto &a : plan.actions) {
                if (a.kind == ApplyAction::Kind::WriteActionProperties && a.file == u"dolphin"_s) {
                    return &a;
                }
            }
            return nullptr;
        };
        const QList<QStringList> families = {
            {u"xp"_s, u"blue"_s, u"light"_s},
            {u"7"_s, u"aero"_s, u"light"_s},
            {u"10"_s, u"default"_s, u"light"_s},
            {u"11"_s, u"default"_s, u"light"_s},
        };
        QStringList first;
        for (const QStringList &f : families) {
            const ApplyPlan plan = buildApplyPlan(f[0], f[1], f[2], m_repoCatalog.applySettings(f[0], f[1], f[2]),
                                                  m_repoCatalog.lookandfeelSettings(f[0], f[1], f[2]));
            const ApplyAction *shortcuts = findShortcuts(plan);
            QVERIFY2(shortcuts, qPrintable(f[0]));
            if (first.isEmpty()) {
                first = shortcuts->entries;
            } else {
                QCOMPARE(shortcuts->entries, first); // one set for every style
            }
            QVERIFY(first.contains(u"create_dir=Ctrl+Shift+N"_s));
            QVERIFY(first.contains(u"find=Ctrl+F"_s));
            // Ctrl+E and F3 sit on the toolbar's toggle: the KStandardAction
            // "find" keeps only the first shortcut of the list (see AGENTS.md)
            QVERIFY(first.contains(u"toggle_search=Ctrl+E; F3"_s));
            QVERIFY(first.contains(u"replace_location=Ctrl+L; Alt+D; F4"_s));
            // F3 and F4 had Dolphin's own meanings (split view, terminal panel)
            QVERIFY(first.contains(u"split_view_menu=none"_s));
            QVERIFY(first.contains(u"show_terminal_panel=none"_s));
            // ... and nothing of it goes into dolphinrc, which Dolphin ignores
            QVERIFY(!findWrite(plan, u"dolphinrc"_s, u"Shortcuts"_s, u"create_dir"_s));
        }
    }

    void dolphinShortcutsFile()
    {
        // The XML is merged, not replaced: an entry the user set stays, and an
        // emptied action is written "none", the way KActionCollection clears.
        const QString dir = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + u"/kxmlgui5/dolphin"_s;
        QDir().mkpath(dir);
        QFile file(dir + u"/dolphinui.rc"_s);
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<gui version=\"1\" name=\"dolphin\">\n"
                   "  <ActionProperties scheme=\"Default\">\n"
                   "    <Action name=\"paste\" shortcut=\"Ctrl+Alt+V\"/>\n"
                   "  </ActionProperties>\n</gui>\n");
        file.close();

        const ApplyPlan plan = withoutDBus(buildApplyPlan(u"7"_s, u"aero"_s, u"light"_s, m_repoCatalog.applySettings(u"7"_s, u"aero"_s, u"light"_s)));
        const ApplyResult result = executeApplyPlan(plan, [](const QString &, const QStringList &) {
            return 0;
        });
        QVERIFY(result.ok);

        QFile written(dir + u"/dolphinui.rc"_s);
        QVERIFY(written.open(QIODevice::ReadOnly));
        QDomDocument doc;
        QVERIFY(doc.setContent(&written));
        const QDomElement properties = doc.documentElement().firstChildElement(u"ActionProperties"_s);
        QVERIFY(!properties.isNull());
        QMap<QString, QString> shortcuts;
        for (QDomElement e = properties.firstChildElement(); !e.isNull(); e = e.nextSiblingElement()) {
            shortcuts.insert(e.attribute(u"name"_s), e.attribute(u"shortcut"_s));
        }
        QCOMPARE(shortcuts.value(u"paste"_s), u"Ctrl+Alt+V"_s); // the user's own, kept
        QCOMPARE(shortcuts.value(u"create_dir"_s), u"Ctrl+Shift+N"_s);
        QCOMPARE(shortcuts.value(u"split_view_menu"_s), QString());
        QFile::remove(dir + u"/dolphinui.rc"_s);
    }

    void appEntriesOfStyles()
    {
        // Every style names the programs' pictures itself (the owner asked for
        // that): a theme overrides them, and the shared file only carries names.
        const QJsonObject ten = m_repoCatalog.applySettings(u"10"_s, u"default"_s, u"light"_s).value(u"apps"_s).toObject();
        QVERIFY(!ten.isEmpty());
        QCOMPARE(ten.value(u"org.kde.dolphin"_s).toObject().value(u"icon"_s).toString(), u"org.kde.dolphin"_s);
        QCOMPARE(ten.value(u"systemsettings"_s).toObject().value(u"icon"_s).toString(), u"systemsettings"_s);
        // 11 calls Konsole what Windows 11 calls it; XP and 7 say "Control Panel"
        const QJsonObject eleven = m_repoCatalog.applySettings(u"11"_s, u"default"_s, u"light"_s).value(u"apps"_s).toObject();
        QCOMPARE(eleven.value(u"org.kde.konsole"_s).toObject().value(u"name"_s).toObject().value(u"ru"_s).toString(),
                 u"Терминал"_s);
        const QJsonObject seven = m_repoCatalog.applySettings(u"7"_s, u"aero"_s, u"light"_s).value(u"apps"_s).toObject();
        QCOMPARE(seven.value(u"systemsettings"_s).toObject().value(u"name"_s).toObject().value(u"ru"_s).toString(),
                 u"Панель управления"_s);
        // 7 names the icon its own theme has, not XP's
        QCOMPARE(seven.value(u"org.kde.konsole"_s).toObject().value(u"icon"_s).toString(), u"utilities-terminal"_s);
    }

    void appEntriesNames()
    {
        const QJsonObject apps{
            {u"org.kde.dolphin"_s,
             QJsonObject{{u"name"_s, QJsonObject{{u"ru"_s, u"Проводник"_s}, {u"en"_s, u"File Explorer"_s}}},
                         {u"icon"_s, u"org.kde.dolphin"_s},
                         {u"keywords"_s, QJsonArray{u"dolphin"_s}}}},
            {u"systemsettings"_s,
             QJsonObject{{u"icon"_s, u"systemsettings"_s},
                         {u"desktop"_s, QJsonArray{u"systemsettings.desktop"_s, u"kdesystemsettings.desktop"_s}}}},
            {u"bad"_s, QJsonObject{{u"name"_s, QJsonObject{}}}},
        };
        const QVector<AppEntry> ru = makeAppEntries(apps, QLocale(u"ru_RU"_s));
        // the entry with neither a name nor an icon is dropped
        QCOMPARE(ru.size(), 2);
        QCOMPARE(ru[0].id, u"org.kde.dolphin"_s);
        QCOMPARE(ru[0].name, u"Проводник"_s);
        QCOMPARE(ru[0].desktopFiles, QStringList{u"org.kde.dolphin.desktop"_s});
        QVERIFY(ru[0].keywords.contains(u"dolphin"_s));
        // both languages of the name stay findable, whatever the system speaks
        QVERIFY(ru[0].keywords.contains(u"File Explorer"_s));
        QCOMPARE(ru[1].desktopFiles, (QStringList{u"systemsettings.desktop"_s, u"kdesystemsettings.desktop"_s}));
        QCOMPARE(makeAppEntries(apps, QLocale(u"en_US"_s)).value(0).name, u"File Explorer"_s);
    }

    void appEntriesWritten()
    {
        // A system file the applier finds, and our own QStandardPaths writable
        // directory to write into (test mode).
        QTemporaryDir system;
        const QByteArray oldDirs = qgetenv("XDG_DATA_DIRS");
        qputenv("XDG_DATA_DIRS", system.path().toUtf8());
        QDir().mkpath(system.path() + u"/applications"_s);
        QFile source(system.path() + u"/applications/org.example.thing.desktop"_s);
        QVERIFY(source.open(QIODevice::WriteOnly));
        source.write("[Desktop Entry]\nType=Application\nName=Thing\nName[ru]=Штука\nComment=Do a thing\n"
                     "Exec=thing %U\nIcon=thing\nKeywords=stuff;\nCategories=Utility;\n");
        source.close();

        const QString target = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation)
            + u"/applications/org.example.thing.desktop"_s;
        QFile::remove(target);
        const QJsonObject apps{
            {u"org.example.thing"_s,
             QJsonObject{{u"name"_s, QJsonObject{{u"ru"_s, u"Штука"_s}, {u"en"_s, u"Thing"_s}}},
                         {u"icon"_s, u"kate"_s},
                         {u"keywords"_s, QJsonArray{u"thing"_s}}}},
        };
        const QVector<AppEntry> entries = makeAppEntries(apps, QLocale(u"ru_RU"_s));
        QStringList messages;
        QVERIFY2(writeAppEntries(entries, &messages), qPrintable(messages.join(u'\n')));
        QFile written(target);
        QVERIFY(written.open(QIODevice::ReadOnly));
        const QString text = QString::fromUtf8(written.readAll());
        written.close();
        QVERIFY(text.contains(u"Name=Штука"_s));
        QVERIFY(text.contains(u"Name[ru]=Штука"_s));
        QVERIFY(text.contains(u"Name[en]=Thing"_s));
        QVERIFY(text.contains(u"Icon=kate"_s));
        QVERIFY(text.contains(u"X-Pingwin-App=org.example.thing"_s));
        // the program keeps working: its own keys are all still there
        QVERIFY(text.contains(u"Exec=thing %U"_s));
        QVERIFY(text.contains(u"Categories=Utility;"_s));
        QVERIFY(text.contains(u"Comment=Do a thing"_s));
        // the old name is a keyword, so the search still finds it
        QVERIFY(text.contains(u"Thing"_s));
        QVERIFY(text.contains(u"stuff"_s));
        // and the name the system shows is spelled only once
        QCOMPARE(text.count(u"Name=Штука"_s), 1);

        // The next style does not name the program: its file is taken away
        // rather than leaving the old icon on the taskbar.
        QVERIFY(writeAppEntries({}, &messages));
        QVERIFY(!QFileInfo::exists(target));

        // A person's own file is never written over.
        QVERIFY(source.open(QIODevice::WriteOnly));
        source.write("[Desktop Entry]\nType=Application\nName=Thing\nExec=thing\n");
        source.close();
        const QString mine = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation)
            + u"/applications/org.example.thing.desktop"_s;
        QFile own(mine);
        QVERIFY(own.open(QIODevice::WriteOnly));
        own.write("[Desktop Entry]\nType=Application\nName=My own name\nExec=thing\n");
        own.close();
        QVERIFY(!writeAppEntries(entries, &messages));
        QVERIFY(messages.join(u'\n').contains(u"your own file"_s));
        QVERIFY(own.open(QIODevice::ReadOnly));
        QVERIFY(QString::fromUtf8(own.readAll()).contains(u"Name=My own name"_s));
        own.close();
        QFile::remove(mine);

        if (oldDirs.isEmpty()) {
            qunsetenv("XDG_DATA_DIRS");
        } else {
            qputenv("XDG_DATA_DIRS", oldDirs);
        }
    }

    void appEntriesSwitchOff()
    {
        // One setting turns the whole thing off: pingwinrc [Apps] Names=false
        // gives a plan whose step writes nothing (and takes the old files away).
        const QJsonObject apply = m_repoCatalog.applySettings(u"10"_s, u"default"_s, u"light"_s);
        const ApplyPlan on = buildApplyPlan(u"10"_s, u"default"_s, u"light"_s, apply, {});
        const ApplyPlan off = buildApplyPlan(u"10"_s, u"default"_s, u"light"_s, apply, {}, {}, false);
        int onCount = 0;
        int offCount = 0;
        for (const ApplyAction &action : on.actions) {
            if (action.kind == ApplyAction::Kind::WriteApps) {
                ++onCount;
                QVERIFY(!action.apps.isEmpty());
            }
        }
        for (const ApplyAction &action : off.actions) {
            if (action.kind == ApplyAction::Kind::WriteApps) {
                ++offCount;
                QVERIFY(action.apps.isEmpty());
            }
        }
        QCOMPARE(onCount, 1);
        QCOMPARE(offCount, 1);
    }

    void execute()
    {
        const ApplyPlan plan = withoutDBus(buildApplyPlan(u"7"_s, u"aero"_s, u"light"_s, m_repoCatalog.applySettings(u"7"_s, u"aero"_s, u"light"_s)));
        QStringList ran;
        const ApplyResult result = executeApplyPlan(plan, [&ran](const QString &program, const QStringList &) {
            ran << program;
            return program == u"plasma-apply-cursortheme" ? -2 : 0; // optional program missing
        });
        QVERIFY(result.ok);
        QCOMPARE(result.messages, QStringList{u"plasma-apply-cursortheme: not found"_s});
        // look-and-feel, the font signal, cursors, window rules, and the
        // programs' names being taken up by KService (T68)
        QCOMPARE(ran.size(), 5);
        QCOMPARE(readEntry(u"kdeglobals"_s, u"KDE"_s, u"widgetStyle"_s), u"pingwin"_s);

        QCOMPARE(readEntry(u"kdeglobals"_s, u"General"_s, u"menuFont"_s), u"Segoe UI,9,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"_s);
        QCOMPARE(readEntry(u"kwinrc"_s, u"Plugins"_s, u"smodglowEnabled"_s), u"true"_s);
        QCOMPARE(readEntry(u"kwinrc"_s, u"Plugins"_s, u"fadeEnabled"_s), u"false"_s);
        QCOMPARE(readEntry(u"pingwinrc"_s, u"Style"_s, u"Family"_s), u"7"_s);
        QCOMPARE(readEntry(u"pingwinrc"_s, u"Style"_s, u"Variant"_s), u"aero"_s);
    }

    void requiredFailureStops()
    {
        const ApplyPlan plan = withoutDBus(buildApplyPlan(u"7"_s, u"aero"_s, u"light"_s, m_repoCatalog.applySettings(u"7"_s, u"aero"_s, u"light"_s)));
        QStringList ran;
        const ApplyResult result = executeApplyPlan(plan, [&ran](const QString &program, const QStringList &) {
            ran << program;
            return program == u"plasma-apply-lookandfeel" ? 1 : 0;
        });
        QVERIFY(!result.ok);
        QCOMPARE(ran, QStringList{u"plasma-apply-lookandfeel"_s});
        // nothing else was written
        QVERIFY(readEntry(u"kdeglobals"_s, u"General"_s, u"font"_s).isEmpty());
        QVERIFY(readEntry(u"pingwinrc"_s, u"Style"_s, u"Family"_s).isEmpty());
    }
};

QTEST_GUILESS_MAIN(ApplyTest)

#include "applytest.moc"
