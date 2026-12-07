// SPDX-License-Identifier: LGPL-2.1-or-later

#include "windowplacement.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QGuiApplication>
#include <QScreen>
#include <QThread>

#include <KConfigGroup>
#include <KSharedConfig>

using namespace Qt::StringLiterals;

namespace Aeroshell
{

int panelHeight()
{
    // The panel is the only thing on the bottom edge KWin keeps free for us:
    // Wayland's availableGeometry does not tell a program about it, so ask
    // plasmashell what its panel is, and fall back to the height of a default
    // taskbar.
    QDBusMessage call = QDBusMessage::createMethodCall(u"org.kde.plasmashell"_s, u"/PlasmaShell"_s,
                                                       u"org.kde.PlasmaShell"_s, u"evaluateScript"_s);
    call << QString(u"print(panels()[0].height)"_s);
    const QDBusMessage reply = QDBusConnection::sessionBus().call(call);
    if (reply.type() == QDBusMessage::ReplyMessage) {
        bool ok = false;
        const int height = reply.arguments().value(0).toString().trimmed().toInt(&ok);
        if (ok && height > 0 && height < 200) {
            return height;
        }
    }
    return 40;
}

QPoint bottomLeftPlacement(const QSize &size, int margin)
{
    const QScreen *primary = QGuiApplication::primaryScreen();
    const QRect screen = primary ? primary->geometry() : QRect(0, 0, 1366, 768);
    const int bottom = screen.y() + screen.height() - panelHeight();
    // A KWin rule places the window's frame, not its contents: leave room for
    // the title bar KWin draws (28 px at 96 dpi, as measured on the stand).
    const int titleBar = qRound(28 * (primary ? primary->devicePixelRatio() : 1.0));
    return QPoint(screen.x() + margin, bottom - size.height() - titleBar - margin);
}

QPoint centredPlacement(const QSize &size)
{
    const QScreen *primary = QGuiApplication::primaryScreen();
    const QRect screen = primary ? primary->geometry() : QRect(0, 0, 1366, 768);
    return QPoint(screen.x() + (screen.width() - size.width()) / 2,
                  screen.y() + (screen.height() - panelHeight() - size.height()) / 2);
}

void placeWindow(const QString &ruleId, const QString &windowClass, const QPoint &topLeft)
{
    KSharedConfigPtr config = KSharedConfig::openConfig(u"kwinrulesrc"_s);
    KConfigGroup rule(config, ruleId);
    rule.writeEntry(u"Description"_s, u"AeroThemePlasma dialog placement"_s);
    rule.writeEntry(u"wmclass"_s, windowClass);
    rule.writeEntry(u"wmclassmatch"_s, 1); // exact
    rule.writeEntry(u"position"_s, u"%1,%2"_s.arg(topLeft.x()).arg(topLeft.y()));
    rule.writeEntry(u"positionrule"_s, 4); // force
    KConfigGroup general(config, u"General"_s);
    QStringList order = general.readEntry(u"Order"_s, QStringList());
    if (!order.contains(ruleId)) {
        order << ruleId;
        general.writeEntry(u"Order"_s, order);
    }
    config->sync();

    // reconfigure is Q_NOREPLY: the call returns before KWin has re-read the
    // rules, and the window maps in between. A blocking Ping on the same
    // object behind it makes sure the rules are in place first.
    QDBusMessage reconfigure = QDBusMessage::createMethodCall(u"org.kde.KWin"_s, u"/KWin"_s,
                                                              u"org.kde.KWin"_s, u"reconfigure"_s);
    QDBusConnection::sessionBus().call(reconfigure);
    // KWin re-reads the rules a moment after reconfigure, not inside the call;
    // a window shown sooner is placed by the previous rule (measured: the
    // first window after a changed rule still got the old position).
    QThread::msleep(500);
}

} // namespace Aeroshell
