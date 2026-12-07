/*
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Windows' two application shortcuts, owned by us because kglobalaccel only
// reads the [services] group of kglobalshortcutsrc when it starts: a style
// applied in a running session cannot make it grab those. A client's
// shortcuts are grabbed at any time, so this small autostarted process keeps
// Win+E and Ctrl+Shift+Esc alive. See AGENTS.md, "Keyboard shortcuts".

#include <QAction>
#include <QGuiApplication>
#include <QLockFile>
#include <QProcess>
#include <QStandardPaths>

#include <KGlobalAccel>

using namespace Qt::StringLiterals;

namespace
{
void addShortcut(QObject *parent, const QString &name, const QString &text,
                 const QKeySequence &key, const QString &program)
{
    auto *action = new QAction(text, parent);
    action->setObjectName(name);
    QObject::connect(action, &QAction::triggered, action, [program] {
        if (!QProcess::startDetached(program, {})) {
            qWarning() << "cannot start" << program;
        }
    });
    // A key held by something else is refused; the entry stays in
    // kglobalshortcutsrc under our component, so System Settings shows it.
    if (!KGlobalAccel::setGlobalShortcut(action, key)) {
        qWarning() << "shortcut" << key.toString() << "is taken," << program << "not bound";
    }
}
} // namespace

int main(int argc, char **argv)
{
    // Nothing here needs a screen, but KGlobalAccel wants a QGuiApplication;
    // a start over ssh (the applier) has no display, so take the offscreen one.
    if (qEnvironmentVariableIsEmpty("WAYLAND_DISPLAY") && qEnvironmentVariableIsEmpty("DISPLAY")) {
        qputenv("QT_QPA_PLATFORM", "offscreen");
    }

    QGuiApplication app(argc, argv);
    app.setApplicationName(u"aerothemeplasma-shortcuts"_s);
    app.setApplicationDisplayName(u"AeroThemePlasma"_s);

    // One copy per session: applying a style starts it again, and the second
    // start must leave the first one's shortcuts alone.
    QLockFile lock(QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation)
                   + u"/aerothemeplasma-shortcuts.lock"_s);
    if (!lock.tryLock(100)) {
        return 0;
    }

    // Names per the Russian Windows wording (glossary.md): File Explorer ->
    // Проводник, Task Manager -> Диспетчер задач.
    addShortcut(&app, u"open-file-manager"_s, u"Проводник"_s,
                QKeySequence(Qt::META | Qt::Key_E), u"dolphin"_s);
    addShortcut(&app, u"open-task-manager"_s, u"Диспетчер задач"_s,
                QKeySequence(Qt::CTRL | Qt::SHIFT | Qt::Key_Escape), u"plasma-systemmonitor"_s);

    return app.exec();
}
