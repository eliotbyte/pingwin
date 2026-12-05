// SPDX-License-Identifier: LGPL-2.1-or-later

#include "mnemonics.h"

#include <QApplication>
#include <QKeyEvent>
#include <QTimer>
#include <QWidget>

namespace Aeroshell
{

namespace
{
// The style plugin is loaded by plasmashell too, a QGuiApplication: there is
// no QWidget to redraw and no popup to watch then.
bool widgetsApp()
{
    return qobject_cast<QApplication *>(QCoreApplication::instance()) != nullptr;
}
} // namespace

Mnemonics::Mnemonics(QObject *parent)
    : QObject(parent)
{
    if (QCoreApplication *app = QCoreApplication::instance(); app && widgetsApp()) {
        app->installEventFilter(this);
    }
}

QWidget *Mnemonics::logicalWindow(const QWidget *widget)
{
    const QWidget *cursor = widget;
    for (int depth = 0; cursor && depth < 16; ++depth) {
        QWidget *window = cursor->window();
        if (!window) {
            return const_cast<QWidget *>(cursor);
        }
        const Qt::WindowType type = window->windowType();
        if (type != Qt::Popup && type != Qt::ToolTip) {
            return window;
        }
        // A menu, a combo box's list and a tooltip are windows of their own:
        // their mnemonics belong to the window that put them up.
        QWidget *owner = window->parentWidget();
        if (!owner || owner == window) {
            return window;
        }
        cursor = owner;
    }
    return const_cast<QWidget *>(cursor);
}

bool Mnemonics::menuOpen()
{
    if (!widgetsApp()) {
        return false;
    }
    const QWidget *popup = QApplication::activePopupWidget();
    return popup && popup->isVisible();
}

bool Mnemonics::enabled(const QWidget *widget) const
{
    if (m_windows.isEmpty()) {
        return false;
    }
    QWidget *window = widget ? logicalWindow(widget) : nullptr;
    if (!window) {
        return false;
    }
    for (const QPointer<QWidget> &shown : m_windows) {
        if (shown == window) {
            return true;
        }
    }
    return false;
}

void Mnemonics::mark(QWidget *window, bool on)
{
    if (!window) {
        return;
    }
    m_windows.removeAll(QPointer<QWidget>()); // windows destroyed since
    const QPointer<QWidget> ref(window);
    const bool shown = m_windows.contains(ref);
    if (shown == on) {
        return;
    }
    if (on) {
        m_windows.append(ref);
    } else {
        m_windows.removeAll(ref);
    }
    repaint();
}

void Mnemonics::clear()
{
    m_windows.removeAll(QPointer<QWidget>());
    if (m_windows.isEmpty()) {
        return;
    }
    m_windows.clear();
    repaint();
}

void Mnemonics::repaint()
{
    if (!widgetsApp()) {
        return;
    }
    // Menus and other popups are top-level widgets too, so this covers them.
    const auto widgets = qApp->topLevelWidgets();
    for (QWidget *widget : widgets) {
        widget->update();
    }
}

bool Mnemonics::eventFilter(QObject *watched, QEvent *event)
{
    auto *widget = qobject_cast<QWidget *>(watched);
    switch (event->type()) {
    case QEvent::KeyPress: {
        const auto *key = static_cast<QKeyEvent *>(event);
        if (key->key() == Qt::Key_Alt && !key->isAutoRepeat()) {
            m_alt = true;
            mark(logicalWindow(widget), true);
        } else if ((key->key() == Qt::Key_F10 || key->key() == Qt::Key_Menu) && !key->isAutoRepeat()) {
            // F10, the menu key and Shift+F10 reach the menu bar and the
            // context menu the way Alt does: the keyboard is in use.
            mark(logicalWindow(widget), true);
        }
        break;
    }
    case QEvent::KeyRelease: {
        const auto *key = static_cast<QKeyEvent *>(event);
        if (key->key() != Qt::Key_Alt || key->isAutoRepeat()) {
            break;
        }
        m_alt = false;
        // Alt+letter or Alt alone with a menu bar opened a menu; its
        // underlines stay while it is up.
        if (!menuOpen()) {
            clear();
        }
        break;
    }
    case QEvent::MouseButtonPress:
        // The mouse is in use again: Windows drops the underlines at once,
        // even if Alt is still held down.
        clear();
        break;
    case QEvent::Hide:
    case QEvent::Close:
        // A submenu hides as the next one shows, so look at the popups once
        // this one's event round is over.
        if (widget && widget->windowType() == Qt::Popup) {
            QTimer::singleShot(0, this, [this] {
                if (!m_alt && !menuOpen()) {
                    clear();
                }
            });
        }
        break;
    case QEvent::ApplicationStateChange:
        m_alt = false;
        clear();
        break;
    default:
        break;
    }
    return false;
}

} // namespace Aeroshell
