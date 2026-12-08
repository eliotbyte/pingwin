// SPDX-License-Identifier: LGPL-2.1-or-later

#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QSignalSpy>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QTest>

#include <KConfigGroup>

#include "style.h"
#include "tokens.h"

using namespace Aeroshell;
using namespace Qt::StringLiterals;

namespace
{
QJsonObject xpBlueDark()
{
    return QJsonObject{
        {u"Family"_s, u"xp"_s},
        {u"Variant"_s, u"blue"_s},
        {u"Mode"_s, u"dark"_s},
        {u"Light"_s, u"org.aeroshell.xp.blue.light"_s},
        {u"Dark"_s, u"org.aeroshell.xp.blue.dark"_s},
    };
}

StyleInfo lastApplied(const QString &family, const QString &variant)
{
    StyleInfo info;
    info.family = family;
    info.variant = variant;
    info.mode = u"light"_s;
    return info;
}

PackageLookup fakeLookup()
{
    return [](const QString &id) {
        return id == u"org.aeroshell.xp.blue.dark"_s ? xpBlueDark() : QJsonObject();
    };
}
} // namespace

class StyleTest : public QObject
{
    Q_OBJECT

    QTemporaryDir m_dir;
    int m_counter = 0;

    // Fresh config file in the temporary directory.
    KSharedConfigPtr config()
    {
        return KSharedConfig::openConfig(m_dir.filePath(u"config%1rc"_s.arg(++m_counter)), KConfig::SimpleConfig);
    }

    static void setPackage(const KSharedConfigPtr &kdeglobals, const QString &id)
    {
        KConfigGroup(kdeglobals, u"KDE"_s).writeEntry("LookAndFeelPackage", id);
    }

    static void setWindowColor(const KSharedConfigPtr &kdeglobals, const QString &rgb)
    {
        KConfigGroup(kdeglobals, u"Colors:Window"_s).writeEntry("BackgroundNormal", rgb);
    }

private Q_SLOTS:
    void initTestCase()
    {
        QStandardPaths::setTestModeEnabled(true);
        QVERIFY(m_dir.isValid());
        // The style's colours are read from styles/<family>.json (T31).
        qputenv("AEROSHELL_STYLES_DIR", QByteArrayLiteral(STYLES_DIR));
    }

    void ourPackage()
    {
        auto globals = config();
        setPackage(globals, u"org.aeroshell.xp.blue.dark"_s);
        const StyleInfo info = resolveStyle(globals, config(), fakeLookup());
        QCOMPARE(info.family, u"xp"_s);
        QCOMPARE(info.variant, u"blue"_s);
        QCOMPARE(info.mode, u"dark"_s);
        QVERIFY(info.isDark());
        QCOMPARE(info.packageId, u"org.aeroshell.xp.blue.dark"_s);
        QCOMPARE(info.lightPackage, u"org.aeroshell.xp.blue.light"_s);
        QCOMPARE(info.darkPackage, u"org.aeroshell.xp.blue.dark"_s);
        QCOMPARE(info.source, StyleInfo::Source::Package);
    }

    void ourPackageWinsOverLastApplied()
    {
        auto globals = config();
        setPackage(globals, u"org.aeroshell.xp.blue.dark"_s);
        auto rc = config();
        saveLastApplied(rc, lastApplied(u"11"_s, u"default"_s));
        QCOMPARE(resolveStyle(globals, rc, fakeLookup()).family, u"xp"_s);
    }

    void unknownModeIsLight()
    {
        auto globals = config();
        setPackage(globals, u"pkg"_s);
        auto lookup = [](const QString &) {
            return QJsonObject{{u"Family"_s, u"10"_s}, {u"Mode"_s, u"purple"_s}};
        };
        const StyleInfo info = resolveStyle(globals, config(), lookup);
        QCOMPARE(info.family, u"10"_s);
        QCOMPARE(info.variant, u"default"_s); // missing variant falls back to the default
        QCOMPARE(info.mode, u"light"_s);
    }

