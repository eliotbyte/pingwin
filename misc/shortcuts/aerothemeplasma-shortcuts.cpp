/*
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Windows' application shortcuts, owned by us because kglobalaccel only
// reads the [services] group of kglobalshortcutsrc when it starts: a style
// applied in a running session cannot make it grab those. A client's
// shortcuts are grabbed at any time, so this small autostarted process keeps
// Win+E, Ctrl+Shift+Esc and Win+R alive, and it hands Alt+F4 to our KWin
// script (which closes a window or, on the desktop, opens the shutdown
// window - T15). See AGENTS.md, "Keyboard shortcuts".

#include <QAction>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QGuiApplication>
#include <QLockFile>
#include <QStandardPaths>

#include <KGlobalAccel>
#include <KIO/ApplicationLauncherJob>
#include <KService>

using namespace Qt::StringLiterals;

namespace
{
const QStringList kWindowCloseAction{u"kwin"_s, u"Window Close"_s, u"Close Window"_s, QString()};
// Plasma 6.8 gives Spectacle's "record a region" Meta+R by default, the key
// Win+R needs (it keeps Meta+Shift+R). The entry in styles/*.json does the
// same for the next login; this is for the session that is already running.
const QStringList kSpectacleRecordAction{u"org.kde.spectacle.desktop"_s, u"RecordRegion"_s,
                                         u"Spectacle"_s, u""_s};
// Windows' window menu (KEY-037): Alt+Space opens it and KWin's Alt+F3 goes.
// The entry in styles/*.json does the same for the next login; here for the
// session that is already running, because KGlobalAccel reads [kwin] only at
// its start (it lives inside kwin_wayland on Plasma 6.8).
const QStringList kWindowMenuAction{u"kwin"_s, u"Window Operations Menu"_s, u"Меню окна"_s, u""_s};

QList<int> shortcutOf(const QStringList &actionId)
{
    QDBusMessage call = QDBusMessage::createMethodCall(u"org.kde.kglobalaccel"_s, u"/kglobalaccel"_s,
                                                       u"org.kde.KGlobalAccel"_s, u"shortcut"_s);
    call.setArguments({actionId});
    const QDBusMessage reply = QDBusConnection::sessionBus().call(call);
    if (reply.type() != QDBusMessage::ReplyMessage) {
        return {};
    }
    return qdbus_cast<QList<int>>(reply.arguments().value(0));
}

bool kwinScriptLoaded(const QString &name)
{
    QDBusMessage call = QDBusMessage::createMethodCall(u"org.kde.KWin"_s, u"/Scripting"_s,
                                                       u"org.kde.kwin.Scripting"_s, u"isScriptLoaded"_s);
    call.setArguments({name});
    const QDBusMessage reply = QDBusConnection::sessionBus().call(call);
    return reply.type() == QDBusMessage::ReplyMessage && reply.arguments().value(0).toBool();
}

// Frees one key of another program's action, keeping the rest of its keys.
void freeKey(const QStringList &actionId, int key)
{
    const QList<int> keys = shortcutOf(actionId);
    if (!keys.contains(key)) {
        return;
    }
    QList<int> remaining = keys;
    remaining.removeAll(key);
    QDBusMessage call = QDBusMessage::createMethodCall(u"org.kde.kglobalaccel"_s, u"/kglobalaccel"_s,
                                                       u"org.kde.KGlobalAccel"_s, u"setForeignShortcut"_s);
    call.setArguments({actionId, QVariant::fromValue(remaining)});
    if (QDBusConnection::sessionBus().call(call).type() != QDBusMessage::ReplyMessage) {
        qWarning() << "could not free a key of" << actionId.value(0) << actionId.value(1);
    }
}

// Alt+F4 on the desktop (T15, KEY-036). KWin's "Window Close" action owns the
// key, so KGlobalAccel can give it to nobody else; this moves that action to
// Meta+Alt+F4 (still a way to close a window if our script is missing) and
// loads the KWin script that closes the active window or, on the empty
// desktop, opens the shutdown window.
void installAltF4()
{
    const auto altF4 = int(Qt::ALT | Qt::Key_F4);
    if (shortcutOf(kWindowCloseAction).contains(altF4)) {
        QDBusMessage call = QDBusMessage::createMethodCall(u"org.kde.kglobalaccel"_s, u"/kglobalaccel"_s,
                                                           u"org.kde.KGlobalAccel"_s, u"setForeignShortcut"_s);
        call.setArguments({kWindowCloseAction,
                           QVariant::fromValue(QList<int>{int(Qt::META | Qt::ALT | Qt::Key_F4)})});
        if (QDBusConnection::sessionBus().call(call).type() != QDBusMessage::ReplyMessage) {
            qWarning() << "could not move Window Close off Alt+F4";
        }
    }

    const QString script = QStandardPaths::locate(QStandardPaths::GenericDataLocation,
                                                  u"aeroshell/kwin/aeroshell-alt-f4.js"_s);
    if (script.isEmpty()) {
        qWarning() << "aeroshell-alt-f4.js not found, Alt+F4 does not open the shutdown window";
        return;
    }
    const QString name = u"aeroshell-alt-f4"_s;
    // An apply starts this program again: replace the script it loaded before.
    if (kwinScriptLoaded(name)) {
        QDBusMessage unload = QDBusMessage::createMethodCall(u"org.kde.KWin"_s, u"/Scripting"_s,
                                                             u"org.kde.kwin.Scripting"_s, u"unloadScript"_s);
        unload.setArguments({name});
        QDBusConnection::sessionBus().call(unload);
    }
    QDBusMessage load = QDBusMessage::createMethodCall(u"org.kde.KWin"_s, u"/Scripting"_s,
                                                       u"org.kde.kwin.Scripting"_s, u"loadScript"_s);
    load.setArguments({script, name});
    if (QDBusConnection::sessionBus().call(load).type() != QDBusMessage::ReplyMessage) {
        qWarning() << "could not load the Alt+F4 script";
        return;
    }
    QDBusMessage start = QDBusMessage::createMethodCall(u"org.kde.KWin"_s, u"/Scripting"_s,
                                                        u"org.kde.kwin.Scripting"_s, u"start"_s);
    QDBusConnection::sessionBus().call(start);
    // KWin's own action now shows it under Meta+Alt+F4 whatever this returns.
    if (!kwinScriptLoaded(name)) {
        qWarning() << "the Alt+F4 script did not stay loaded";
    }
}

// Alt+Space is held by two things Windows does not have it on: KRunner's
// "_launch" (its second key; Alt+F2 stays its own) and klipper's clipboard
// menu at the pointer. Windows opens the window menu with it, so the key is
// taken from them and given to KWin's "Window Operations Menu". Alt+F3, which
// KWin had by default, is replaced as on Windows.
void installWindowMenu()
{
    const QKeySequence altSpace(Qt::ALT | Qt::Key_Space);
    const int altSpaceKey = int(Qt::ALT | Qt::Key_Space);
    const QList<KGlobalShortcutInfo> holders = KGlobalAccel::globalShortcutsByKey(altSpace);
    for (const KGlobalShortcutInfo &info : holders) {
        if (info.componentUniqueName() == u"kwin"_s && info.uniqueName() == kWindowMenuAction.at(1)) {
            continue;
        }
        QList<int> keys;
        for (const QKeySequence &key : info.keys()) {
            if (key != altSpace) {
                keys << key[0].toCombined();
            }
        }
        const QStringList id{info.componentUniqueName(), info.uniqueName(),
                             info.friendlyName(), info.componentFriendlyName()};
        QDBusMessage call = QDBusMessage::createMethodCall(u"org.kde.kglobalaccel"_s, u"/kglobalaccel"_s,
                                                           u"org.kde.KGlobalAccel"_s, u"setForeignShortcut"_s);
        call.setArguments({id, QVariant::fromValue(keys)});
        if (QDBusConnection::sessionBus().call(call).type() != QDBusMessage::ReplyMessage) {
            qWarning() << "could not take Alt+Space from" << info.componentUniqueName() << info.uniqueName();
        }
    }

    if (shortcutOf(kWindowMenuAction).contains(altSpaceKey)) {
        return;
    }
    QDBusMessage call = QDBusMessage::createMethodCall(u"org.kde.kglobalaccel"_s, u"/kglobalaccel"_s,
                                                       u"org.kde.KGlobalAccel"_s, u"setForeignShortcut"_s);
    call.setArguments({kWindowMenuAction, QVariant::fromValue(QList<int>{altSpaceKey})});
    if (QDBusConnection::sessionBus().call(call).type() != QDBusMessage::ReplyMessage) {
        qWarning() << "could not give Alt+Space to the window menu";
    }
}

QAction *addShortcut(QObject *parent, const QString &name, const QString &text,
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
    return action;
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

    // Before the lock: a style applied in a running session starts this again
    // and exits at the lock, but Alt+Space must still reach the window menu
    // there. Setting it twice does nothing the second time.
    installWindowMenu();

    // One copy per session: applying a style starts it again, and the second
    // start must leave the first one's shortcuts alone.
    QLockFile lock(QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation)
                   + u"/aerothemeplasma-shortcuts.lock"_s);
    if (!lock.tryLock(100)) {
        return 0;
    }

    // Names per the Russian Windows wording (glossary.md): File Explorer ->
    // Проводник, Task Manager -> Диспетчер задач, Run -> Выполнить.
    addShortcut(&app, u"open-file-manager"_s, u"Проводник"_s,
                QKeySequence(Qt::META | Qt::Key_E), u"org.kde.dolphin.desktop"_s);
    addShortcut(&app, u"open-task-manager"_s, u"Диспетчер задач"_s,
                QKeySequence(Qt::CTRL | Qt::SHIFT | Qt::Key_Escape), u"org.kde.plasma-systemmonitor.desktop"_s);
    QAction *runAction = addShortcut(&app, u"open-run-dialog"_s, u"Выполнить"_s,
                                     QKeySequence(Qt::META | Qt::Key_R), u"aeroshell-run.desktop"_s);

    // Win+R: Spectacle holds Meta+R until it is asked to let go.
    freeKey(kSpectacleRecordAction, int(Qt::META | Qt::Key_R));
    // Our own action was registered above while the key was still taken.
    KGlobalAccel::setGlobalShortcut(runAction, QKeySequence(Qt::META | Qt::Key_R));

    installAltF4();

    return app.exec();
}
