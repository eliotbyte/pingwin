# Keyboard shortcuts

## Keyboard shortcuts

- `apply.shortcuts` in a style JSON is written into `kglobalshortcutsrc` by the applier:
  `{"kglobalshortcutsrc": {"<group>": {"<key>": "<shortcut>,<default>,<name>"}}}`. Nested groups
  are spelled `"services][org.kde.dolphin.desktop"` and the applier chains `KConfigGroup::group()`
  for them - a plain string name makes KConfig escape the `]` (`[services\x5d\x5b...]`).
- **The `[services]` group only works at login on Plasma 6.8** (T37): kglobalaccel is a library
  inside kwin_wayland there, it reads those entries once when kwin starts and cannot be asked to
  re-read them (nothing in its D-Bus API reloads; `kbuildsycoca6` does not help either). An entry
  written by an apply is invisible to the running session - and that is why Win+E stopped working
  after `aeroshell-style apply` although the file named it. Entries present at a login do get
  grabbed, so old profiles keep a working Dolphin/System Monitor row.
- The two Windows application shortcuts are therefore held by **`aerothemeplasma-shortcuts`**
  (`misc/shortcuts/`, installed to `/usr/bin`, autostarted from `/etc/xdg/autostart/`): a client's
  shortcut is grabbed at once, at any time. It registers "open-file-manager" (Meta+E -> Проводник,
  Dolphin) and "open-task-manager" (Ctrl+Shift+Esc -> Диспетчер задач, plasma-systemmonitor);
  System Settings -> Shortcuts shows them under "AeroThemePlasma". The styles write
  `[services][...] _launch=none,none,...` so the daemon's own entries do not compete; `apply`
  starts the client (an `ApplyAction::Kind::Start`, `QProcess::startDetached`) for a session that
  was up before the package was installed; a `QLockFile` in `$XDG_RUNTIME_DIR` keeps one copy.
- Two traps in that client (each cost a run): `QProcess::startDetached("plasma-systemmonitor")`
  starts a process that exits at once (Dolphin does not) - launch through
  `KIO::ApplicationLauncherJob` with the desktop file's service id instead. And **KIO's launcher
  job takes and drops a Qt quit lock: a QGuiApplication quits right after its first successful
  launch** unless `QCoreApplication::setQuitLockEnabled(false)` is called (`setQuitOnLastWindowClosed`
  alone does not help); the helper then disappears after the first Win+E and Ctrl+Shift+Esc is dead.
- Anything else that writes a *new* component into kglobalshortcutsrc is loaded by the daemon only
  at the next login; a component that is in the file but whose program is not running still holds
  its key at login and swallows presses (a test client left behind blocks the real one).
- Win alone opens our Start: KWin's single-Meta press triggers plasmashell's "activate application
  launcher", and plasmashell opens the applet whose `metadata.json` lists
  `org.kde.plasma.launchermenu` in `X-Plasma-Provides`. Our SevenStart now does (T02), so Meta
  works in XP light/dark, 7, 10 and 11; `tools/vm/setup-atp.sh ours` copies that `metadata.json`
  into the package, without it Meta does nothing at all. The applet's own `[Shortcuts] global`
  key in the appletsrc is **not** a way to get there: Plasma 6.8 does not register it (writing it
  by hand or through `w.writeConfig()` from a plasma script leaves Ctrl+Esc dead), so Ctrl+Esc is
  bound to the same plasmashell action - `apply.shortcuts` writes
  `[plasmashell] activate application launcher=Meta\tAlt+F1\tCtrl+Esc,Meta\tAlt+F1,Вызвать меню
  «Пуск»` (several shortcuts in one entry are tab-separated). After that write the shell must be
  restarted, KGlobalAccel reads the file then.
- Win toggles: `showMenu()` closes the dash when it is open, with a 200 ms guard - one click on
  the applet emits both `Plasmoid.activated` and the orb's `TapHandler`, so two calls arrive in
  one gesture and an unguarded toggle would close what it just opened.
- **A key that a KWin script registers is stored in kglobalshortcutsrc under `[kwin]` with the
  script's own action name, and it comes back at the next login as a "ghost" of that action**
  (T53). A script that registers the same name again then gets the **stored** key, not the one
  it asks for - and since a previous session may have left the key empty (our `takeKey()` cleared
  it), Win+M and Win+Up did nothing from the second login on while the very first session after
  the fix worked. The cure: before loading the script, set the key of those action ids yourself
  (`setForeignShortcut` with `{"kwin", "atp-minimize-all", "", ""}`), and never "take" a key from
  an action whose name starts with `atp-`. A brand-new action name works at once, which is what
  made it look like a KWin bug.
- **A KWin script that fails does nothing at all, silently**: `workspace.clientList()` does not
  exist in KWin 6 (only `windowList()`, and the old name answers "is not a function" in the
  journal), a registered shortcut then still appears in System Settings and the key is dead.
  Check a script by loading it from `/tmp` with `print()` lines and reading the journal.
