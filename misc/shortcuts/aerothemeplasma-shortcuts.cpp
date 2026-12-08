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
//
// Since T53 it also holds the keys that belong to the shell rather than to a
// window: Win+Tab (Task View), Win+S, Win+T, Win+B, Win+X, Win+1…9 and
// Win+Pause. What needs a window does it itself; what needs the panel is sent
// to it as a D-Bus signal (org.aeroshell.Shortcuts), which Panel.qml watches
// and does in QML - the panel is the only thing that knows its buttons, its
// tray and its Start menu. The window keys (Win+M, Win+Home, Win+Up/Down,
// Win+Ctrl+D/F4) are a KWin script this program loads,
// aeroshell-windows-keys.js.

#include <QAction>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QGuiApplication>
#include <QLockFile>
#include <QProcess>
#include <QStandardPaths>
#include <QUrl>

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

// The panel's own part of Windows' keys (T53). The keys are held here, but
// what they do lives in QML: Win+S opens Start at its search, Win+1…9 pick a
// taskbar button, Win+T and Win+B put the keyboard on the task buttons and
// on the icons by the clock, Win+X opens the menu of system tools. Panel.qml
// watches this signal (org.kde.plasma.workspace.dbus SignalWatcher) and
// dispatches on the command's name.
class PanelCommands : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.aeroshell.Shortcuts")

public:
    void send(const QString &command, int index = 0)
    {
        Q_EMIT cmd(command, index);
    }

Q_SIGNALS:
    void cmd(const QString &command, int index);
};

// A key that Windows wants and Plasma had for something of its own: the other
// holder keeps its remaining keys, as with Alt+Space (installWindowMenu). The
// actions of our own KWin script (atp-*) are left alone: they are the ones
// that are about to get the key.
void takeKey(const QKeySequence &key)
{
    const int combined = key[0].toCombined();
    const QList<KGlobalShortcutInfo> holders = KGlobalAccel::globalShortcutsByKey(key);
    for (const KGlobalShortcutInfo &info : holders) {
        if (info.componentUniqueName() == u"aerothemeplasma-shortcuts"_s
            || info.uniqueName().startsWith(u"atp-"_s)) {
            continue;
        }
        QList<int> keys;
        for (const QKeySequence &other : info.keys()) {
            if (other[0].toCombined() != combined) {
                keys << other[0].toCombined();
            }
        }
        const QStringList id{info.componentUniqueName(), info.uniqueName(),
                             info.friendlyName(), info.componentFriendlyName()};
        QDBusMessage call = QDBusMessage::createMethodCall(u"org.kde.kglobalaccel"_s, u"/kglobalaccel"_s,
                                                           u"org.kde.KGlobalAccel"_s, u"setForeignShortcut"_s);
        call.setArguments({id, QVariant::fromValue(keys)});
        if (QDBusConnection::sessionBus().call(call).type() != QDBusMessage::ReplyMessage) {
            qWarning() << "could not take" << key.toString() << "from"
                       << info.componentUniqueName() << info.uniqueName();
        }
    }
}

// The actions of aeroshell-windows-keys.js (T53). KGlobalAccel keeps their
// names from the login before, and a fresh registration of the same name takes
// the *stored* key rather than the one the script asks for - and a previous
// session may have left it empty. Setting the key on those action ids first
// makes the script's registration land on the right one; without it Win+M and
// Win+Up did nothing from the second login on.
void primeWindowKeyActions()
{
    struct Action {
        const char *name;
        int key;
    };
    const Action actions[] = {
        {"atp-minimize-all", int(Qt::META | Qt::Key_M)},
        {"atp-restore-all", int(Qt::META | Qt::SHIFT | Qt::Key_M)},
        {"atp-minimize-others", int(Qt::META | Qt::Key_Home)},
        {"atp-maximize-window", int(Qt::META | Qt::Key_Up)},
        {"atp-restore-or-minimize", int(Qt::META | Qt::Key_Down)},
        {"atp-new-desktop", int(Qt::META | Qt::CTRL | Qt::Key_D)},
        {"atp-remove-desktop", int(Qt::META | Qt::CTRL | Qt::Key_F4)},
    };
    for (const Action &action : actions) {
        QDBusMessage call = QDBusMessage::createMethodCall(u"org.kde.kglobalaccel"_s, u"/kglobalaccel"_s,
                                                           u"org.kde.KGlobalAccel"_s, u"setForeignShortcut"_s);
        call.setArguments({QStringList{u"kwin"_s, QString::fromLatin1(action.name), QString(), QString()},
                           QVariant::fromValue(QList<int>{action.key})});
        if (QDBusConnection::sessionBus().call(call).type() != QDBusMessage::ReplyMessage) {
            qWarning() << "could not set the key of" << action.name;
        }
    }
}

