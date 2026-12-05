// SPDX-License-Identifier: LGPL-2.1-or-later

#pragma once

#include <QColor>
#include <QJsonObject>
#include <QMap>
#include <QString>
#include <QVariantMap>

#include <optional>

#include "aeroshellstyle_export.h"
#include "style.h"

namespace Aeroshell
{

/**
 * What the person chose instead of the style's own colour inputs:
 * aeroshellrc [Colour] (T31, COL-001). Anything unset comes from
 * styles/<family>.json.
 */
struct AEROSHELLSTYLE_EXPORT ColourOverrides {
    std::optional<QColor> accent;
    std::optional<qreal> intensity;
    std::optional<bool> transparency;
    std::optional<bool> accentOnStart;
    std::optional<bool> accentOnTaskbar;
    std::optional<bool> accentOnTitlebars;

    bool isEmpty() const;
};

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
class AEROSHELLSTYLE_EXPORT ColourSet
{
public:
    /// Colours of one style, variant and mode; `overrides` win over the style.
    static ColourSet resolve(const QJsonObject &style, const QString &variant, const QString &mode, const ColourOverrides &overrides = {});

    /// Reads the installed style description of `info` (or AEROSHELL_STYLES_DIR).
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
        return m_error == other.m_error && m_colours == other.m_colours;
    }

private:
    QMap<QString, QColor> m_colours;
    QString m_error;
};

} // namespace Aeroshell