    void legacyPackage()
    {
        auto globals = config();
        setPackage(globals, u"authui7"_s);
        setWindowColor(globals, u"20,20,20"_s); // ignored: authui7 is light
        const StyleInfo info = resolveStyle(globals, config(), fakeLookup());
        QCOMPARE(info.family, u"7"_s);
        QCOMPARE(info.variant, u"aero"_s);
        QCOMPARE(info.mode, u"light"_s);
        QCOMPARE(info.source, StyleInfo::Source::Legacy);
    }

    void foreignPackageUsesLastApplied()
    {
        auto globals = config();
        setPackage(globals, u"org.kde.breezedark.desktop"_s);
        setWindowColor(globals, u"32,35,38"_s);
        auto rc = config();
        saveLastApplied(rc, lastApplied(u"xp"_s, u"olive"_s));
        const StyleInfo info = resolveStyle(globals, rc, fakeLookup());
        QCOMPARE(info.family, u"xp"_s);
        QCOMPARE(info.variant, u"olive"_s);
        QCOMPARE(info.mode, u"dark"_s); // from the colour scheme, not from aeroshellrc
        QCOMPARE(info.packageId, u"org.kde.breezedark.desktop"_s);
        QVERIFY(info.lightPackage.isEmpty());
        QCOMPARE(info.source, StyleInfo::Source::LastApplied);
    }

    void defaults()
    {
        // A new user gets Windows 10 (STY-024), light unless the scheme is dark.
        auto globals = config();
        setWindowColor(globals, u"239,240,241"_s);
        const StyleInfo info = resolveStyle(globals, config(), fakeLookup());
        QCOMPARE(info.family, u"10"_s);
        QCOMPARE(info.variant, u"default"_s);
        QCOMPARE(info.mode, u"light"_s);
        QVERIFY(info.packageId.isEmpty());
        QCOMPARE(info.source, StyleInfo::Source::Default);
    }

    void nullLookup()
    {
        auto globals = config();
        setPackage(globals, u"org.aeroshell.xp.blue.dark"_s);
        QCOMPARE(resolveStyle(globals, config(), {}).source, StyleInfo::Source::Default);
    }

    void lookupInstalled()
    {
        const QString base = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + u"/plasma/look-and-feel/"_s;
        const QString pkg = base + u"org.aeroshell.xp.blue.dark"_s;
        QVERIFY(QDir().mkpath(pkg));
        QFile file(pkg + u"/metadata.json"_s);
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write(QJsonDocument(QJsonObject{{u"KPlugin"_s, QJsonObject{}}, {u"X-Aeroshell-Style"_s, xpBlueDark()}}).toJson());
        file.close();

        QCOMPARE(lookupInstalledPackage(u"org.aeroshell.xp.blue.dark"_s), xpBlueDark());
        QVERIFY(lookupInstalledPackage(u"missing"_s).isEmpty());
        QVERIFY(lookupInstalledPackage(u"../look-and-feel/org.aeroshell.xp.blue.dark"_s).isEmpty());
        QVERIFY(lookupInstalledPackage(QString()).isEmpty());

        QDir(base).removeRecursively();
    }

    void liveChange()
    {
        auto globals = config();
        setPackage(globals, u"authui7"_s);
        globals->sync();

        Style style(globals, config(), fakeLookup());
        QCOMPARE(style.family(), u"7"_s);
        QSignalSpy spy(&style, &Style::changed);

        // Another process applies a new look-and-feel package.
        KConfig other(globals->name(), KConfig::SimpleConfig);
        KConfigGroup(&other, u"KDE"_s).writeEntry("LookAndFeelPackage", u"org.aeroshell.xp.blue.dark"_s);
        other.sync();

        QVERIFY(spy.wait(5000));
        QCOMPARE(style.family(), u"xp"_s);
        QVERIFY(style.dark());
        QCOMPARE(style.info().source, StyleInfo::Source::Package);

        // Unrelated change: no signal.
        spy.clear();
        KConfigGroup(&other, u"General"_s).writeEntry("Unrelated", 1);
        other.sync();
        QVERIFY(!spy.wait(1500));
    }

