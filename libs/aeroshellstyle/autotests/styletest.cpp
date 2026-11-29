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
        QCOMPARE(info.variant, u"aero"_s); // missing variant falls back to the default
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
        auto globals = config();
        setWindowColor(globals, u"239,240,241"_s);
        const StyleInfo info = resolveStyle(globals, config(), fakeLookup());
        QCOMPARE(info.family, u"7"_s);
        QCOMPARE(info.variant, u"aero"_s);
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
