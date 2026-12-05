// SPDX-License-Identifier: LGPL-2.1-or-later

#pragma once

#include <QList>
#include <QObject>
#include <QPointer>

class QWidget;

namespace Aeroshell
{

/**
 * Windows shows the mnemonics of menus, buttons, check boxes and labels only
 * while the keyboard is used: pressing Alt underlines them in the window that
 * has the focus, and the underlines stay while a menu opened from the
 * keyboard is up.  A mouse click or Alt pressed and released on its own
 * hides them again.
 *
 * The style asks this on every SH_UnderlineShortcut.  The class is simpler
 * than Breeze's Mnemonics on purpose: Breeze switches the underline for the
 * whole application, here it is remembered per window, as Windows does it.
 */
class Mnemonics : public QObject
{
    Q_OBJECT

public:
    explicit Mnemonics(QObject *parent = nullptr);

    /// Whether the window the widget belongs to shows its mnemonics now.
    bool enabled(const QWidget *widget = nullptr) const;

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private:
    /// The window a widget belongs to; a menu, a combo's list or a tooltip is
    /// a window of its own and belongs to the window that opened it.
    static QWidget *logicalWindow(const QWidget *widget);
    static bool menuOpen();

    void mark(QWidget *window, bool on);
    void clear();
    void repaint();

    QList<QPointer<QWidget>> m_windows; // windows showing their mnemonics
    bool m_alt = false;                 // Alt is held down
};

} // namespace Aeroshell