// Window keys of Windows (T53). Meta+Up and Meta+Down are KWin's "Window Quick
// Tile Top"/"Bottom", Meta+T its tile editor and Meta+Tab the second key of
// "Walk Through Windows": Windows has all three for something else, so the
// keys are freed first and the script then registers them.
void installWindowKeys()
{
    const QList<QKeySequence> windowsIsOurs{
        QKeySequence(Qt::META | Qt::Key_M),
        QKeySequence(Qt::META | Qt::SHIFT | Qt::Key_M),
        QKeySequence(Qt::META | Qt::Key_Home),
        QKeySequence(Qt::META | Qt::Key_Up),
        QKeySequence(Qt::META | Qt::Key_Down),
        QKeySequence(Qt::META | Qt::CTRL | Qt::Key_D),
        QKeySequence(Qt::META | Qt::CTRL | Qt::Key_F4),
        QKeySequence(Qt::META | Qt::Key_T),
        QKeySequence(Qt::META | Qt::Key_Tab),
        QKeySequence(Qt::META | Qt::SHIFT | Qt::Key_Tab),
        QKeySequence(Qt::META | Qt::Key_B),
        QKeySequence(Qt::META | Qt::Key_S),
        QKeySequence(Qt::META | Qt::Key_X),
        QKeySequence(Qt::META | Qt::Key_A),
        QKeySequence(Qt::META | Qt::Key_N),
        QKeySequence(Qt::META | Qt::Key_Pause),
    };
    for (const QKeySequence &key : windowsIsOurs) {
        takeKey(key);
    }
    primeWindowKeyActions();

    const QString script = QStandardPaths::locate(QStandardPaths::GenericDataLocation,
                                                  u"aeroshell/kwin/aeroshell-windows-keys.js"_s);
    if (script.isEmpty()) {
        qWarning() << "aeroshell-windows-keys.js not found, Win+M and Win+Up/Down do nothing";
        return;
    }
    const QString name = u"aeroshell-windows-keys"_s;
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
        qWarning() << "could not load aeroshell-windows-keys.js";
        return;
    }
    QDBusMessage start = QDBusMessage::createMethodCall(u"org.kde.KWin"_s, u"/Scripting"_s,
                                                        u"org.kde.kwin.Scripting"_s, u"start"_s);
    QDBusConnection::sessionBus().call(start);
}

// Windows' Task View (Win+Tab) is Plasma's "Overview" effect: KWin's own
// shortcut does it, and this is the call its shortcut makes (the panel's Task
// View button calls it the same way).
void showTaskView()
{
    QDBusMessage call = QDBusMessage::createMethodCall(u"org.kde.kglobalaccel"_s, u"/component/kwin"_s,
                                                       u"org.kde.kglobalaccel.Component"_s,
                                                       u"invokeShortcut"_s);
    call.setArguments({u"Overview"_s});
    if (QDBusConnection::sessionBus().call(call).type() != QDBusMessage::ReplyMessage) {
        qWarning() << "could not invoke KWin's Overview";
    }
}

// Win+Pause: Windows opens "Система" (10, 11) - the system's description. The
// nearest thing here is System Settings' page of that name. The page is a
// program argument, not a URL: KIO would take a URL for a remote file and
// cancel the job ("Protocol Class of url QUrl(\"http://kcm_about-distro\")").
void showSystemInformation()
{
    if (!QProcess::startDetached(u"systemsettings"_s, {u"kcm_about-distro"_s})) {
        qWarning() << "could not start System Settings for Win+Pause";
    }
}

