// SPDX-License-Identifier: LGPL-2.1-or-later

#pragma once

#include <QJsonObject>
#include <QMap>
#include <QString>
#include <QStringList>

namespace Aeroshell
{

/// Merges JSON objects recursively: objects are merged key by key,
/// anything else in `over` replaces the value in `base`.
QJsonObject mergeJson(const QJsonObject &base, const QJsonObject &over);

QString packageIdFor(const QString &family, const QString &variant, const QString &mode);

/**
 * Style descriptions (styles/<family>.json), installed to
 * share/aeroshell/styles. See tools/styles/gen_lookandfeel.py for the format.
 */
class StyleCatalog
{
public:
    /// Loads every *.json in the given directories; earlier directories win.
    void load(const QStringList &dirs);
    /// Loads from the installed locations (XDG data dirs).
    void loadInstalled();

    QStringList families() const;
    QStringList variants(const QString &family) const;
    QStringList modes(const QString &family, const QString &variant) const;
    QString familyName(const QString &family) const;
    QString variantName(const QString &family, const QString &variant) const;
    bool contains(const QString &family, const QString &variant, const QString &mode) const;

    /// The "apply" section merged top level -> variant -> mode.
    QJsonObject applySettings(const QString &family, const QString &variant, const QString &mode) const;
    /// The "lookandfeel" section merged top level -> variant -> mode.
    QJsonObject lookandfeelSettings(const QString &family, const QString &variant, const QString &mode) const;

    QStringList errors() const
    {
        return m_errors;
    }

private:
    QMap<QString, QJsonObject> m_styles; // family -> style file
    QStringList m_errors;
};

} // namespace Aeroshell
