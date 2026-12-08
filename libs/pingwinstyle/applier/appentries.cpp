// SPDX-License-Identifier: LGPL-2.1-or-later

#include "appentries.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QSaveFile>
#include <QSet>
#include <QStandardPaths>

using namespace Qt::StringLiterals;

namespace Pingwin
{
namespace
{

/// The XDG application directories, the writable one first.
QStringList applicationsDirs()
{
    QStringList dirs;
    const QStringList data = QStandardPaths::standardLocations(QStandardPaths::GenericDataLocation);
    for (const QString &dir : data) {
        dirs << dir + u"/applications"_s;
    }
    return dirs;
}

QString targetDir()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + u"/applications"_s;
}

const QString marker = u"X-Pingwin-App="_s;

bool isOurs(const QString &text)
{
    return text.contains(u"\nX-Pingwin-App="_s) || text.startsWith(marker);
}

QString appOf(const QString &text)
{
    const qsizetype at = text.indexOf(marker);
    if (at < 0) {
        return {};
    }
    const qsizetype end = text.indexOf(u'\n', at);
    return text.mid(at + marker.size(), (end < 0 ? text.size() : end) - at - marker.size()).trimmed();
}

QString pickName(const QJsonObject &names, const QLocale &locale)
{
    const QString lang = locale.name().section(u'_', 0, 0);
    if (names.contains(lang)) {
        return names.value(lang).toString();
    }
    if (names.contains(u"en"_s)) {
        return names.value(u"en"_s).toString();
    }
    // Any other language is better than no name at all (the first one given).
    if (!names.isEmpty()) {
        return names.constBegin().value().toString();
    }
    return {};
}

QStringList stringList(const QJsonValue &value)
{
    QStringList list;
    for (const QJsonValue &item : value.toArray()) {
        const QString text = item.toString().trimmed();
        if (!text.isEmpty()) {
            list << text;
        }
    }
    return list;
}

bool isEntryKey(const QString &key)
{
    return key == u"Name"_s || key.startsWith(u"Name["_s) || key == u"Icon"_s || key == u"Keywords"_s
        || key.startsWith(u"Keywords["_s) || key == u"X-Pingwin-App"_s;
}

/**
 * The system file's text with our keys in its [Desktop Entry] group.
 *
 * The other keys are kept as they are: Exec, MimeType, OnlyShowIn and whatever
 * else the program relies on. The program's own names are added to Keywords,
 * which is what lets the Start menu's search still find it under the old one.
 */
QString rewrite(const QString &original, const AppEntry &entry)
{
    QStringList lines = original.split(u'\n');
    qsizetype header = -1;
    qsizetype groupEnd = lines.size();
    for (qsizetype i = 0; i < lines.size(); ++i) {
        const QString trimmed = lines[i].trimmed();
        if (trimmed == u"[Desktop Entry]"_s) {
            header = i;
            continue;
        }
        if (header >= 0 && trimmed.startsWith(u'[')) {
            groupEnd = i;
            break;
        }
    }
    if (header < 0) {
        return {};
    }

    QStringList keywords = entry.keywords;
    QStringList kept;
    for (qsizetype i = header + 1; i < groupEnd; ++i) {
        const QString line = lines[i];
        const qsizetype eq = line.indexOf(u'=');
        const QString key = eq < 0 ? QString() : line.left(eq).trimmed();
        if (isEntryKey(key)) {
            // The names the search knew the program by before stay findable as
            // keywords; only the plain one and the languages this tree ships
            // are worth keeping, not every translation of the system file.
            if ((key == u"Name"_s || key == u"Name[en]"_s || key == u"Name[ru]"_s) && eq >= 0) {
                keywords << line.mid(eq + 1).trimmed();
            } else if ((key == u"Keywords"_s || key == u"Keywords[ru]"_s) && eq >= 0) {
                // The program's own keywords stay: they are how the search
                // found it under words nobody would think of.
                for (const QString &word : line.mid(eq + 1).split(u';', Qt::SkipEmptyParts)) {
                    keywords << word.trimmed();
                }
            }
            continue;
        }
        kept << line;
    }

    QStringList ours;
    if (!entry.name.isEmpty()) {
        ours << u"Name=%1"_s.arg(entry.name);
    }
    for (auto name = entry.names.constBegin(); name != entry.names.constEnd(); ++name) {
        if (!name.value().isEmpty()) {
            ours << u"Name[%1]=%2"_s.arg(name.key(), name.value());
        }
    }
    if (!entry.icon.isEmpty()) {
        ours << u"Icon=%1"_s.arg(entry.icon);
    }
    QStringList all;
    for (const QString &word : std::as_const(keywords)) {
        const QString trimmed = word.trimmed();
        if (!trimmed.isEmpty() && !all.contains(trimmed, Qt::CaseInsensitive)) {
            all << trimmed;
        }
    }
    if (!all.isEmpty()) {
        ours << u"Keywords=%1;"_s.arg(all.join(u';'));
    }
    ours << marker + entry.id;

    QStringList out;
    out << lines.mid(0, header + 1);
    out << ours;
    out << kept;
    // A blank line before the next group keeps the file readable.
    if (groupEnd > header + 1 && !kept.isEmpty() && groupEnd < lines.size()) {
        out << QString();
    }
    out << lines.mid(groupEnd);
    return out.join(u'\n');
}

} // namespace

