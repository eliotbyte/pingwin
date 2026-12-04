// SPDX-License-Identifier: LGPL-2.1-or-later

#include "stylecatalog.h"

#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QStandardPaths>

using namespace Qt::StringLiterals;

namespace Aeroshell
{

QJsonObject mergeJson(const QJsonObject &base, const QJsonObject &over)
{
    QJsonObject out = base;
    for (auto it = over.begin(); it != over.end(); ++it) {
        const QJsonValue current = out.value(it.key());
        if (current.isObject() && it.value().isObject()) {
            out.insert(it.key(), mergeJson(current.toObject(), it.value().toObject()));
        } else {
            out.insert(it.key(), it.value());
        }
    }
    return out;
}

QString packageIdFor(const QString &family, const QString &variant, const QString &mode)
{
    return u"org.aeroshell.%1.%2.%3"_s.arg(family, variant, mode);
}

void StyleCatalog::load(const QStringList &dirs)
{
    for (const QString &dir : dirs) {
        const auto files = QDir(dir).entryInfoList({u"*.json"_s}, QDir::Files, QDir::Name);
        for (const QFileInfo &info : files) {
            QFile file(info.filePath());
            if (!file.open(QIODevice::ReadOnly)) {
                m_errors << u"%1: cannot open"_s.arg(info.filePath());
                continue;
            }
            QJsonParseError error;
            const QJsonObject style = QJsonDocument::fromJson(file.readAll(), &error).object();
            const QString family = style.value(u"family").toString();
            if (error.error != QJsonParseError::NoError || family.isEmpty()) {
                m_errors << u"%1: not a style description"_s.arg(info.filePath());
                continue;
            }
            if (!m_styles.contains(family)) {
                m_styles.insert(family, style);
            }
        }
    }
}

void StyleCatalog::loadInstalled()
{
    load(QStandardPaths::locateAll(QStandardPaths::GenericDataLocation, u"aeroshell/styles"_s, QStandardPaths::LocateDirectory));
}

QStringList StyleCatalog::families() const
{
    return m_styles.keys();
}

QStringList StyleCatalog::variants(const QString &family) const
{
    return m_styles.value(family).value(u"variants").toObject().keys();
}

QStringList StyleCatalog::modes(const QString &family, const QString &variant) const
{
    return m_styles.value(family).value(u"variants").toObject().value(variant).toObject().value(u"modes").toObject().keys();
}

QString StyleCatalog::familyName(const QString &family) const
{
    return m_styles.value(family).value(u"name").toString(family);
}

QString StyleCatalog::variantName(const QString &family, const QString &variant) const
{
    return m_styles.value(family).value(u"variants").toObject().value(variant).toObject().value(u"name").toString(variant);
}

bool StyleCatalog::contains(const QString &family, const QString &variant, const QString &mode) const
{
    return modes(family, variant).contains(mode);
}

QJsonObject StyleCatalog::applySettings(const QString &family, const QString &variant, const QString &mode) const
{
    const QJsonObject style = m_styles.value(family);
    const QJsonObject vdesc = style.value(u"variants").toObject().value(variant).toObject();
    const QJsonObject mdesc = vdesc.value(u"modes").toObject().value(mode).toObject();
    return mergeJson(mergeJson(style.value(u"apply").toObject(), vdesc.value(u"apply").toObject()), mdesc.value(u"apply").toObject());
}

QJsonObject StyleCatalog::lookandfeelSettings(const QString &family, const QString &variant, const QString &mode) const
{
    const QJsonObject style = m_styles.value(family);
    const QJsonObject vdesc = style.value(u"variants").toObject().value(variant).toObject();
    const QJsonObject mdesc = vdesc.value(u"modes").toObject().value(mode).toObject();
    return mergeJson(mergeJson(style.value(u"lookandfeel").toObject(), vdesc.value(u"lookandfeel").toObject()),
                     mdesc.value(u"lookandfeel").toObject());
}

} // namespace Aeroshell
