// SPDX-License-Identifier: LGPL-2.1-or-later

// The colour inputs and formulas of a style (T31, COL-002/003): the functions,
// the condition, references and cycles, and every styles/<family>.json.

#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>

#include <KConfig>
#include <KConfigGroup>
#include <KSharedConfig>

#include "colour.h"
#include "style.h"
#include "tokens.h"

using namespace Aeroshell;
using namespace Qt::StringLiterals;

namespace
{

QJsonObject styleWith(const QJsonObject &derived, const QJsonObject &inputs = {})
{
    return QJsonObject{{u"family"_s, u"test"_s},
                       {u"colour"_s, QJsonObject{{u"inputs"_s, inputs}, {u"derived"_s, derived}}}};
}

ColourSet resolve(const QJsonObject &derived, const QJsonObject &inputs = {}, const QString &mode = u"light"_s)
{
    return ColourSet::resolve(styleWith(derived, inputs), u"default"_s, mode);
}

QString name(const ColourSet &set, const char *colour)
{
    return set.colour(QString::fromLatin1(colour)).name();
}

} // namespace

class ColourTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void initTestCase()
    {
        QStandardPaths::setTestModeEnabled(true);
        qputenv("AEROSHELL_STYLES_DIR", QByteArrayLiteral(STYLES_DIR));
    }

    void mix()
    {
        const ColourSet set = resolve({{u"mid"_s, u"mix(#000000, #ffffff, 0.5)"_s}});
        QVERIFY2(set.isValid(), qPrintable(set.errorString()));
        QCOMPARE(name(set, "mid"), u"#808080"_s);
    }

    void lightenAndDarken()
    {
        const ColourSet set = resolve({
            {u"lighter"_s, u"lighten(#000000, 0.5)"_s},
            {u"darker"_s, u"darken(#ffffff, 0.5)"_s},
        });
        QVERIFY2(set.isValid(), qPrintable(set.errorString()));
        QCOMPARE(name(set, "lighter"), u"#808080"_s);
        QCOMPARE(name(set, "darker"), u"#808080"_s);
    }

    void alpha()
    {
        const ColourSet set = resolve({{u"faded"_s, u"alpha(#112233, 0.5)"_s}});
        QVERIFY2(set.isValid(), qPrintable(set.errorString()));
        QCOMPARE(set.colour(u"faded"_s).alpha(), 128);
        QCOMPARE(set.colour(u"faded"_s).name(), u"#112233"_s);
        QCOMPARE(set.colourMap().value(u"faded"_s).toString(), u"#80112233"_s);
    }

    void contrast()
    {
        const ColourSet set = resolve({
            {u"onDark"_s, u"contrast(#202020)"_s},
            {u"onLight"_s, u"contrast(#e0e0e0)"_s},
        });
        QVERIFY2(set.isValid(), qPrintable(set.errorString()));
        QCOMPARE(name(set, "onDark"), u"#ffffff"_s);
        QCOMPARE(name(set, "onLight"), u"#000000"_s);
    }

    void conditionOnBooleanInput()
    {
        const QJsonObject derived{{u"background"_s, u"alpha(#000000, transparency ? 0.5 : 1)"_s}};
        const ColourSet opaque = resolve(derived, {{u"transparency"_s, false}});
        QVERIFY2(opaque.isValid(), qPrintable(opaque.errorString()));
        QCOMPARE(opaque.colour(u"background"_s).alpha(), 255);

        const ColourSet transparent = resolve(derived, {{u"transparency"_s, true}});
        QVERIFY2(transparent.isValid(), qPrintable(transparent.errorString()));
        QCOMPARE(transparent.colour(u"background"_s).alpha(), 128);
    }

    void conditionOnMode()
    {
        const QJsonObject derived{{u"text"_s, u"dark ? #ffffff : #000000"_s}};
        QCOMPARE(name(resolve(derived, {}, u"light"_s), "text"), u"#000000"_s);
        QCOMPARE(name(resolve(derived, {}, u"dark"_s), "text"), u"#ffffff"_s);
    }

    void referenceToReference()
    {
        const ColourSet set = resolve({
            {u"base"_s, u"#102030"_s},
            {u"alias"_s, u"base"_s},
            {u"mixed"_s, u"mix(alias, #ffffff, 0.5)"_s},
        });
        QVERIFY2(set.isValid(), qPrintable(set.errorString()));
        QCOMPARE(name(set, "mixed"), u"#889098"_s);
    }

    void cycleIsAnError()
    {
        const ColourSet set = resolve({{u"a"_s, u"b"_s}, {u"b"_s, u"a"_s}});
        QVERIFY(!set.isValid());
        QVERIFY2(set.errorString().contains(u"cycle"_s), qPrintable(set.errorString()));
        QVERIFY(set.errorString().contains(u"a -> b -> a"_s) || set.errorString().contains(u"b -> a -> b"_s));
    }

    void unknownNameIsAnError()
    {
        const ColourSet set = resolve({{u"a"_s, u"start.nowhere"_s}});
        QVERIFY(!set.isValid());
        QVERIFY2(set.errorString().contains(u"unknown name 'start.nowhere'"_s), qPrintable(set.errorString()));
    }

    void unknownFunctionIsAnError()
    {
        const ColourSet set = resolve({{u"a"_s, u"blend(#000000, #ffffff, 0.5)"_s}});
        QVERIFY(!set.isValid());
        QVERIFY2(set.errorString().contains(u"unknown function 'blend()'"_s), qPrintable(set.errorString()));
    }

    void numberInsteadOfFormula()
    {
        const ColourSet set = resolve({{u"fixed"_s, 2039583}}); // 0x1f1f1f, a colour as a number (COL-002)
        QVERIFY2(set.isValid(), qPrintable(set.errorString()));
        QCOMPARE(name(set, "fixed"), u"#1f1f1f"_s);
    }

    void brokenFormulaIsAnError()
    {
        const ColourSet shortColour = resolve({{u"a"_s, u"#12345"_s}});
        QVERIFY(!shortColour.isValid());
        QVERIFY2(shortColour.errorString().contains(u"not a colour"_s), qPrintable(shortColour.errorString()));

        const ColourSet wrongType = resolve({{u"a"_s, true}});
        QVERIFY(!wrongType.isValid());

        const ColourSet wrongArguments = resolve({{u"a"_s, u"mix(#000000, #ffffff)"_s}});
        QVERIFY(!wrongArguments.isValid());
        QVERIFY2(wrongArguments.errorString().contains(u"takes 3 arguments"_s), qPrintable(wrongArguments.errorString()));
    }

    void choiceOverridesTheStyle()
    {
        const QJsonObject derived{{u"tile"_s, u"accent"_s}, {u"background"_s, u"alpha(#1f1f1f, transparency ? 0.9 : 1)"_s}};
        ColourOverrides overrides;
        overrides.accent = QColor(u"#e81123"_s);
        overrides.transparency = false;
        const ColourSet set = ColourSet::resolve(styleWith(derived, {{u"accent"_s, u"#0078d7"_s}}), u"default"_s, u"light"_s, overrides);
        QVERIFY2(set.isValid(), qPrintable(set.errorString()));
        QCOMPARE(name(set, "tile"), u"#e81123"_s);
        QCOMPARE(set.colour(u"background"_s).alpha(), 255);
    }

    void everyStyleDerives()
    {
        const QDir dir(QStringLiteral(STYLES_DIR));
        const QStringList files = dir.entryList({u"*.json"_s}, QDir::Files, QDir::Name);
        QVERIFY(!files.isEmpty());
        int styles = 0;
        for (const QString &file : files) {
            QFile stream(dir.filePath(file));
            QVERIFY2(stream.open(QIODevice::ReadOnly), qPrintable(file));
            const QJsonObject style = QJsonDocument::fromJson(stream.readAll()).object();
            const QJsonObject variants = style.value(u"variants"_s).toObject();
            QVERIFY2(!variants.isEmpty(), qPrintable(file));
            for (auto variant = variants.begin(); variant != variants.end(); ++variant) {
                const QJsonObject modes = variant.value().toObject().value(u"modes"_s).toObject();
                QVERIFY2(!modes.isEmpty(), qPrintable(file));
                for (auto mode = modes.begin(); mode != modes.end(); ++mode) {
                    const ColourSet set = ColourSet::resolve(style, variant.key(), mode.key());
                    QVERIFY2(set.isValid(), qPrintable(u"%1 %2/%3: %4"_s.arg(file, variant.key(), mode.key(), set.errorString())));
                    QVERIFY2(set.colours().size() >= 4, qPrintable(file));
                    ++styles;
                }
            }
        }
        QCOMPARE(styles, 8); // xp light and dark, 7 light and dark, 10 and 11 light and dark
    }

    void tenStartColoursAreTheOldOnes()
    {
        const QJsonObject style = loadStyleDescription(u"10"_s);
        const ColourSet set = ColourSet::resolve(style, u"default"_s, u"light"_s);
        QVERIFY2(set.isValid(), qPrintable(set.errorString()));
        // What Win10StartMenu.qml held as constants before T31.
        QCOMPARE(set.colourMap().value(u"start.background"_s).toString(), u"#e61f1f1f"_s);
        QCOMPARE(name(set, "start.strip"), u"#1a1a1a"_s);
        QCOMPARE(name(set, "start.text"), u"#ffffff"_s);
        QCOMPARE(name(set, "start.muted"), u"#a0a0a0"_s);
        QCOMPARE(name(set, "start.tile"), u"#0078d7"_s);
        QCOMPARE(set.colourMap().value(u"start.hover"_s).toString(), u"#2affffff"_s);
        // Opaque since T23's second round: Windows 10's power flyout is a dark
        // acrylic without a see-through, and the list's rows read through the
        // old 0.95 one.
        QCOMPARE(set.colourMap().value(u"start.flyout"_s).toString(), u"#2b2b2b"_s);
        QCOMPARE(set.colourMap().value(u"start.searchBox"_s).toString(), u"#14ffffff"_s);
        QCOMPARE(name(set, "start.search"), u"#1f1f1f"_s);

        // Windows 10's own Start menu is dark in both modes, so its dark mode
        // keeps those colours (T20).
        const ColourSet tenDark = ColourSet::resolve(style, u"default"_s, u"dark"_s);
        QVERIFY2(tenDark.isValid(), qPrintable(tenDark.errorString()));
        QCOMPARE(tenDark.colourMap().value(u"start.background"_s).toString(), u"#e61f1f1f"_s);
        QCOMPARE(name(tenDark, "start.text"), u"#ffffff"_s);
    }

    void elevenStartTurnsDark()
    {
        // T20: Windows 11's Start menu is white in light and #202020 in dark;
        // the light values stay as they were (the formulas branch on `dark`).
        const QJsonObject style = loadStyleDescription(u"11"_s);
        const ColourSet light = ColourSet::resolve(style, u"default"_s, u"light"_s);
        QVERIFY2(light.isValid(), qPrintable(light.errorString()));
        QCOMPARE(name(light, "start.eleven.window"), u"#f3f3f3"_s);
        QCOMPARE(name(light, "start.eleven.text"), u"#1b1b1b"_s);

        const ColourSet dark = ColourSet::resolve(style, u"default"_s, u"dark"_s);
        QVERIFY2(dark.isValid(), qPrintable(dark.errorString()));
        QCOMPARE(name(dark, "start.eleven.window"), u"#202020"_s);
        QCOMPARE(name(dark, "start.eleven.text"), u"#ffffff"_s);
        QCOMPARE(name(dark, "start.eleven.muted"), u"#c5c5c5"_s);
        QCOMPARE(name(dark, "start.eleven.card"), u"#2d2d2d"_s);
        QCOMPARE(name(dark, "start.eleven.accent"), u"#4cc2ff"_s);
        QCOMPARE(name(dark, "start.text"), u"#ffffff"_s);
        QCOMPARE(name(dark, "start.search"), u"#1c1c1c"_s);
    }

    void aeroshellrcOverridesTheStyle()
    {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        auto globals = KSharedConfig::openConfig(dir.filePath(u"kdeglobals"_s), KConfig::SimpleConfig);
        auto rc = KSharedConfig::openConfig(dir.filePath(u"aeroshellrc"_s), KConfig::SimpleConfig);
        KConfigGroup(globals, u"KDE"_s).writeEntry("LookAndFeelPackage", u"org.aeroshell.10.default.light"_s);
        globals->sync();

        const PackageLookup lookup = [](const QString &id) {
            return id.startsWith(u"org.aeroshell.10."_s)
                ? QJsonObject{{u"Family"_s, u"10"_s}, {u"Variant"_s, u"default"_s}, {u"Mode"_s, u"light"_s}}
                : QJsonObject();
        };
        Style style(globals, rc, lookup);
        QVERIFY2(style.colourError().isEmpty(), qPrintable(style.colourError()));
        QCOMPARE(style.colour(u"start.tile"_s).name(), u"#0078d7"_s);

        // Another process (aeroshell-style colour) chooses a red accent.
        QSignalSpy spy(&style, &Style::coloursChanged);
        KConfig other(rc->name(), KConfig::SimpleConfig);
        KConfigGroup(&other, u"Colour"_s).writeEntry("Accent", u"#e81123"_s, KConfig::Notify);
        other.sync();
        QVERIFY(spy.wait(5000));
        QCOMPARE(style.colour(u"start.tile"_s).name(), u"#e81123"_s);
        QCOMPARE(style.colours().value(u"start.tile"_s).toString(), u"#e81123"_s);

        // Reset: back to the style's own accent.
        QSignalSpy resetSpy(&style, &Style::coloursChanged);
        KConfig reset(rc->name(), KConfig::SimpleConfig);
        KConfigGroup(&reset, u"Colour"_s).deleteGroup();
        reset.sync();
        QVERIFY(resetSpy.wait(5000));
        QCOMPARE(style.colour(u"start.tile"_s).name(), u"#0078d7"_s);
    }
};

QTEST_GUILESS_MAIN(ColourTest)

#include "colourtest.moc"