QStringList appDesktopSearchDirs()
{
    return applicationsDirs();
}

QJsonObject commonApps()
{
    const QString path = QStandardPaths::locate(QStandardPaths::GenericDataLocation, u"pingwin/apps.json"_s);
    if (path.isEmpty()) {
        return {};
    }
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }
    return QJsonDocument::fromJson(file.readAll()).object().value(u"apps"_s).toObject();
}

QVector<AppEntry> makeAppEntries(const QJsonObject &apps, const QLocale &locale, QStringList *warnings)
{
    QVector<AppEntry> entries;
    for (auto it = apps.constBegin(); it != apps.constEnd(); ++it) {
        const QJsonObject spec = it.value().toObject();
        AppEntry entry;
        entry.id = it.key();
        const QJsonObject names = spec.value(u"name"_s).toObject();
        entry.name = pickName(names, locale);
        for (auto name = names.constBegin(); name != names.constEnd(); ++name) {
            const QString text = name.value().toString();
            if (!text.isEmpty()) {
                entry.names.insert(name.key(), text);
            }
        }
        entry.icon = spec.value(u"icon"_s).toString();
        if (entry.name.isEmpty() && entry.icon.isEmpty()) {
            if (warnings) {
                *warnings << u"apply.apps.%1 has neither a name nor an icon"_s.arg(entry.id);
            }
            continue;
        }
        const QJsonValue desktop = spec.value(u"desktop"_s);
        if (desktop.isString()) {
            entry.desktopFiles << desktop.toString();
        } else if (desktop.isArray()) {
            entry.desktopFiles = stringList(desktop);
        }
        if (entry.desktopFiles.isEmpty()) {
            entry.desktopFiles << entry.id + u".desktop"_s;
        }
        entry.keywords = stringList(spec.value(u"keywords"_s));
        // Both languages of the name stay findable, whatever the system speaks.
        for (auto name = names.constBegin(); name != names.constEnd(); ++name) {
            entry.keywords << name.value().toString();
        }
        entries << entry;
    }
    return entries;
}

bool writeAppEntries(const QVector<AppEntry> &entries, QStringList *messages)
{
    const QString dir = targetDir();
    QDir().mkpath(dir);
    bool changed = false;
    QSet<QString> wanted;

    for (const AppEntry &entry : entries) {
        wanted << entry.id;
        for (const QString &desktopFile : entry.desktopFiles) {
            QString source;
            for (const QString &applications : applicationsDirs()) {
                const QString candidate = applications + u'/' + desktopFile;
                if (!QFileInfo::exists(candidate)) {
                    continue;
                }
                QFile file(candidate);
                if (file.open(QIODevice::ReadOnly)) {
                    const QString text = QString::fromUtf8(file.readAll());
                    // Our own file is never the base: it carries the previous
                    // style's name and icon.
                    if (!isOurs(text)) {
                        source = text;
                        break;
                    }
                }
            }
            if (source.isEmpty()) {
                // A program this machine does not have: nothing to name.
                continue;
            }
            const QString path = dir + u'/' + desktopFile;
            if (QFileInfo::exists(path)) {
                QFile existing(path);
                if (existing.open(QIODevice::ReadOnly) && !isOurs(QString::fromUtf8(existing.readAll()))) {
                    if (messages) {
                        *messages << u"%1 is your own file, left as it is"_s.arg(desktopFile);
                    }
                    continue;
                }
            }
            const QString text = rewrite(source, entry);
            if (text.isEmpty()) {
                if (messages) {
                    *messages << u"%1: no [Desktop Entry] group"_s.arg(desktopFile);
                }
                continue;
            }
            QFile old(path);
            if (old.open(QIODevice::ReadOnly) && QString::fromUtf8(old.readAll()) == text) {
                continue; // what is there is what this style wants
            }
            QSaveFile file(path);
            if (!file.open(QIODevice::WriteOnly)) {
                if (messages) {
                    *messages << u"%1: could not be written"_s.arg(path);
                }
                continue;
            }
            file.write(text.toUtf8());
            if (!file.commit()) {
                if (messages) {
                    *messages << u"%1: could not be written"_s.arg(path);
                }
                continue;
            }
            changed = true;
        }
    }

    // Ours from the previous style: its programs are not in this style's list,
    // so their names and pictures must not stay behind.
    const auto files = QDir(dir).entryInfoList({u"*.desktop"_s}, QDir::Files);
    for (const QFileInfo &info : files) {
        QFile file(info.filePath());
        if (!file.open(QIODevice::ReadOnly)) {
            continue;
        }
        const QString text = QString::fromUtf8(file.readAll());
        if (!isOurs(text) || wanted.contains(appOf(text))) {
            continue;
        }
        file.close();
        if (QFile::remove(info.filePath())) {
            changed = true;
        } else if (messages) {
            *messages << u"%1: could not be removed"_s.arg(info.filePath());
        }
    }
    return changed;
}

} // namespace Pingwin