    void animationSwitchReachesKwin()
    {
        // T50 round 2: the one "Animation effects" switch of T49 silences KWin's
        // window animations too - kwinrc [KDE] AnimationDurationFactor=0 - and
        // switching it back on puts the person's own speed back.
        const QString kwinPath = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation)
                                 + u"/kwinrc"_s;
        QFile::remove(kwinPath);

        auto globals = config();
        setPackage(globals, u"authui7"_s);
        globals->sync();
        auto rc = config();
        Style style(globals, rc, fakeLookup());
        QVERIFY(style.animations());

        const auto kwinValue = [&kwinPath](bool *present) {
            KConfig kwin(kwinPath, KConfig::SimpleConfig);
            const KConfigGroup kde(&kwin, u"KDE"_s);
            *present = kde.hasKey("AnimationDurationFactor");
            return kde.readEntry("AnimationDurationFactor", 1.0);
        };
        bool present = false;

        style.setAnimations(false);
        QVERIFY(!style.animations());
        QCOMPARE(kwinValue(&present), 0.0);
        QVERIFY(present);
        // kwinrc had no key of its own: that is what switching on gives back.
        QCOMPARE(KConfigGroup(rc.data(), u"Effects"_s).readEntry("AnimationDurationFactor", 1.0), -1.0);

        style.setAnimations(true);
        QVERIFY(style.animations());
        kwinValue(&present);
        QVERIFY(!present);
        QVERIFY(!KConfigGroup(rc.data(), u"Effects"_s).hasKey("AnimationDurationFactor"));

