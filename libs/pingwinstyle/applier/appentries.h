// SPDX-License-Identifier: LGPL-2.1-or-later

#pragma once

#include <QJsonObject>
#include <QLocale>
#include <QMap>
#include <QString>
#include <QStringList>
#include <QVector>

namespace Pingwin
{

/**
 * One program whose name and icon a style gives Windows' name and its theme's
 * picture (T68): written as a .desktop file of our own on top of the system
 * one, so the program itself is not touched.
 */
struct AppEntry {
    QString id; ///< "org.kde.dolphin": the name in apps.json and styles/*.json
    QStringList desktopFiles; ///< the system files it stands for, e.g. {org.kde.dolphin.desktop}
    QString name; ///< the name the system's language shows
    QMap<QString, QString> names; ///< every language given, for Name[xx]= lines
    QString icon; ///< an icon name of the style's theme (empty: keep the program's own)
    QStringList keywords; ///< words that still find it, the old names among them
};

/// The names every style shares, read from share/pingwin/apps.json (empty when
/// that file is not installed). A style's apply.apps only carries differences.
QJsonObject commonApps();

/**
 * Turns a merged apps block (common names under the style's differences) into
 * entries for one language. Entries without a name and icon are dropped; a
 * missing or unknown name/icon is reported in `warnings`.
 */
QVector<AppEntry> makeAppEntries(const QJsonObject &apps, const QLocale &locale, QStringList *warnings = nullptr);

/// Where a .desktop file of the system is looked for (the writable data dir
/// first, as XDG says), so a person's own file can be told from the system one.
QStringList appDesktopSearchDirs();

/**
 * Writes our .desktop overrides under the writable applications directory.
 *
 * - every entry keeps the system file's other keys (Exec, MimeType, ...) and
 *   replaces Name, Name[<lang>], Icon and Keywords;
 * - a file of the person's own (no X-Pingwin-App marker) is left alone;
 * - files of ours that this list does not name are removed, so the previous
 *   style's icons and names do not stay behind.
 *
 * Returns whether anything on disk changed; what could not be done is put in
 * `messages`.
 */
bool writeAppEntries(const QVector<AppEntry> &entries, QStringList *messages = nullptr);

} // namespace Pingwin
