// SPDX-License-Identifier: LGPL-2.1-or-later

// pingwin-style: show, list and apply shell styles.
//
//   pingwin-style get [--json]
//   pingwin-style list
//   pingwin-style apply [--family F] [--variant V] [--mode light|dark] [--dry-run]
//   pingwin-style colour [--accent #rrggbb] [--intensity 0.6] [--transparency on|off]
//                         [--accent-on start,taskbar] [--reset] [--json]
//
// apply fills in what is not given from the current style, so
// "pingwin-style apply --mode dark" switches the current style to dark.
// colour keeps the person's colour choice in pingwinrc [Colour]; the shell,
// which watches that file, recolours at once (T31, COL-004).

#include <QCommandLineParser>
#include <QCoreApplication>
#include <QJsonDocument>
#include <QJsonObject>
#include <QTextStream>

#include <KConfigGroup>
#include <KSharedConfig>

#include <optional>

#include "applyplan.h"
#include "colour.h"
#include "style.h"
#include "stylecatalog.h"

using namespace Pingwin;
using namespace Qt::StringLiterals;

namespace
{
QTextStream &out()
{
    static QTextStream s(stdout);
    return s;
}

QTextStream &err()
{
    static QTextStream s(stderr);
    return s;
}

QString sourceName(StyleInfo::Source source)
{
    switch (source) {
    case StyleInfo::Source::Package:
        return u"package"_s;
    case StyleInfo::Source::Legacy:
        return u"legacy"_s;
    case StyleInfo::Source::LastApplied:
        return u"last-applied"_s;
    case StyleInfo::Source::Default:
        return u"default"_s;
    }
    return {};
}

int cmdGet(bool json)
{
    const StyleInfo info = Style::self()->info();
    if (json) {
        const QJsonObject o{
            {u"family"_s, info.family},
            {u"variant"_s, info.variant},
            {u"mode"_s, info.mode},
            {u"packageId"_s, info.packageId},
            {u"lightPackage"_s, info.lightPackage},
            {u"darkPackage"_s, info.darkPackage},
            {u"source"_s, sourceName(info.source)},
        };
        out() << QJsonDocument(o).toJson(QJsonDocument::Compact) << Qt::endl;
    } else {
        out() << info.family << ' ' << info.variant << ' ' << info.mode << Qt::endl;
        out() << "package: " << (info.packageId.isEmpty() ? u"(none)"_s : info.packageId) << " (" << sourceName(info.source) << ')' << Qt::endl;
    }
    return 0;
}

int cmdList(const StyleCatalog &catalog)
{
    const QString current = Style::self()->packageId();
    for (const QString &family : catalog.families()) {
        out() << family << "  " << catalog.familyName(family) << Qt::endl;
        for (const QString &variant : catalog.variants(family)) {
            for (const QString &mode : catalog.modes(family, variant)) {
                const QString id = packageIdFor(family, variant, mode);
                const bool installed = !lookupInstalledPackage(id).isEmpty();
                out() << (id == current ? "  * " : "    ") << variant << ' ' << mode << "  " << catalog.variantName(family, variant) << "  " << id
                      << (installed ? "" : "  [package not installed]") << Qt::endl;
            }
        }
    }
    return 0;
}

int cmdApply(const StyleCatalog &catalog, QString family, QString variant, QString mode, bool dryRun)
{
    const StyleInfo current = Style::self()->info();
    const bool familyGiven = !family.isEmpty();
    if (family.isEmpty()) {
        family = current.family;
    }
    if (!catalog.families().contains(family)) {
        err() << "pingwin-style: unknown style family '" << family << "' (see 'pingwin-style list')" << Qt::endl;
        return 2;
    }
    if (variant.isEmpty()) {
        // keep the variant only when staying in the same family
        const QStringList variants = catalog.variants(family);
        variant = (!familyGiven || family == current.family) && variants.contains(current.variant) ? current.variant : variants.value(0);
    }
    if (mode.isEmpty()) {
        mode = catalog.modes(family, variant).contains(current.mode) ? current.mode : u"light"_s;
    }

    if (!catalog.contains(family, variant, mode)) {
        err() << "pingwin-style: no style " << family << ' ' << variant << ' ' << mode << " (see 'pingwin-style list')" << Qt::endl;
        return 2;
    }
    const QString id = packageIdFor(family, variant, mode);
    if (lookupInstalledPackage(id).isEmpty()) {
        err() << "pingwin-style: look-and-feel package " << id << " is not installed" << Qt::endl;
        return 2;
    }

    // The one setting that turns program names and icons off (T68).
    const bool appNames = KConfigGroup(KSharedConfig::openConfig(u"pingwinrc"_s, KConfig::NoGlobals), u"Apps"_s)
                              .readEntry(u"Names"_s, true);
    const ApplyPlan plan = buildApplyPlan(family, variant, mode, catalog.applySettings(family, variant, mode),
                                          catalog.lookandfeelSettings(family, variant, mode), currentDisplay(),
                                          appNames);
    for (const QString &warning : plan.warnings) {
        err() << "warning: " << warning << Qt::endl;
    }

    if (dryRun) {
        for (const ApplyAction &action : plan.actions) {
            out() << action.describe() << Qt::endl;
        }
        return 0;
    }

    const ApplyResult result = executeApplyPlan(plan, runProgram);
    for (const QString &message : result.messages) {
        err() << (result.ok ? "warning: " : "error: ") << message << Qt::endl;
    }
    if (!result.ok) {
        return 1;
    }
    Style::self()->reload();
    syncGlassColour();
    out() << "Applied " << catalog.familyName(family) << ' ' << catalog.variantName(family, variant) << " (" << mode << ')' << Qt::endl;
    return 0;
}
int cmdColour(const QString &accent, const QString &intensity, const QString &transparency, const QString &accentOn, bool reset, bool json)
{
    if (reset) {
        resetColourChoice();
    } else {
        ColourOverrides choice;
        if (!accent.isEmpty()) {
            const QColor colour(accent);
            if (!colour.isValid()) {
                err() << "pingwin-style: '" << accent << "' is not a colour (#rrggbb or #aarrggbb)" << Qt::endl;
                return 2;
            }
            choice.accent = colour;
        }
        if (!transparency.isEmpty()) {
            const QString value = transparency.toLower();
            if (value == u"on"_s || value == u"true"_s) {
                choice.transparency = true;
            } else if (value == u"off"_s || value == u"false"_s) {
                choice.transparency = false;
            } else {
                err() << "pingwin-style: --transparency takes on or off, not '" << transparency << '\'' << Qt::endl;
                return 2;
            }
        }
        if (!intensity.isEmpty()) {
            bool ok = false;
            const qreal value = intensity.toDouble(&ok);
            if (!ok || value < 0.0 || value > 1.0) {
                err() << "pingwin-style: --intensity takes a number from 0 to 1, not '" << intensity << '\'' << Qt::endl;
                return 2;
            }
            choice.intensity = value;
        }
        if (!accentOn.isEmpty()) {
            // The surfaces the accent is drawn on, exactly as given: the
            // three boxes of 10's and 11's colour page (T32).
            const QStringList surfaces = accentOn.toLower().split(u',', Qt::SkipEmptyParts);
            bool start = false;
            bool taskbar = false;
            bool titlebars = false;
            for (const QString &surface : surfaces) {
                const QString name = surface.trimmed();
                if (name == u"start"_s) {
                    start = true;
                } else if (name == u"taskbar"_s) {
                    taskbar = true;
                } else if (name == u"titlebars"_s) {
                    titlebars = true;
                } else if (name != u"none"_s) {
                    err() << "pingwin-style: --accent-on takes start, taskbar or titlebars, not '" << name << '\'' << Qt::endl;
                    return 2;
                }
            }
            choice.accentOnStart = start;
            choice.accentOnTaskbar = taskbar;
            choice.accentOnTitlebars = titlebars;
        }
        // Written with Notify: the shell's Style watches pingwinrc and
        // recolours at once, without a restart (COL-004).
        writeColourChoice(choice);
    }

    Style::self()->reload();
    syncGlassColour();
    const QString error = Style::self()->colourError();
    if (!error.isEmpty()) {
        err() << "error: " << error << Qt::endl;
        return 1;
    }
    const QVariantMap colours = Style::self()->colours();
    if (json) {
        out() << QJsonDocument(QJsonObject::fromVariantMap(colours)).toJson(QJsonDocument::Compact) << Qt::endl;
        return 0;
    }
    const StyleInfo info = Style::self()->info();
    out() << info.family << ' ' << info.variant << ' ' << info.mode << Qt::endl;
    for (auto it = colours.begin(); it != colours.end(); ++it) {
        out() << "  " << it.key() << "  " << it.value().toString() << Qt::endl;
    }
    return 0;
}
} // namespace

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    app.setApplicationName(u"pingwin-style"_s);

    QCommandLineParser parser;
    parser.setApplicationDescription(u"Show, list and apply shell styles (Windows XP, 7, 10, 11)."_s);
    parser.addHelpOption();
    parser.addPositionalArgument(u"command"_s, u"get, list, apply or colour"_s);
    const QCommandLineOption jsonOption(u"json"_s, u"get, colour: print JSON."_s);
    const QCommandLineOption familyOption(u"family"_s, u"apply: style family (xp, 7, 10, 11)."_s, u"family"_s);
    const QCommandLineOption variantOption(u"variant"_s, u"apply: variant inside the family."_s, u"variant"_s);
    const QCommandLineOption modeOption(u"mode"_s, u"apply: light or dark."_s, u"mode"_s);
    const QCommandLineOption dryRunOption(u"dry-run"_s, u"apply: print the steps, change nothing."_s);
    const QCommandLineOption accentOption(u"accent"_s, u"colour: the accent colour, #rrggbb."_s, u"colour"_s);
    const QCommandLineOption intensityOption(u"intensity"_s, u"colour: the colour intensity, 0 to 1."_s, u"value"_s);
    const QCommandLineOption transparencyOption(u"transparency"_s, u"colour: on or off."_s, u"state"_s);
    const QCommandLineOption accentOnOption(u"accent-on"_s, u"colour: where the accent shows: start,taskbar,titlebars (none for nowhere)."_s, u"surfaces"_s);
    const QCommandLineOption resetOption(u"reset"_s, u"colour: drop the person's choice, back to the style's."_s);
    const QCommandLineOption stylesDirOption(u"styles-dir"_s, u"Read style descriptions from this directory."_s, u"dir"_s);
    parser.addOptions({jsonOption, familyOption, variantOption, modeOption, dryRunOption, accentOption, intensityOption, transparencyOption, accentOnOption, resetOption,
                       stylesDirOption});
    parser.process(app);

    const QStringList args = parser.positionalArguments();
    const QString command = args.value(0);

    StyleCatalog catalog;
    if (parser.isSet(stylesDirOption)) {
        catalog.load({parser.value(stylesDirOption)});
    } else {
        catalog.loadInstalled();
    }
    for (const QString &error : catalog.errors()) {
        err() << "warning: " << error << Qt::endl;
    }

    if (command == u"get") {
        return cmdGet(parser.isSet(jsonOption));
    }
    if (command == u"list") {
        return cmdList(catalog);
    }
    if (command == u"apply") {
        return cmdApply(catalog, parser.value(familyOption), parser.value(variantOption), parser.value(modeOption), parser.isSet(dryRunOption));
    }
    if (command == u"colour") {
        return cmdColour(parser.value(accentOption), parser.value(intensityOption), parser.value(transparencyOption), parser.value(accentOnOption),
                         parser.isSet(resetOption), parser.isSet(jsonOption));
    }
    parser.showHelp(1);
}
