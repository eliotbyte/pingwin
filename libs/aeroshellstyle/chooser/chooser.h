// SPDX-License-Identifier: LGPL-2.1-or-later

#pragma once

#include <QObject>
#include <QVariantList>

#include <memory>

#include "stylecatalog.h"

class QProcess;

/**
 * The style choice of the window shown at the first login (T26, STY-024):
 * the four card of the styles, the dark switch and the way to apply one.
 *
 * The window itself is StyleChooser.qml; the style is applied by running
 * "aeroshell-style apply", the same program the personalisation uses, so
 * there is one place that knows how a style is applied.
 */
class Chooser : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList families READ families CONSTANT)
    Q_PROPERTY(QString family READ family NOTIFY selectionChanged)
    Q_PROPERTY(QString variant READ variant NOTIFY selectionChanged)
    Q_PROPERTY(bool dark READ dark NOTIFY selectionChanged)
    Q_PROPERTY(bool darkAvailable READ darkAvailable NOTIFY selectionChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)

public:
    explicit Chooser(QObject *parent = nullptr);
    ~Chooser() override;

    QVariantList families() const;
    QString family() const;
    QString variant() const;
    bool dark() const;
    bool darkAvailable() const;
    bool busy() const;

    /// Selects one of the four cards; a style without a dark package stays light.
    Q_INVOKABLE void select(const QString &family);
    /// Sets the dark switch of the selected style, if that style has a dark mode.
    Q_INVOKABLE void setDark(bool dark);
    /// Applies the selected style; the window is closed when it is done.
    Q_INVOKABLE void apply();
    /// Closes the window and remembers that the choice was offered (Esc: stay on 10).
    Q_INVOKABLE void closeAndRemember();

Q_SIGNALS:
    void selectionChanged();
    void busyChanged();
    void applied(bool ok, const QString &message);
    void finished();

private:
    void remember();
    void setBusy(bool busy);

    std::unique_ptr<Aeroshell::StyleCatalog> m_catalog;
    QString m_family;
    QString m_variant;
    bool m_dark = false;
    bool m_busy = false;
    QProcess *m_process = nullptr;
};
