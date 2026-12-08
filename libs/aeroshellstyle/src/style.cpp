// SPDX-License-Identifier: LGPL-2.1-or-later

#include "style.h"

#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QStandardPaths>

#include <KConfigGroup>
#include <KConfigWatcher>
#include <KDirWatch>

#include "colour.h"

using namespace Qt::StringLiterals;

namespace Aeroshell
{

namespace
{
// The style of a new user is Windows 10 (STY-024): most people come to Linux
// from Windows 10.
const auto defaultFamily = u"10"_s;
const auto defaultVariant = u"default"_s;
const auto light = u"light"_s;
const auto dark = u"dark"_s;

struct LegacyPackage {
    QLatin1StringView id;
    QLatin1StringView family;
    QLatin1StringView variant;
    QLatin1StringView mode;
};

// Packages from before styles/ existed.
constexpr LegacyPackage legacyPackages[] = {
    {QLatin1StringView("authui7"), QLatin1StringView("7"), QLatin1StringView("aero"), QLatin1StringView("light")},
};

QString validMode(const QString &mode)
{
    return mode == dark ? dark : light;
}

// Dark if the window background of the colour scheme is dark.
// Colours are stored as "r,g,b"; read as ints to avoid depending on KConfigGui.
QString modeFromColors(const KSharedConfigPtr &kdeglobals)
{
    const QList<int> rgb = KConfigGroup(kdeglobals, u"Colors:Window"_s).readEntry("BackgroundNormal", QList<int>());
    if (rgb.size() < 3) {
        return light;
    }
    const double luma = (0.299 * rgb[0] + 0.587 * rgb[1] + 0.114 * rgb[2]) / 255.0;
    return luma < 0.5 ? dark : light;
}
} // namespace

QJsonObject lookupInstalledPackage(const QString &packageId)
{
    if (packageId.isEmpty() || packageId.contains(u'/')) {
        return {};
    }
    const QString path = QStandardPaths::locate(QStandardPaths::GenericDataLocation, u"plasma/look-and-feel/%1/metadata.json"_s.arg(packageId));
    if (path.isEmpty()) {
        return {};
    }
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }
    return QJsonDocument::fromJson(file.readAll()).object().value(u"X-Aeroshell-Style").toObject();
}

StyleInfo resolveStyle(const KSharedConfigPtr &kdeglobals, const KSharedConfigPtr &aeroshellrc, const PackageLookup &lookup)
{
    StyleInfo info;
    info.packageId = KConfigGroup(kdeglobals, u"KDE"_s).readEntry("LookAndFeelPackage", QString());

    // 1. Our package
    const QJsonObject meta = lookup ? lookup(info.packageId) : QJsonObject();
    const QString metaFamily = meta.value(u"Family").toString();
    if (!metaFamily.isEmpty()) {
        info.family = metaFamily;
        info.variant = meta.value(u"Variant").toString(defaultVariant);
        info.mode = validMode(meta.value(u"Mode").toString());
        info.lightPackage = meta.value(u"Light").toString();
        info.darkPackage = meta.value(u"Dark").toString();
        info.source = StyleInfo::Source::Package;
        return info;
    }

    // 2. Known older package
    for (const auto &legacy : legacyPackages) {
        if (info.packageId == legacy.id) {
            info.family = legacy.family;
            info.variant = legacy.variant;
            info.mode = legacy.mode;
            info.source = StyleInfo::Source::Legacy;
            return info;
        }
    }

    // 3. Foreign package: our last style, mode from the colours
    const KConfigGroup last(aeroshellrc, u"Style"_s);
    const QString lastFamily = last.readEntry("Family", QString());
    if (!lastFamily.isEmpty()) {
        info.family = lastFamily;
        info.variant = last.readEntry("Variant", defaultVariant);
        info.mode = modeFromColors(kdeglobals);
        info.source = StyleInfo::Source::LastApplied;
        return info;
    }

    // 4. Default
    info.family = defaultFamily;
    info.variant = defaultVariant;
    info.mode = modeFromColors(kdeglobals);
    info.source = StyleInfo::Source::Default;
    return info;
}

