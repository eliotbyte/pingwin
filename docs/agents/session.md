# Run, shutdown, updates, passwords, quiet

## Run and shutdown windows (T15)

- `aeroshell-run` (Win+R) and `aeroshell-shutdown` (Alt+F4 on the desktop) are
  Qt Widgets programs in `libs/aeroshellstyle/dialogs/`, so our QStyle draws
  their controls: the Run window always at the bottom left above the taskbar,
  the shutdown window in the middle, XP's "Выключить компьютер" with its three
  large tiles. Text is in each program's own domain (`aeroshell-run.po`,
  `aeroshell-shutdown.po`, `msgfmt` into `dialogs/locale/ru/...`, installed to
  `/usr/share/locale`): an item that is passed to `i18n()` through a variable
  is not extracted, so each of them is a literal `i18n("...")`; and an `i18nc`
  msgid needs its `msgctxt` in the .po, or the title stays English.
- Wayland gives a program no way to place its own window, and a KWin script
  cannot move one either (`x`, `pos`, `rect` and `frameGeometry` are
  read-only; `move` is the `moveable` flag, not a method). A **KWin window
  rule** works: `Aeroshell::placeWindow()` writes one for the program's own
  wmclass into `kwinrulesrc` (`position`, `positionrule=4`) and calls
  `org.kde.KWin reconfigure`. Two traps: `reconfigure` is `Q_NOREPLY` and KWin
  re-reads the rules a moment later, so the window must not map sooner
  (500 ms sleep, measured: the first window after a changed rule still got the
  old place); and the rule places the **frame**, so leave the decoration's
  ~28 px above the taskbar as well as the content height.
- `Alt+F4` is KWin's "Window Close" action, and KGlobalAccel gives a key to
  one action only, so a KWin script's `registerShortcut("…", "Alt+F4", …)`
  silently does nothing while that action holds it. `aerothemeplasma-shortcuts`
  moves the action to Meta+Alt+F4 (`KGlobalAccel.setForeignShortcut` with an
  empty/int list - this cannot be done from the script: its `callDBus` turns a
  JS array into `av` and the `ai` call is refused) and then loads
  `/usr/share/aeroshell/kwin/aeroshell-alt-f4.js` by path. On the empty
  desktop `workspace.activeWindow` is **plasmashell's desktop window**
  (`desktopWindow=true`), not `null`: the script must skip it, or
  `closeWindow()` closes nothing and the shutdown window never comes up.
- `Win+R` is Spectacle's `RecordRegion` (Meta+R, keeps Meta+Shift+R) by default
  in Plasma 6.8: the styles write `[services][org.kde.spectacle.desktop]`
  `RecordRegion=Meta+Shift+R` for the next login, and the client frees the key
  at once with `setForeignShortcut` (the key is handed to our own action then).
- The power actions go the way Plasma asks them: `org.kde.Shutdown`
  (`logout`, `logoutAndShutdown`, `logoutAndReboot`) is **D-Bus activated** and
  usually not running, so `NameHasOwner` is false - check `ListActivatableNames`
  too; sleep is login1's `Suspend` on the system bus and logind's `CanSuspend`
  is a **method**, not a property (a property read says "unknown property").
  Switch user is the system bus's `org.freedesktop.DisplayManager` seat.
- `QDesktopServices::openUrl(QUrl::fromLocalFile("/tmp"))` reported success and
  opened nothing in the VM; the Run window hands paths and addresses to
  `xdg-open` instead (the shell's own opener, like Windows' ShellExecute).
- The shutdown window is a D-Bus service (`org.aeroshell.Shutdown.service` in
  `/usr/share/dbus-1/services`), so the KWin script's `callDBus` starts it when
  it is not running; a second start raises the open window (same pattern as
  `aeroshell-run`).

## Updates at shutdown (T23)