- **The panel does not take the keyboard**: `Window.requestActivate()` on a panel view is
  refused by KWin, so `forceActiveFocus()` inside it leaves the keys going to the active window.
  Plasma's own "cycle panels" shortcut is what gives a panel the keyboard:
  `org.kde.kglobalaccel /component/plasmashell invokeShortcut cycle-panels`, and the focus inside
  the panel can be set after it (a short delay is enough). That is how Win+T reaches the task
  buttons (T53).
- **QML's D-Bus (`org.kde.plasma.workspace.dbus`, `DBus.SignalWatcher`) names its handler after
  the signal**: `function dbuscmd(name, index)` for a signal `cmd(QString, int)` - it is looked up
  as `"dbus" + member` on the watcher object, and there is no `onReceivedSignal`. Assigning
  `onReceivedSignal` makes the whole object fail to load ("Cannot assign to non-existent
  property", and the root object silently does not appear). The watcher connects by **service
  name**, so the sender must `registerService()` on the bus, not only `registerObject()`, or the
  signal never arrives (T53).
- **`KIO::ApplicationLauncherJob` takes URLs, not program arguments**: `setUrls({"kcm_about-distro"})`
  for System Settings became `http://kcm_about-distro` and `kioexec` cancelled the job ("Protocol
  Class of url … isn't ':local'"). A program that needs an argument goes through
  `QProcess::startDetached(program, {argument})` (T53, Win+Pause).
- The tray applet on the stand is ours (`io.gitgud.wackyideas.systemtray`), and what its chevron
  toggles is its own state object, exposed as an alias of the applet's root:
  `applet.systemTrayState.expanded = true` opens the notification area (T53, Win+B).

## Explorer shortcuts (T14)

- Dolphin 26.08 does **not** read its key bindings from `dolphinrc [Shortcuts]`. It is a
  KXMLGUI program, and `KXMLGUIFactory::refreshActionProperties()` calls
  `KActionCollection::readSettings()` (the KConfig path) only for a client whose `xmlFile()`
  is empty. Experiment on neon: a key written into `dolphinrc [Shortcuts]` changed nothing,
  the same key in `~/.local/share/kxmlgui5/dolphin/dolphinui.rc` took effect at the next
  start. The file need not exist before: an `<gui version="1" name="dolphin">` with only an
  `<ActionProperties scheme="Default">` is enough (Dolphin has no system `dolphinui.rc` at
  all - its menus are built in code), and Dolphin rewrites the file with its whole merged UI
  (`version="49"`) when it exits, keeping our entries.
- `apply.actionShortcuts` (styles/*.json) writes exactly that XML: unknown keys are rejected
  like the other `apply.*` blocks, entries are merged into what is already there (a key the
  person set in Dolphin's own shortcuts window stays), and an action to clear takes an empty
  shortcut. Three traps, each cost a run on the stand:
  - a list is separated by **"; "**, the separator of `QKeySequence::listToString`. With
    ", " nothing fails loudly: `listFromString` splits on "; " only, `fromString` reads the
    first key before the comma and drops the rest, so `"Ctrl+L, Alt+D, F4"` silently binds
    Ctrl+L alone.
  - to clear a shortcut write `shortcut=""`. KConfig's `"none"` is read by the XML path as a
    key sequence of its own, and Dolphin starts with "Два действия (, Терминал) привязаны к
    одной комбинации клавиш" - a modal dialog before the window.
  - a **KStandardAction keeps only the first shortcut** of the list (`find` stayed Ctrl+F
    with `"Ctrl+F; Ctrl+E; F3"`); the same list on Dolphin's own `replace_location` gave all
    three (Ctrl+L, Alt+D, F4 all work). Ctrl+E and F3 are therefore on Dolphin's own
    `toggle_search` (it opens the search bar too, and closes it when pressed again), not on
    `find`.
- The Windows set (`styles/*.json`, the same in all four): F3/Ctrl+E/Ctrl+F search, Alt+D/
  Ctrl+L/F4 address bar, Alt+P information panel, Ctrl+I filter bar. F4 was the terminal
  panel and F3 the split-view menu in Dolphin; both are left without a key (still in
  "Показать панели" and "Вид"), and the filter bar no longer opens on "/" so that typing a
  name, "/" included, jumps to a file (FKEY-017).
- `aeroshell-style apply` over `tools/vm/ssh.sh` alone segfaults in
  `plasma-apply-lookandfeel` (exit 134, "Аварийный останов") and the plan stops at its first
  required step. It needs the session's display: `WAYLAND_DISPLAY` (plus the
  `XDG_RUNTIME_DIR` and bus address that `scenes.py`'s `SESSION_ENV` exports). `scenes.py`
  has them; a hand run does not.