void saveLastApplied(const KSharedConfigPtr &aeroshellrc, const StyleInfo &info)
{
    KConfigGroup group(aeroshellrc, u"Style"_s);
    group.writeEntry("Family", info.family, KConfig::Notify);
    group.writeEntry("Variant", info.variant, KConfig::Notify);
    group.writeEntry("Mode", info.mode, KConfig::Notify);
    aeroshellrc->sync();
}

class Style::Private
{
public:
    KSharedConfigPtr kdeglobals;
    KSharedConfigPtr aeroshellrc;
    PackageLookup lookup;
    StyleInfo info;
    ColourSet colour;
    bool animations = true;
    QList<KConfigWatcher::Ptr> watchers;
    KDirWatch dirWatch;
};

namespace {
// Windows' one switch of ANIM-006 stops *all* animations, the windows' too: the
// panel's own animations ask Style.animations, KWin's ask its animation speed.
// Off writes kwinrc [KDE] AnimationDurationFactor=0, which KWin applies to
// every animation it starts (and to our scripted effect, whose durations go
// through animationTime()); on puts the person's own factor back. That value
// waits in aeroshellrc [Effects] AnimationDurationFactor while the switch is
// off; -1 there means kwinrc had no such key, and switching on takes it away
// again instead of writing KWin's default of 1.
void setKwinAnimationFactor(const KSharedConfigPtr &aeroshellrc, bool animations)
{
    const KSharedConfigPtr kwinrc = KSharedConfig::openConfig(u"kwinrc"_s, KConfig::NoGlobals);
    // Somebody else (System Settings, kwriteconfig6) may have written it since.
    kwinrc->reparseConfiguration();
    KConfigGroup kwin(kwinrc, u"KDE"_s);
    KConfigGroup effects(aeroshellrc, u"Effects"_s);
    if (!animations) {
        if (!effects.hasKey(u"AnimationDurationFactor"_s)) {
            effects.writeEntry(u"AnimationDurationFactor"_s,
                               kwin.hasKey(u"AnimationDurationFactor"_s)
                                   ? kwin.readEntry(u"AnimationDurationFactor"_s, 1.0)
                                   : -1.0);
        }
        if (kwin.readEntry(u"AnimationDurationFactor"_s, 1.0) != 0.0) {
            kwin.writeEntry(u"AnimationDurationFactor"_s, 0.0);
            kwinrc->sync();
        }
    } else if (effects.hasKey(u"AnimationDurationFactor"_s)) {
        const double before = effects.readEntry(u"AnimationDurationFactor"_s, 1.0);
        if (before < 0.0) {
            kwin.deleteEntry(u"AnimationDurationFactor"_s);
        } else {
            kwin.writeEntry(u"AnimationDurationFactor"_s, before);
        }
        effects.deleteEntry(u"AnimationDurationFactor"_s);
        kwinrc->sync();
    }
}
} // namespace

Style *Style::self()
{
    static Style *instance = new Style(KSharedConfig::openConfig(u"kdeglobals"_s, KConfig::NoGlobals),
                                       KSharedConfig::openConfig(u"aeroshellrc"_s, KConfig::NoGlobals),
                                       lookupInstalledPackage);
    return instance;
}