- Plasma itself has **no** "install updates and shut down": `SessionManagement`
  (`org.kde.plasma.private.sessions`) only has `requestShutdown`/`requestReboot` and knows
  nothing of updates. The mechanism is PackageKit's offline update, which Discover uses:
  Discover downloads with `OnlyDownload|OnlyTrusted`, PackageKit keeps
  `/var/lib/PackageKit/prepared-update`, and `org.freedesktop.PackageKit.Offline.Trigger`
  (`"power-off"` / `"reboot"`) writes `/system-update` so the next boot installs them and then
  does what the trigger says. `UpdatePrepared` and `UpdateTriggered` are the two properties
  to read; **touching `/var/lib/PackageKit/prepared-update` turns `UpdatePrepared` true at
  once** (the daemon watches the file), which is how the stand fakes "updates are ready".
- The APT backend (`libpk_backend_apt.so`) has no offline-update code at all (no
  `pk_offline_*`, no prepared ids), so on KDE neon `UpdatePrepared` never becomes true on its
  own: Discover applies APT updates online. The power items of T23 are therefore dormant there,
  while on a dnf/zypper system they are the Windows 10 experience. Say so before testing.
- From QML, `QtDBus` is not installed on neon. Use Plasma's own
  `org.kde.plasma.workspace.dbus` (already used by `win7showdesktop`): `SystemBus.asyncCall({…})`
  with `DBus.string` arguments and a promise. `Properties.Get` gives `reply.value` as the plain
  JS value (a bool here). `DBusSignalWatcher` is exported as **`SignalWatcher`** and its
  `onReceivedSignal` is a *method*, not a signal, so it cannot be used with an `on…` handler -
  poll instead (`UpdateStatus.qml` reads the two properties on every menu open and once a
  minute).
- Polkit: `trigger-offline-update` is `allow_active=yes`, so a click in the session triggers
  without a password; the same call over ssh fails with "failed to obtain auth" (an ssh
  session is not the active seat) - check such calls through `sudo busctl --system` and
  `Offline.Cancel` afterwards, never by actually rebooting: a triggered `/system-update` makes
  the next boot run `packagekit-offline-update.service`, whose `FailureAction=reboot` turns a
  failed (fake) update into a reboot loop.
- `tools/vm/scenes.py` `power-menu` / `power-menu-plain` set the prepared file and open the
  style's own power list (XP: its "Выключение" opens the "Выключить компьютер" window; 7:
  hover the arrow beside the power button at (408, 691); 10: click the strip's arrow at
  (39, 701); 11: the arrow at (927, 674)). The two long labels need more room than the menus
  had: 10's flyout 200->240, the classic column 236->276, all only while the items are there.
- XP has no list of its own: Windows puts these two in the "Выключить компьютер" window, so
  T23's round 2 gave XP that window (`XpTurnOff.qml`, Luna's log-off screen with Stand By /
  Turn Off / Restart) instead of two extra buttons in the Start menu's footer. Its Turn Off
  button carries the shield and "Установка обновлений и выключение" while updates are ready,
  and the footer's "Выключение" opens the window only then (without prepared updates it shuts
  down at once, as it always did, and the settings' "Power button action" still applies).
- A window declared inside the XP Start menu's `mainItem` is transient for the menu: on
  Wayland it never maps if the menu is already hidden. Show it first, hide the menu after
  (`onClicked: { menu.openTurnOff(); menu.visible = false; }`), or the click looks like it
  did nothing at all. A `minimumWidth: width` on a fixed-size window is a binding loop
  (`QML XpTurnOff: Binding loop detected for property "minimumWidth"`): write the numbers.
