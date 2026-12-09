// SPDX-License-Identifier: LGPL-2.1-or-later

#pragma once

#include <QColor>
#include <QJsonObject>
#include <QMap>
#include <QString>
#include <QVariantMap>

#include <optional>

#include "pingwinstyle_export.h"
#include "style.h"

class KConfig;

namespace Pingwin
{

/**
 * What the person chose instead of the style's own colour inputs:
 * pingwinrc [Colour] (T31, COL-001). Anything unset comes from
 * styles/<family>.json.
 */
struct PINGWINSTYLE_EXPORT ColourOverrides {
    std::optional<QColor> accent;
    std::optional<qreal> intensity;
    std::optional<bool> transparency;
    std::optional<bool> accentOnStart;
    std::optional<bool> accentOnTaskbar;
    std::optional<bool> accentOnTitlebars;

    bool isEmpty() const;
};

/// The person's colour choice, pingwinrc [Colour] (T31, COL-001). A key that
/// is not there means "as the style says".
PINGWINSTYLE_EXPORT ColourOverrides readColourChoice();
/// The same out of a given configuration (Style reads its own pingwinrc).
PINGWINSTYLE_EXPORT ColourOverrides readColourChoice(KConfig *config);
/// Writes the choice, with KConfig::Notify: the shell's Style watches the file
/// and recolours at once, without a restart (COL-004). Fields left unset keep
/// what was written before.
PINGWINSTYLE_EXPORT void writeColourChoice(const ColourOverrides &overrides);
/// Drops the choice; the style's own inputs come back.
PINGWINSTYLE_EXPORT void resetColourChoice();
/// Windows 7's glass is coloured by KWin's aeroglassblur, which keeps the
/// colour in kwinrc as hue, saturation, brightness and strength. Gives it the
/// current style's accent and intensity; does nothing in the other styles.
PINGWINSTYLE_EXPORT void syncGlassColour();

/**
 * The colours a style draws with, worked out from a few inputs.
 *
 * The "colour" block of styles/<family>.json (merged top level -> variant ->
 * mode, like "tokens") has the inputs (`accent`, `intensity`, `transparency`,
 * `accentOn.*`; `mode` and `dark` come from the style itself) and the derived
 * colours, each a small formula: colour literals (#rrggbb, #aarrggbb), numbers,
 * names of inputs or other derived colours, mix/lighten/darken/alpha/contrast
 * and `condition ? a : b`. See docs/experience/spec/11-styles.md, COL-002.
 *
 * A broken formula, a name that is not there or a cycle is an error with the
 * colour's name in it, not a black colour on the screen (COL-002).
 */
class PINGWINSTYLE_EXPORT ColourSet
{
public:
    /// Colours of one style, variant and mode; `overrides` win over the style.
    static ColourSet resolve(const QJsonObject &style, const QString &variant, const QString &mode, const ColourOverrides &overrides = {});

    /// Reads the installed style description of `info` (or PINGWIN_STYLES_DIR).
    static ColourSet load(const StyleInfo &info, const ColourOverrides &overrides = {});

    bool isValid() const
    {
        return m_error.isEmpty();
    }
    QString errorString() const
    {
        return m_error;
    }
    bool hasColour(const QString &name) const
    {
        return m_colours.contains(name);
    }
    /// The inputs the colours were worked out from, after the person's choice
    /// won over the style's: accent (#rrggbb), intensity, transparency and
    /// accentOn.start / .taskbar / .titlebars.
    QVariantMap inputs() const
    {
        return m_inputs;
    }
    QColor accent() const
    {
        return m_inputs.value(QStringLiteral("accent")).value<QColor>();
    }
    qreal intensity() const
    {
        return m_inputs.value(QStringLiteral("intensity")).toDouble();
    }
    bool transparency() const
    {
        return m_inputs.value(QStringLiteral("transparency")).toBool();
    }
    bool accentOnStart() const
    {
        return m_inputs.value(QStringLiteral("accentOn.start")).toBool();
    }
    bool accentOnTaskbar() const
    {
        return m_inputs.value(QStringLiteral("accentOn.taskbar")).toBool();
    }
    bool accentOnTitlebars() const
    {
        return m_inputs.value(QStringLiteral("accentOn.titlebars")).toBool();
    }
    /// Invalid QColor for a name that is not there.
    QColor colour(const QString &name) const;
    QMap<QString, QColor> colours() const
    {
        return m_colours;
    }
    /// The same, as QML/JS-friendly strings: "#rrggbb" or "#aarrggbb".
    QVariantMap colourMap() const;

    bool operator==(const ColourSet &other) const
    {
        return m_error == other.m_error && m_inputs == other.m_inputs && m_colours == other.m_colours;
    }

private:
    QMap<QString, QColor> m_colours;
    QVariantMap m_inputs;
    QString m_error;
};

} // namespace Pingwin
