// SPDX-License-Identifier: LGPL-2.1-or-later

#include "chooser.h"

#include <QProcess>
#include <QStandardPaths>

#include <KConfig>
#include <KConfigGroup>
#include <KLocalizedString>

#include "style.h"
#include "stylecatalog.h"

using namespace Aeroshell;
using namespace Qt::StringLiterals;

namespace
{
// The cards go in the order Windows grew them, not alphabetically.
const QStringList cardOrder = {u"xp"_s, u"7"_s, u"10"_s, u"11"_s};

bool hasDarkPackage(const QString &family, const QString &variant)
{
    return !lookupInstalledPackage(packageIdFor(family, variant, u"dark"_s)).isEmpty();
}
} // namespace

Chooser::Chooser(QObject *parent)
    : QObject(parent)
    , m_catalog(std::make_unique<StyleCatalog>())
{
    m_catalog->loadInstalled();

    // Preselect the style in use; a system that already chose one keeps it.
    const StyleInfo current = Style::self()->info();
    QStringList families = m_catalog->families();
    if (!families.contains(current.family)) {
        families = cardOrder;
    }
    const bool known = families.contains(current.family);
    const QString family = known ? current.family : (families.contains(u"10"_s) ? u"10"_s : families.value(0));
    const QString variant = known && m_catalog->variants(family).contains(current.variant)
        ? current.variant
        : m_catalog->variants(family).value(0);
    m_family = family;
    m_variant = variant.isEmpty() ? u"default"_s : variant;
    m_dark = current.mode == u"dark"_s && hasDarkPackage(m_family, m_variant);
}

Chooser::~Chooser() = default;

QVariantList Chooser::families() const
{
    QVariantList rows;
    for (const QString &family : cardOrder) {
        if (!m_catalog->families().contains(family)) {
            continue;
        }
        const QString variant = m_catalog->variants(family).value(0);
        rows.append(QVariantMap{
            {u"family"_s, family},
            {u"variant"_s, variant},
            {u"name"_s, m_catalog->familyName(family)},
            {u"preview"_s, u"previews/%1.png"_s.arg(family)},
            {u"hasDark"_s, hasDarkPackage(family, variant)},
        });
    }
    return rows;
}

QString Chooser::family() const
{
    return m_family;
}

QString Chooser::variant() const
{
    return m_variant;
}

bool Chooser::dark() const
{
    return m_dark;
}

bool Chooser::darkAvailable() const
{
    return hasDarkPackage(m_family, m_variant);
}

bool Chooser::busy() const
{
    return m_busy;
}

void Chooser::select(const QString &family)
{
    if (m_busy || family == m_family || !m_catalog->families().contains(family)) {
        return;
    }
    m_family = family;
    m_variant = m_catalog->variants(family).value(0);
    if (!darkAvailable()) {
        m_dark = false;
    }
    Q_EMIT selectionChanged();
}

void Chooser::setDark(bool dark)
{
    if (m_busy || dark == m_dark || (dark && !darkAvailable())) {
        return;
    }
    m_dark = dark;
    Q_EMIT selectionChanged();
}

void Chooser::apply()
{
    if (m_busy) {
        return;
    }
    const QString program = QStandardPaths::findExecutable(u"aeroshell-style"_s);
    if (program.isEmpty()) {
        Q_EMIT applied(false, i18n("Cannot find the style program “aeroshell-style”."));
        return;
    }
    setBusy(true);
    m_process = new QProcess(this);
    m_process->setProgram(program);
    m_process->setArguments({u"apply"_s,
                             u"--family"_s,
                             m_family,
                             u"--variant"_s,
                             m_variant,
                             u"--mode"_s,
                             m_dark ? u"dark"_s : u"light"_s});
    connect(m_process, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            setBusy(false);
            Q_EMIT applied(false, i18n("Cannot start applying the style."));
        }
    });
    connect(m_process, qOverload<int, QProcess::ExitStatus>(&QProcess::finished), this,
            [this](int code, QProcess::ExitStatus status) {
                const QString output = QString::fromLocal8Bit(m_process->readAllStandardError()).trimmed();
                setBusy(false);
                if (status == QProcess::NormalExit && code == 0) {
                    remember();
                    Q_EMIT applied(true, QString());
                    Q_EMIT finished();
                    return;
                }
                Q_EMIT applied(false,
                               output.isEmpty() ? i18n("The style could not be applied.") : output);
            });
    m_process->start();
}

void Chooser::closeAndRemember()
{
    remember();
    Q_EMIT finished();
}

void Chooser::remember()
{
    // One window, once: the next login does not ask again (QUIET-002).
    KConfig config(u"aeroshellrc"_s, KConfig::NoGlobals);
    KConfigGroup group(&config, u"Welcome"_s);
    group.writeEntry("StyleChosen", true, KConfig::Notify);
    config.sync();
}

void Chooser::setBusy(bool busy)
{
    if (m_busy == busy) {
        return;
    }
    m_busy = busy;
    Q_EMIT busyChanged();
}
