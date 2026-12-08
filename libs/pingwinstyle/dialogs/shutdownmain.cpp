// SPDX-License-Identifier: LGPL-2.1-or-later

// pingwin-shutdown: Windows' shutdown window (T15, DLG-SHUT-001). Opened by
// Alt+F4 on the empty desktop; the KWin script asks for the D-Bus name of the
// program, which starts it when it is not running.

#include <QApplication>
#include <QDBusConnection>
#include <QDBusMessage>

#include <KLocalizedString>

using namespace Qt::StringLiterals;

#include "shutdowndialog.h"

int main(int argc, char **argv)
{
    QApplication app(argc, argv);
    QCoreApplication::setApplicationName(u"pingwin-shutdown"_s);
    QGuiApplication::setDesktopFileName(u"pingwin-shutdown"_s);
    KLocalizedString::setApplicationDomain("pingwin-shutdown");

    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.registerService(u"org.pingwin.Shutdown"_s)) {
        QDBusMessage call = QDBusMessage::createMethodCall(u"org.pingwin.Shutdown"_s, u"/Shutdown"_s,
                                                           u"org.pingwin.Shutdown"_s, u"show"_s);
        bus.call(call);
        return 0;
    }

    ShutdownDialog dialog;
    ShutdownAdaptor adaptor(&dialog);
    bus.registerObject(u"/Shutdown"_s, &dialog);
    dialog.showDialog();
    return app.exec();
}