        // A speed the person had chosen comes back as it was.
        KConfig kwinWrite(kwinPath, KConfig::SimpleConfig);
        KConfigGroup(&kwinWrite, u"KDE"_s).writeEntry("AnimationDurationFactor", 0.5);
        kwinWrite.sync();
        style.setAnimations(false);
        QCOMPARE(kwinValue(&present), 0.0);
        style.setAnimations(true);
        QCOMPARE(kwinValue(&present), 0.5);
        QVERIFY(present);
        QFile::remove(kwinPath);
    }

    void qmlSingleton()
    {
        // Style::self() reads the test-mode kdeglobals.
        auto globals = KSharedConfig::openConfig(u"kdeglobals"_s, KConfig::NoGlobals);
        setPackage(globals, u"authui7"_s);
        globals->sync();

        QQmlEngine engine;
        engine.addImportPath(QStringLiteral(QML_IMPORT_DIR));
        QQmlComponent component(&engine);
        component.setData(R"(
            import QtQml
            import org.aeroshell.style
            QtObject {
                property string family: Style.family
                property string variant: Style.variant
                property bool dark: Style.dark
            }
        )",
                          QUrl());
        std::unique_ptr<QObject> object(component.create());
        QVERIFY2(object, qPrintable(component.errorString()));
        QCOMPARE(object->property("family").toString(), u"7"_s);
        QCOMPARE(object->property("variant").toString(), u"aero"_s);
        QCOMPARE(object->property("dark").toBool(), false);
    }
    void styleTokens()
    {
        const QJsonObject style{
            {u"tokens"_s, QJsonObject{{u"button"_s, QJsonObject{{u"height"_s, 30},
                                                               {u"colors"_s, QJsonObject{{u"text"_s, u"#112233"_s}}}}}}},
            {u"variants"_s, QJsonObject{{u"blue"_s, QJsonObject{
                {u"tokens"_s, QJsonObject{{u"button"_s, QJsonObject{{u"radius"_s, 4}}}}},
                {u"modes"_s, QJsonObject{{u"dark"_s, QJsonObject{
                    {u"tokens"_s, QJsonObject{{u"button"_s, QJsonObject{{u"height"_s, 28}}}}}}}}}}}}},
        };

        const StyleTokens tokens = StyleTokens::resolve(style, u"blue"_s, u"dark"_s);
        QVERIFY(tokens.loaded);
        QCOMPARE(tokens.button.height, 28); // mode wins
        QCOMPARE(tokens.button.radius, 4);  // variant wins over the default
        QCOMPARE(tokens.button.text.name(), u"#112233"_s);
        QCOMPARE(tokens.button.minWidth, 75); // untouched default
        QCOMPARE(tokens.scrollbar.extent, 17);

        QVERIFY(!StyleTokens::fromJson({}).loaded);
    }

    void styleTokensFromFile()
    {
        qputenv("AEROSHELL_STYLES_DIR", QByteArrayLiteral(STYLES_DIR));
        StyleInfo info;
        info.family = u"xp"_s;
        info.variant = u"blue"_s;
        info.mode = u"light"_s;
        const StyleTokens tokens = StyleTokens::load(info);
        QVERIFY(tokens.loaded);
        QCOMPARE(tokens.button.height, 23);
        QCOMPARE(tokens.button.borderColor.name(), u"#003c74"_s);
        QCOMPARE(tokens.scrollbar.extent, 17);
        QCOMPARE(tokens.button.hoverInner.name(), u"#fdd889"_s);
        QCOMPARE(tokens.field.border.name(), u"#7f9db9"_s);
        QCOMPARE(tokens.field.height, 21);
        QCOMPARE(tokens.indicator.size, 13);
        QCOMPARE(tokens.indicator.mark.name(), u"#21a121"_s);

        // A family without a token block falls back to the base style.
        info.family = u"7"_s;
        info.variant = u"aero"_s;
        const StyleTokens aero = StyleTokens::load(info);
        QVERIFY(aero.loaded);
        QCOMPARE(aero.button.radius, 4);
        QCOMPARE(aero.button.borderColor.name(), u"#6a8db3"_s);

        // 7's dark mode overrides only the colours the fact of darkness
        // changes: the metrics stay the light ones (T19).
        info.mode = u"dark"_s;
        const StyleTokens dark = StyleTokens::load(info);
        QVERIFY(dark.loaded);
        QCOMPARE(dark.button.text.name(), u"#f0f0f0"_s);
        QCOMPARE(dark.button.face.name(), u"#33414f"_s);
        QCOMPARE(dark.field.background.name(), u"#1e2024"_s);
        QCOMPARE(dark.chrome.menuBackground.name(), u"#2b2b30"_s);
        QCOMPARE(dark.chrome.menuDisabledText.name(), u"#7a7a80"_s);
        QCOMPARE(dark.button.height, aero.button.height);
        QCOMPARE(dark.scrollbar.extent, aero.scrollbar.extent);

        // 10 and 11 have a dark mode of their own (T20): the colours of the
        // dark Windows, the metrics of the light style.
        for (const auto &family : {u"10"_s, u"11"_s}) {
            info.family = family;
            info.variant = u"default"_s;
            info.mode = u"light"_s;
            const StyleTokens light = StyleTokens::load(info);
            QVERIFY(light.loaded);
            info.mode = u"dark"_s;
            const StyleTokens darkmode = StyleTokens::load(info);
            QVERIFY(darkmode.loaded);
            QCOMPARE(darkmode.button.text.name(), u"#ffffff"_s);
            QCOMPARE(darkmode.field.text.name(), u"#ffffff"_s);
            QCOMPARE(darkmode.chrome.menuText.name(), u"#ffffff"_s);
            QCOMPARE(darkmode.chrome.menuBackground.name(), u"#2b2b2b"_s);
            QCOMPARE(darkmode.chrome.menuDisabledText.name(), u"#6d6d6d"_s);
            QCOMPARE(darkmode.chrome.statusBackground.name(),
                     family == u"10"_s ? u"#202020"_s : u"#1c1c1c"_s);
            QCOMPARE(darkmode.button.face.name(),
                     family == u"10"_s ? u"#333333"_s : u"#2d2d2d"_s);
            QCOMPARE(darkmode.button.height, light.button.height);
            QCOMPARE(darkmode.button.radius, light.button.radius);
            QCOMPARE(darkmode.scrollbar.extent, light.scrollbar.extent);
        }
    }

    void stylePalette()
    {
        // The calendar popup's palette, loaded from the plasmoid itself.
        auto globals = KSharedConfig::openConfig(u"kdeglobals"_s, KConfig::NoGlobals);
        const QString lookAndFeel = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + u"/plasma/look-and-feel"_s;
        for (const auto &[id, mode] : {std::pair{u"org.aeroshell.xp.blue.light"_s, u"light"_s}, std::pair{u"org.aeroshell.xp.blue.dark"_s, u"dark"_s}}) {
            QVERIFY(QDir().mkpath(lookAndFeel + u'/' + id));
            QFile meta(lookAndFeel + u'/' + id + u"/metadata.json"_s);
            QVERIFY(meta.open(QIODevice::WriteOnly));
            meta.write(QJsonDocument(QJsonObject{{u"X-Aeroshell-Style"_s,
                                                  QJsonObject{{u"Family"_s, u"xp"_s},
                                                              {u"Variant"_s, u"blue"_s},
                                                              {u"Mode"_s, mode},
                                                              {u"Light"_s, u"org.aeroshell.xp.blue.light"_s},
                                                              {u"Dark"_s, u"org.aeroshell.xp.blue.dark"_s}}}})
                           .toJson());
        }

        setPackage(globals, u"authui7"_s);
        globals->sync();
        Style::self()->reload();

        QQmlEngine engine;
        engine.addImportPath(QStringLiteral(QML_IMPORT_DIR));
        QQmlComponent component(&engine, QUrl::fromLocalFile(QStringLiteral(STYLE_PALETTE_QML)));
        std::unique_ptr<QObject> palette(component.create());
        QVERIFY2(palette, qPrintable(component.errorString()));

        // QColor lives in QtGui, which the test does not link: QVariant converts it to "#rrggbb"
        auto color = [&palette](const char *name) {
            return palette->property(name).toString();
        };

        // 7, light: what the popup always looked like
        QCOMPARE(palette->property("family").toString(), u"7"_s);
        QVERIFY(palette->property("analogClock").toBool());
        QCOMPARE(color("linkColor"), u"#0066cc"_s);
        QCOMPARE(color("footerColor"), u"#f1f5fb"_s);
        QCOMPARE(color("footerBorderTop"), u"#ccd9ea"_s);

        // XP, light: no analogue clock, Luna colours
        setPackage(globals, u"org.aeroshell.xp.blue.light"_s);
        globals->sync();
        Style::self()->reload();
        QCOMPARE(palette->property("family").toString(), u"xp"_s);
        QVERIFY(!palette->property("analogClock").toBool());
        QCOMPARE(color("linkColor"), u"#215dc6"_s);
        QCOMPARE(color("footerColor"), u"#ece9d8"_s);

        // XP, dark: the bindings follow the live style change
        setPackage(globals, u"org.aeroshell.xp.blue.dark"_s);
        globals->sync();
        Style::self()->reload();
        QVERIFY(palette->property("dark").toBool());
        QVERIFY(!palette->property("analogClock").toBool());
        QCOMPARE(color("linkColor"), u"#7fb2ff"_s);
        QCOMPARE(color("footerColor"), u"#2b2c30"_s);
    }
};

QTEST_GUILESS_MAIN(StyleTest)

#include "styletest.moc"
