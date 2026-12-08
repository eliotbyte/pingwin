// SPDX-License-Identifier: LGPL-2.1-or-later

#pragma once

#include <QColor>
#include <QJsonObject>
#include <QObject>
#include <QString>
#include <QVariantMap>

#include <KSharedConfig>

#include <functional>
#include <memory>

#include "aeroshellstyle_export.h"

namespace Aeroshell
{

/**
 * The style the shell is drawn in: family (xp, 7, 10, 11), variant
 * inside the family (e.g. blue/olive/silver for xp) and mode (light, dark).
 */
struct AEROSHELLSTYLE_EXPORT StyleInfo {
    enum class Source {
        Package, ///< our look-and-feel package, read from its metadata
        Legacy, ///< a known older package (authui7)
        LastApplied, ///< foreign package; our style from aeroshellrc
        Default, ///< nothing known; built-in default
    };

    QString family;
    QString variant;
    QString mode;
    QString packageId; ///< applied look-and-feel package id, may be foreign
    QString lightPackage; ///< our light package of this family/variant, if any
    QString darkPackage; ///< our dark package of this family/variant, if any
    Source source = Source::Default;

    bool isDark() const
    {
        return mode == QLatin1String("dark");
    }
    bool operator==(const StyleInfo &) const = default;
};

/// Returns the "X-Aeroshell-Style" object of a look-and-feel package, or
/// an empty object if the package is not found or is not ours.
using PackageLookup = std::function<QJsonObject(const QString &packageId)>;

/// Looks the package up in the XDG data dirs (plasma/look-and-feel/<id>/metadata.json).
AEROSHELLSTYLE_EXPORT QJsonObject lookupInstalledPackage(const QString &packageId);

/**
 * Works out the current style.
 *
 * 1. The applied look-and-feel package (kdeglobals [KDE] LookAndFeelPackage)
 *    is ours: take family/variant/mode from its metadata.
 * 2. It is a known older package (authui7): its fixed style.
 * 3. Foreign package (e.g. Breeze): family and variant from aeroshellrc
 *    [Style] (the last style we applied), mode from the colour scheme
 *    brightness.
 * 4. Nothing at all: 10 / default, light unless the colour scheme is dark.
 */
AEROSHELLSTYLE_EXPORT StyleInfo resolveStyle(const KSharedConfigPtr &kdeglobals, const KSharedConfigPtr &aeroshellrc, const PackageLookup &lookup);

/// Stores the style as the last one applied (aeroshellrc [Style]).
AEROSHELLSTYLE_EXPORT void saveLastApplied(const KSharedConfigPtr &aeroshellrc, const StyleInfo &info);

/**
 * Current style with change notification. Use Style::self() in
 * applications; the constructor taking configs is for tests.
 * Needs a QCoreApplication and its event loop (change watching uses
 * D-Bus and file notifications).
 */
class AEROSHELLSTYLE_EXPORT Style : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString family READ family NOTIFY changed)
    Q_PROPERTY(QString variant READ variant NOTIFY changed)
    Q_PROPERTY(QString mode READ mode NOTIFY changed)
    Q_PROPERTY(bool dark READ dark NOTIFY changed)
    Q_PROPERTY(QString packageId READ packageId NOTIFY changed)
    Q_PROPERTY(QString lightPackage READ lightPackage NOTIFY changed)
    Q_PROPERTY(QString darkPackage READ darkPackage NOTIFY changed)
    Q_PROPERTY(QVariantMap colours READ colours NOTIFY coloursChanged)
    Q_PROPERTY(QString colourError READ colourError NOTIFY coloursChanged)
    // The colour inputs in force: the style's own, or the person's choice
    // (COL-001, T32). QML draws with the derived colours; these are for the
    // window that shows and changes them.
    Q_PROPERTY(QColor accent READ accent NOTIFY coloursChanged)
    Q_PROPERTY(qreal intensity READ intensity NOTIFY coloursChanged)
    Q_PROPERTY(bool transparency READ transparency NOTIFY coloursChanged)
    Q_PROPERTY(bool accentOnStart READ accentOnStart NOTIFY coloursChanged)
    Q_PROPERTY(bool accentOnTaskbar READ accentOnTaskbar NOTIFY coloursChanged)
    Q_PROPERTY(bool accentOnTitlebars READ accentOnTitlebars NOTIFY coloursChanged)
    // Windows' "Animation effects" (ANIM-006): off means every animation of
    // the shell is skipped at once. Stored in aeroshellrc [Effects] Animations.
    Q_PROPERTY(bool animations READ animations NOTIFY animationsChanged)

public:
    static Style *self();

    Style(KSharedConfigPtr kdeglobals, KSharedConfigPtr aeroshellrc, PackageLookup lookup, QObject *parent = nullptr);
    ~Style() override;

    StyleInfo info() const;

    QString family() const;
    QString variant() const;
    QString mode() const;
    bool dark() const;
    QString packageId() const;
    QString lightPackage() const;
    QString darkPackage() const;

    /// A colour the current style derives from its colour inputs
    /// (styles/<family>.json, "colour"; COL-002): invalid if there is none.
    Q_INVOKABLE QColor colour(const QString &name) const;
    /// All of them, as "#rrggbb"/"#aarrggbb" for QML.
    QVariantMap colours() const;
    /// The error of the colour formulas, empty when they all worked out.
    QString colourError() const;
    /// The colour inputs in force (COL-001).
    QColor accent() const;
    qreal intensity() const;
    bool transparency() const;
    bool accentOnStart() const;
    bool accentOnTaskbar() const;
    bool accentOnTitlebars() const;

    /// Whether animations are played at all (ANIM-006).
    bool animations() const;
    /// Writes the switch back to aeroshellrc [Effects] Animations, and carries
    /// it to KWin: off writes kwinrc [KDE] AnimationDurationFactor=0 (KWin's own
    /// windows stop animating too, as Windows' one switch stops everything),
    /// on puts the person's previous factor back.
    Q_INVOKABLE void setAnimations(bool on);

    /// Re-reads the configuration; emits changed() if the style changed.
    Q_INVOKABLE void reload();

Q_SIGNALS:
    void changed();
    /// An input of the colours changed (aeroshellrc [Colour], COL-004).
    void coloursChanged();
    /// The "Animation effects" switch changed (ANIM-006).
    void animationsChanged();

private:
    class Private;
    std::unique_ptr<Private> d;
};

} // namespace Aeroshell
