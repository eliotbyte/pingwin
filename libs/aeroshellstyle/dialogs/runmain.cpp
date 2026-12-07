// SPDX-License-Identifier: LGPL-2.1-or-later

// aeroshell-run: Windows' "Run" window (T15, KEY-007, DLG-RUN-001). Started
// by Win+R (aerothemeplasma-shortcuts); a second start raises the open window.

#include <QApplication>
#include <QDBusConnection>
#include <QDBusMessage>

#include <KLocalizedString>

using namespace Qt::StringLiterals;

#include "rundialog.h"

int main(int argc, char **argv)
{
    QApplication app(argc, argv);
    QCoreApplication::setApplicationName(u"aeroshell-run"_s);
    QGuiApplication::setDesktopFileName(u"aeroshell-run"_s);
    KLocalizedString::setApplicationDomain("aeroshell-run");

    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.registerService(u"org.aeroshell.Run"_s)) {
        // One window, as Windows has: ask the running one to come up.
        QDBusMessage call = QDBusMessage::createMethodCall(u"org.aeroshell.Run"_s, u"/Run"_s,
                                                           u"org.aeroshell.Run"_s, u"show"_s);
        bus.call(call);
        return 0;
    }

    RunDialog dialog;
    RunAdaptor adaptor(&dialog);
    bus.registerObject(u"/Run"_s, &dialog);
    dialog.showDialog();
    return app.exec();
}