- Discover's notifier takes a prepared update as "updates are ready" and keeps its tray icon
  after `/var/lib/PackageKit/prepared-update` is gone, until its next check hours later. Every
  `panelcheck.py` run then reports CHANGED for all five styles although the taskbar's own art
  is identical (the difference sits in the tray's icons): `systemctl --user restart
  app-org.kde.discover.notifier@autostart.service` gives 0.00 % again, and `scenes.py` does
  that after the two power-menu scenes.

## Fewer password prompts (T24)

- The stand has only `tester`, and it is in `sudo` **and** `adm`: testing "an ordinary user"
  needs a second account (`standard`, groups `standard,users`), with tester's
  `~/.ssh/authorized_keys`, `User=standard` in `/etc/plasmalogin.conf` and a `plasmalogin`
  restart; switch back the same way. KDE neon already answers YES for the udisks mounts to
  every local user and for time zone/NTP to `adm`, so a user in `adm` never sees the prompts
  the task is about.
- A process started over ssh is in the ssh session, not on the seat: polkit calls it
  inactive and the UAC agent cannot answer. Run the check in the graphical session's user
  manager - `systemd-run --user --scope -q bash -c 'pkcheck ...'` as that user - and polkit
  sees `subject.local && subject.active`. `pkcheck --action-id X --process $$` prints 0 when
  allowed and 2 when it would ask; first check the session with an action whose
  `allow_active` is yes (`org.freedesktop.udisks2.filesystem-mount`).
- The UAC dialog asks for an **administrator** account (`tester`) even when `standard`
  triggered it: that is `auth_admin`, not a bug. `pkexec` from an ssh background job refuses
  ("Refusing to render service to dead parents"); trigger a real prompt with e.g.
  `hostnamectl set-hostname` instead.
- No Wi-Fi radio in QEMU: `sudo modprobe mac80211_hwsim radios=2`, then
  `sudo nmcli device wifi hotspot ifname wlan0 ssid ... password ...`; `wlan1` sees it. As
  the normal user, `nmcli connection add type wifi` is the same
  `org.freedesktop.NetworkManager.settings.modify.system` the applet uses when it saves a
  network. The applet's available-network row did not answer QMP clicks in the 11 layout
  (its Wi-Fi toggle did) - not chased here.
- `settings.modify.system` carries no details, so a rule that lets a user join Wi-Fi also
  lets them edit any system connection (IP, DNS): the price of the one action NM offers.

## Тишина (T22)

- Стиль гасит шум Plasma блоком `apply.quiet`, одинаковым во всех четырёх стилях; его
  пишет применятель, ничего не удаляется и не выключается пакетами:
  - `apply.quiet.kded` -> `kded5rc`, `[Module-<id>] autoload=false`: `kded_plasma_welcome`
    (окно «Помощник первого запуска» на первом входе и страница «что нового» после
    обновления), `donationmessage` (в декабре просит пожертвование), `distroreleasenotifier`
    («Доступно обновление» при каждом старте kded), `browserintegrationreminder`
    (напоминание о Plasma Browser Integration). После записи применятель зовёт
    `org.kde.kded6 /kded org.kde.kded6.reconfigure`: kded читает файл только при старте.
  - KF6-ный kded6 читает **kded5rc**, а не kded6rc — файл так и называется (проверено
    `isModuleAutoloaded` на neon 6.8).
  - `apply.quiet.config.PlasmaDiscoverUpdates [Global] RequiredNotificationInterval=86400`:
    уведомитель Discover не выключен, а показывает одно уведомление об обновлениях в сутки
    (это и его значение по умолчанию; UPD-003).
  - `apply.quiet.applets` -> настройка самого апплета в `plasma-<оболочка>-appletsrc`,
    группой `[Containments][N][Applets][M]([Applets][K])[Configuration][General]`:
    `org.kde.plasma.devicenotifier` `popupOnNewDevice=false` — при подключении флешки не
    выезжает окно выбора действия. Вложенные апплеты лотка не видны скриптам plasmashell
    (`panels()[0].widgetById` их не находит), поэтому применятель обходит файл по `plugin=`.
- Сцены стенда `login`, `shell-restart`, `usb` (`tools/vm/scenes.py`) снимают тишину:
  `login` перезагружает ВМ и снимает через 30 с после подъёма оболочки, `shell-restart` —
  через 30 с после перезапуска plasmashell.