QAction *addShortcut(QObject *parent, const QString &name, const QString &text,
                     const QKeySequence &key, const QString &serviceId)
{    auto *action = new QAction(text, parent);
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

// A key whose work is the panel's: this one only tells the panel which
// command was pressed.
QAction *addPanelShortcut(QObject *parent, const QString &name, const QString &text,
                          const QKeySequence &key, PanelCommands *commands,
                          const QString &command, int index = 0)
{
    auto *action = new QAction(text, parent);
    action->setObjectName(name);
    QObject::connect(action, &QAction::triggered, action, [commands, command, index] {
        commands->send(command, index);
    });
    if (!KGlobalAccel::setGlobalShortcut(action, key)) {
        qWarning() << "shortcut" << key.toString() << "is taken," << name << "not bound";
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

    // The panel's commands (T53) are a signal of this process, so it is on
    // the bus before the lock as well: a second start must not take the name
    // away from the copy that already holds the shortcuts.
    PanelCommands commands;
    QDBusConnection::sessionBus().registerService(u"org.aeroshell.Shortcuts"_s);
    QDBusConnection::sessionBus().registerObject(u"/Shortcuts"_s, &commands,
                                                 QDBusConnection::ExportAllSignals);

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

    // ---- Windows' shell keys (T53) ----
    // Win+Tab: Task View.
    QAction *taskViewAction = new QAction(u"Представление задач"_s, &app);
    taskViewAction->setObjectName(u"show-task-view"_s);
    QObject::connect(taskViewAction, &QAction::triggered, taskViewAction, showTaskView);
    if (!KGlobalAccel::setGlobalShortcut(taskViewAction, QKeySequence(Qt::META | Qt::Key_Tab))) {
        qWarning() << "Win+Tab is taken, Task View not bound";
    }

    // Win+S: Start at its search. Win+T and Win+B put the keyboard on the
    // task buttons and on the icons by the clock; Win+X opens the menu of
    // system tools (T05's right click on Start).
    addPanelShortcut(&app, u"start-search"_s, u"Поиск в меню «Пуск»"_s,
                     QKeySequence(Qt::META | Qt::Key_S), &commands, u"search"_s);
    addPanelShortcut(&app, u"taskbar-focus"_s, u"Фокус на кнопки панели задач"_s,
                     QKeySequence(Qt::META | Qt::Key_T), &commands, u"taskbar"_s);
    addPanelShortcut(&app, u"tray-focus"_s, u"Фокус на область уведомлений"_s,
                     QKeySequence(Qt::META | Qt::Key_B), &commands, u"tray"_s);
    addPanelShortcut(&app, u"start-quick-links"_s, u"Меню быстрых ссылок"_s,
                     QKeySequence(Qt::META | Qt::Key_X), &commands, u"quicklinks"_s);

    // Win+A: the quick settings - in 10 the action centre, which Windows 10
    // opens with this key too. Win+N: the notification centre, the calendar
    // and the notifications in 11 (KEY-011, KEY-012). Both windows are the
    // panel's: it is the only thing that knows where its tray is.
    addPanelShortcut(&app, u"quick-settings"_s, u"Быстрые настройки"_s,
                     QKeySequence(Qt::META | Qt::Key_A), &commands, u"quicksettings"_s);
    addPanelShortcut(&app, u"notification-center"_s, u"Центр уведомлений"_s,
                     QKeySequence(Qt::META | Qt::Key_N), &commands, u"notifications"_s);

    // Win+1…9: the taskbar button of that number - the program behind it, or
    // the pinned program to start (Windows).
    for (int number = 1; number <= 9; ++number) {
        addPanelShortcut(&app, u"activate-task-%1"_s.arg(number),
                         u"Приложение %1"_s.arg(number),
                         QKeySequence(int(Qt::META | (Qt::Key_0 + number))), &commands,
                         u"task"_s, number);
    }

    // Win+Pause: the system's description.
    QAction *systemInfoAction = new QAction(u"Сведения о системе"_s, &app);
    systemInfoAction->setObjectName(u"system-information"_s);
    QObject::connect(systemInfoAction, &QAction::triggered, systemInfoAction, showSystemInformation);
    if (!KGlobalAccel::setGlobalShortcut(systemInfoAction, QKeySequence(Qt::META | Qt::Key_Pause))) {
        qWarning() << "Win+Pause is taken, System information not bound";
    }

    // The window keys are a KWin script; it must be loaded after the keys it
    // needs have been freed above.
    installWindowKeys();

    return app.exec();
}

#include "aerothemeplasma-shortcuts.moc"
