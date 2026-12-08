// SPDX-License-Identifier: LGPL-2.1-or-later

// pingwin-run: Windows' "Run" window (T15, KEY-007, DLG-RUN-001). Started
// by Win+R (pingwin-shortcuts); a second start raises the open window.

#include <QApplication>
#include <QDBusConnection>
#include <QDBusMessage>

#include <KLocalizedString>

using namespace Qt::StringLiterals;

#include "rundialog.h"

int main(int argc, char **argv)
{
    QApplication app(argc, argv);
    QCoreApplication::setApplicationName(u"pingwin-run"_s);
    QGuiApplication::setDesktopFileName(u"pingwin-run"_s);
    KLocalizedString::setApplicationDomain("pingwin-run");

    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.registerService(u"org.pingwin.Run"_s)) {
        // One window, as Windows has: ask the running one to come up.
        QDBusMessage call = QDBusMessage::createMethodCall(u"org.pingwin.Run"_s, u"/Run"_s,
                                                           u"org.pingwin.Run"_s, u"show"_s);
        bus.call(call);
        return 0;
    }

    RunDialog dialog;
    RunAdaptor adaptor(&dialog);
    bus.registerObject(u"/Run"_s, &dialog);
    dialog.showDialog();
    return app.exec();
}
