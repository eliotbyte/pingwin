// SPDX-License-Identifier: LGPL-2.1-or-later

// aeroshell-colour: the window "Colour" - Windows' own colour window in each
// style (T32, COL-007). XP's display properties on "Appearance", 7's "Window
// Color and Appearance", 10's and 11's "Personalization > Colors" page. It
// writes the person's choice through the same path as "aeroshell-style colour"
// (aeroshellrc [Colour]), and the shell recolours at once (COL-004).
//
// Opened from the desktop menu's "Personalize" / "Properties" (T06) and from
// the settings' "Personalization > Colours" (the same window).

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QStandardPaths>
#include <QUrl>

#include <KLocalizedContext>
#include <KLocalizedString>

#include "colourwindow.h"

using namespace Qt::StringLiterals;

int main(int argc, char **argv)
{
    QGuiApplication app(argc, argv);
    QCoreApplication::setApplicationName(u"aeroshell-colour"_s);
    KLocalizedString::setApplicationDomain("aeroshell-colour");

    if (qEnvironmentVariableIsEmpty("QT_QUICK_CONTROLS_STYLE")) {
        QQuickStyle::setStyle(u"org.kde.desktop"_s);
    }

    ColourWindow colours;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextObject(new KLocalizedContext(&engine));
    engine.rootContext()->setContextProperty(u"Colour"_s, &colours);

    const QString qml = QStandardPaths::locate(QStandardPaths::GenericDataLocation, u"aeroshell/colourwindow/ColourWindow.qml"_s);
    if (qml.isEmpty()) {
        return 1;
    }
    engine.load(QUrl::fromLocalFile(qml));
    if (engine.rootObjects().isEmpty()) {
        return 1;
    }
    return app.exec();
}
