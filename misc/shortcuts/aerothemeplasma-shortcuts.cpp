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
#include <QStandardPaths>

#include <KGlobalAccel>
#include <KIO/ApplicationLauncherJob>
#include <KService>

using namespace Qt::StringLiterals;

namespace
{
void addShortcut(QObject *parent, const QString &name, const QString &text,
                 const QKeySequence &key, const QString &serviceId)
{
    auto *action = new QAction(text, parent);
    action->setObjectName(name);
    QObject::connect(action, &QAction::triggered, action, [name, serviceId] {
        // The desktop file, not the program name: KIO gives the app its own
        // environment and startup notification, as the shell does. A program
        // started bare from QProcess exited at once (plasma-systemmonitor).
        KService::Ptr service = KService::serviceByStorageId(serviceId);
        if (!service) {
            qWarning() << "no desktop file" << serviceId << "for" << name;
            return;
        }
        auto *job = new KIO::ApplicationLauncherJob(service);
        job->setAutoDelete(true);
        qInfo() << "launching" << serviceId;
        QObject::connect(job, &KJob::result, job, [serviceId](KJob *job) {
            if (job->error()) {
                qWarning() << "launching" << serviceId << "failed:" << job->errorString();
            }
        });
        job->start();
    });
    // A key held by something else is refused; the entry stays in
    // kglobalshortcutsrc under our component, so System Settings shows it.
    if (!KGlobalAccel::setGlobalShortcut(action, key)) {
        qWarning() << "shortcut" << key.toString() << "is taken," << serviceId << "not bound";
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
    // Something in KIO's launcher job takes and drops a Qt quit lock; with
    // the lock enabled the process quits after the first launch and both
    // shortcuts die with it.
    QCoreApplication::setQuitLockEnabled(false);
    app.setQuitOnLastWindowClosed(false);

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
                QKeySequence(Qt::META | Qt::Key_E), u"org.kde.dolphin.desktop"_s);
    addShortcut(&app, u"open-task-manager"_s, u"Диспетчер задач"_s,
                QKeySequence(Qt::CTRL | Qt::SHIFT | Qt::Key_Escape), u"org.kde.plasma-systemmonitor.desktop"_s);

    return app.exec();
}