Style::Style(KSharedConfigPtr kdeglobals, KSharedConfigPtr aeroshellrc, PackageLookup lookup, QObject *parent)
    : QObject(parent)
    , d(std::make_unique<Private>())
{
    d->kdeglobals = std::move(kdeglobals);
    d->aeroshellrc = std::move(aeroshellrc);
    d->lookup = std::move(lookup);
    d->info = resolveStyle(d->kdeglobals, d->aeroshellrc, d->lookup);
    d->colour = ColourSet::load(d->info, readColourChoice(d->aeroshellrc.data()));
    d->animations = KConfigGroup(d->aeroshellrc, u"Effects"_s).readEntry("Animations", true);
    if (!d->animations) {
        // The switch was left off: KWin's windows stay still too, even if
        // something has put its animation speed back meanwhile.
        setKwinAnimationFactor(d->aeroshellrc, false);
        d->aeroshellrc->sync();
    }

    // KConfigWatcher reports writes made with KConfig::Notify instantly;
    // KDirWatch catches everything else (tools writing the files directly).
    for (const auto &config : {d->kdeglobals, d->aeroshellrc}) {
        const QString name = config->name();
        if (QDir::isAbsolutePath(name)) {
            d->dirWatch.addFile(name); // KConfigWatcher only supports names in the config dir
            continue;
        }
        auto watcher = KConfigWatcher::create(config);
        connect(watcher.data(), &KConfigWatcher::configChanged, this, &Style::reload);
        d->watchers.append(watcher);
        d->dirWatch.addFile(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + u'/' + name);
    }
    connect(&d->dirWatch, &KDirWatch::dirty, this, &Style::reload);
    connect(&d->dirWatch, &KDirWatch::created, this, &Style::reload);
    connect(&d->dirWatch, &KDirWatch::deleted, this, &Style::reload);
}

Style::~Style() = default;

void Style::reload()
{
    d->kdeglobals->reparseConfiguration();
    d->aeroshellrc->reparseConfiguration();
    const StyleInfo info = resolveStyle(d->kdeglobals, d->aeroshellrc, d->lookup);
    const ColourSet colour = ColourSet::load(info, readColourChoice(d->aeroshellrc.data()));
    const bool animations = KConfigGroup(d->aeroshellrc, u"Effects"_s).readEntry("Animations", true);
    const bool styleChanged = !(info == d->info);
    const bool colourChanged = !(colour == d->colour);
    const bool animationsDiffer = animations != d->animations;
    d->info = info;
    d->colour = colour;
    d->animations = animations;
    if (animationsDiffer) {
        Q_EMIT animationsChanged();
    }
    if (colourChanged) {
        Q_EMIT coloursChanged();
    }
    if (styleChanged) {
        Q_EMIT changed();
    }
}

StyleInfo Style::info() const
{
    return d->info;
}

QString Style::family() const
{
    return d->info.family;
}

QString Style::variant() const
{
    return d->info.variant;
}

QString Style::mode() const
{
    return d->info.mode;
}

bool Style::dark() const
{
    return d->info.isDark();
}

QString Style::packageId() const
{
    return d->info.packageId;
}

QString Style::lightPackage() const
{
    return d->info.lightPackage;
}

QString Style::darkPackage() const
{
    return d->info.darkPackage;
}

QColor Style::colour(const QString &name) const
{
    return d->colour.colour(name);
}

QVariantMap Style::colours() const
{
    return d->colour.colourMap();
}

QString Style::colourError() const
{
    return d->colour.errorString();
}

QColor Style::accent() const
{
    return d->colour.accent();
}

qreal Style::intensity() const
{
    return d->colour.intensity();
}

bool Style::transparency() const
{
    return d->colour.transparency();
}

bool Style::accentOnStart() const
{
    return d->colour.accentOnStart();
}

bool Style::accentOnTaskbar() const
{
    return d->colour.accentOnTaskbar();
}

bool Style::accentOnTitlebars() const
{
    return d->colour.accentOnTitlebars();
}

bool Style::animations() const
{
    return d->animations;
}

void Style::setAnimations(bool on)
{
    if (on == d->animations) {
        return;
    }
    KConfigGroup group(d->aeroshellrc, u"Effects"_s);
    group.writeEntry("Animations", on, KConfig::Notify);
    setKwinAnimationFactor(d->aeroshellrc, on);
    d->aeroshellrc->sync();
    // KConfigWatcher normally reloads us at once; do it here too so a direct
    // call from QML reads back the new value even when the watcher is late.
    reload();
}

} // namespace Aeroshell

#include "moc_style.cpp"
