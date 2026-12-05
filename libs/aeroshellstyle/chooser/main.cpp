// SPDX-License-Identifier: LGPL-2.1-or-later

// aeroshell-style-welcome: the style choice shown once, at the first login of
// a new user (T26, STY-024). Proposed style: Windows 10. Closing the window
// keeps it; "Далее" applies the selected one through "aeroshell-style apply".

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QStandardPaths>
#include <QUrl>

#include <KConfig>
#include <KConfigGroup>
#include <KLocalizedContext>
#include <KLocalizedString>

#include "chooser.h"

using namespace Qt::StringLiterals;

int main(int argc, char **argv)
{
    QGuiApplication app(argc, argv);
    QCoreApplication::setApplicationName(u"aeroshell-style-welcome"_s);
    KLocalizedString::setApplicationDomain("aeroshell-style-welcome");

    // Shown once (QUIET-002): the key is written when the window is closed.
    KConfig config(u"aeroshellrc"_s, KConfig::NoGlobals);
    if (KConfigGroup(&config, u"Welcome"_s).readEntry("StyleChosen", false)) {
        return 0;
    }

    if (qEnvironmentVariableIsEmpty("QT_QUICK_CONTROLS_STYLE")) {
        QQuickStyle::setStyle(u"org.kde.desktop"_s);
    }

    Chooser chooser;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextObject(new KLocalizedContext(&engine));
    engine.rootContext()->setContextProperty(u"Chooser"_s, &chooser);
    QObject::connect(&chooser, &Chooser::finished, &app, &QCoreApplication::quit);

    const QString qml = QStandardPaths::locate(QStandardPaths::GenericDataLocation, u"aeroshell/chooser/StyleChooser.qml"_s);
    if (qml.isEmpty()) {
        return 1;
    }
    engine.load(QUrl::fromLocalFile(qml));
    if (engine.rootObjects().isEmpty()) {
        return 1;
    }
    return app.exec();
}
