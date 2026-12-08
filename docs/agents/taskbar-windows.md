# The task buttons' menus and the taskbar's settings window

## The task button's menus (T04)

- A `PlasmaExtras.Menu` (`QMenuProxy`) opened from inside the mouse **press** that caused it
  closes itself again at once, on that same press: `status` goes Open then Closed, nothing is
  ever on screen - and nothing is logged. Open it when the button comes *up*
  (`onPressedChanged: if (!pressed) …`). The old KDE menu on Shift+right click went through a
  `Timer { interval: 0 }`, which was only sometimes late enough (it came up in one style and
  not in another on the same build). Windows opens its jump lists on release too.
- `action.shortcut: "Alt+F4"` on a `PlasmaExtras.MenuItem` is silently dropped - a
  `QKeySequence` does not convert from a string in QML, and no error is printed. A tab in the
  item's text gives the right-aligned shortcut column Windows shows:
  `text: i18n("&Close") + "\tAlt+F4"`.
- Windows **10** has no window menu behind Shift+right click on a task button (it opens the
  "Все окна каскадом…" arrangement menu); Windows **11** does. MENU-WIN asks for the window
  menu in all five styles, so the spec wins - and `reference.py` shoots win10's
  `task-window-menu` with Alt+Space, where 10 does have that same menu (`task_menu` itself
  must click the button at x+20 inside `WIDGETS[seventasks]`: the applet fills the panel, so
  its buttons start at its *left* edge, not at its right one).
- `TasksMenu.qml`'s width is a property (`menuWidth`): 250 px matches the win10 reference and
  the short 10/11 wording ("Закрепить на панели задач"), 320 is what XP and 7 need for
  "Закрепить программу в панели задач" - at the old 238 the `Label` elided it to
  "Закрепить программу в панел…".
- Both menus are light in dark XP, like the jump list itself: they are QMenu and our own
  dialog, not Plasma's dark QML popups. The panel menu (T03) is dark there because it is.
- The jump list shows no "N more Places…" row: Windows has none, and the row is a C++
  action (`i18ncp` in the plasmashell domain) that our `ru.po` cannot reach. `TasksMenu.qml`
  has `placeActions()`: the backend appends that row only when it truncates a list of more
  than seven places, so `backend.placesActions(url, true, …)` being longer than the returned
  list means the last action is the row - it is dropped. Do not tell it by its text or its
  `view-more-symbolic` icon.
- The recents section's heading and its "Forget Recent Places" row are the same C++ backend's
  (T39): `i18n()` there runs in a domain that is never loaded, so they arrived in English even
  though `plasma_applet_org.kde.plasma.taskmanager.mo` translates them. `TasksMenu.qml`'s
  `recentActions()` drops the backend's heading and says its own (`i18n("Recent Places")` →
  «Недавние места»), renames the last row to `i18n("Clear recent places")` and drops rows that
  are not files. A QAction's `data` (the URL the row stands for) is **not** exposed to QML, so
  a Dolphin saved search is recognised by the scheme of the row's text
  (`filenamesearch:?search=…`) - `nonFileUrl` there. The backend's separator before that
  last row is a QAction too, and **QAction's separator flag is not readable from QML**
  (`isSeparator()` is not invokable): left in the list it becomes an empty row of full
  height below the places (T39, round 2). Rows without text are dropped with the searches.
- A jump list row in dark 7 is flat: the light `hover` art is off and a `#2affffff`
  rectangle stands in its place, and that rectangle must be gated on hover/selection like the
  art is. Always visible, it made every row look like a light button of its own (T19 wrote it
  that way, T39 fixed it).

## Taskbar properties window (T13)

- `TaskbarSettingsDialog.qml` is the settings only (`reload()`, `apply()`,
  `accept()`, `reject()`, `customizeNotifications()`); the face is
  `TaskbarPropertiesClassic.qml` (XP, 7: tabs, group boxes, OK / Cancel / Apply)
  or `TaskbarSettingsPage.qml` (10, 11: heading, a row per setting, switches,
  written at once), chosen in a `Loader` by `Style.family`.
- Its controls are `QtQuick.Controls`: inside plasmashell `qqc2-desktop-style`
  draws them through the application's QStyle, i.e. our `aeroshell` plugin, so
  buttons, check boxes, tabs and fields come out Luna in XP and Aero in 7, as in
  `kdialog`. Plasma Components (`PC3`) would be drawn by the Plasma theme instead.
- A tab's label takes its colour from the application palette, which
  plasma-integration syncs to the Plasma theme; 7's panel theme (Seven-Black) is
  dark, so the label was white on the light tab face. `CE_TabBarTabLabel` in
  `qstyle/aeroshellproxystyle.cpp` therefore paints it in the style's own text
  colour.
- Auto-hide is `PanelView::visibilityMode`, and the view keeps it in a config
  group of its own (`[PlasmaViews][Panel N] panelVisibility`) — which a panel of
  our shell has none of (`hasConfig()` is false, there is no `[PlasmaViews]`
  entry in appletsrc). `setVisibilityMode` then changes the view and saves
  nothing. So the switch is kept in the panel's config (`autoHide`, mirrored from
  the view whenever it changes) and `main.qml` puts it back on the view at every
  shell start (`applyVisibility()`, called from `onPanelChanged`). The mode can be
  set at any time: `setVisibilityMode` does not look at immutability.
- While the dialog is open the auto-hidden panel stays out: `restoreAutoHide()`
  keeps it visible for a window that is the view's transient child.
- The other applets' settings are reached through `panelRoot.appletConfig(plugin)`
  → that applet's `plasmoid.configuration`, written with its own `writeConfig()`;
  `locked` (immutability) has to be applied to the panel *and* every widget,
  which is `panelRoot.applyLock()`.
- Our Apply writes `locked=false` into the panel's config and `applyLock()`
  unlocks the live panel (its menu grows "Добавить или изменить виджеты…" and
  "Открыть окно настройки панели"), but the appletsrc's `immutability=` lines
  stay 1: libplasma saves those only when the session is saved.
- The two views of that window must not bind to `dialog`'s properties: the
  Loader hands the dialog over after the view is built, so such a binding is
  evaluated with `dialog` undefined and does not follow it, and a click on a
  QQC2 check box destroys its one-way binding anyway. `TaskbarPropertiesClassic`
  therefore has `sync()`, called from the Loader's `onLoaded` and from
  `reload()`, which sets every box, list and the picture of the taskbar; each
  box also pushes its own value while the window is open. The same `sync()`
  resets the tab to the first one — the window object lives on between
  openings and used to keep the last tab, where a freshly built Windows sheet
  starts on the first.
- The picture under "Taskbar appearance" is drawn in `TaskbarPropertiesClassic`
  (`preview`): the style's bar colours are written out there (Luna blue, Aero
  glass, dark variants, the tray's own), and it follows the lock (grip),
  grouping (one merged button) and 7's small icons (a lower bar). It is a
  picture, as in Windows.
- The window's title has its own msgid, `i18nc("Window title of the taskbar
  settings window", "Taskbar settings")` = "Параметры панели задач" with no "&":
  the panel's menu item keeps the mnemonic ("П&араметры"), a title shows none.
- `NotificationSettings.qml` (the notification area's icons window, in the tray
  package) had `Kirigami.Theme` colours, i.e. the panel's — blue in 10 and white
  text on white in 7. It now carries its own page colours (XP cream, 7/10/11
  white, dark in a dark style), as `TasksMenu` carries its own, and Qt Quick
  Controls, so our QStyle draws its radios and buttons.
- The stand's `notification-settings` scene clicks inside that window, whose
  place depends on its size: `window_geometry()` in `tools/vm/scenes.py` reads
  it with a KWin script (`print()` lands in the user journal; `journalctl
  --user -o cat`). A KWin 6 script can *read* `frameGeometry` but not set it —
  its engine has no `Qt.rect`, so moving a window from a scene does not work.

## Quick settings and the notification centre (T56)

- **Both windows are the panel's**, not applets: `QuickSettings.qml` and
  `NotificationCenter.qml` in the panel package, declared in `main.qml` next to the taskbar
  settings window, opened by the D-Bus command the shortcut daemon sends (`quicksettings`,
  `notifications`). They open beside the clock, above the panel, and grow out of the style's
  own colours (`start.*` for 10's acrylic, `start.eleven.*` for 11's flyout). Style 10 has
  one window for both keys - its action centre, which Windows 10 opens with Win+A as well.
- **`model.role` in a binding does not follow a row that fills in later**: a notification's
  `actionNames`/`actionLabels`/`hasReplyAction` arrive after `Notifications` has already made
  the row, and the first read stayed empty for ever. In Qt 6 a `delegate: Loader` with
  `required property` roles did **not** help (the properties came back undefined); what works
  is a counter the delegate increments on a timer and every field read through a
  `field(name)` that reads the counter first, so the card, its buttons and its reply field
  are built again once the row is complete.
- The centre is `NotificationManager.Notifications` with `GroupApplicationsFlat` - the same
  model Plasma's notification applet uses; `groupLimit` and `expandUnread` decide where a
  program's group folds. `clear(ClearExpired)` did **nothing** here (the rows stayed), so
  "Очистить все" and the cross go through the server's own
  `org.freedesktop.Notifications.CloseNotification(u)`, collected per id first because a
  close shifts the rows under it. `expire()` keeps the row in the history.
- **A plain `Notify` over D-Bus reaches the history without its actions** on the stand:
  `actionNames`/`actionLabels` stayed empty and the card showed no buttons until the
  notification was sent with the `resident` hint - then the same roles arrive. Do not read
  "no buttons on the screenshot" as a broken delegate.
- **`PlasmaCore.Dialog` takes items only**: a `NotificationManager.Notifications` or a
  `Shortcut` put next to its `mainItem` fails with "Cannot assign object of type ... to
  property of type QQuickItem*" - both belong inside `mainItem`.
- **`DBus.Properties` (org.kde.plasma.workspace.dbus) stays empty when the object is made at
  panel start** - its map had `MaxBrightness`/`available` keys with undefined values and no
  later filling (`updateAll()` did not bring them either). The backends read the same
  services with `org.freedesktop.DBus.Properties.GetAll` instead: the reply is kept, its
  `value` is the property map, and `refresh()` re-reads it whenever a flyout opens (brightness
  and night light answered within a second that way; `MaxBrightness` was 10000, `Brightness`
  10000, KWin's Night Light `available=true`).
- Tile colours: a tile that is **checked but unavailable** (NetworkManager says
  `wirelessEnabled` while the machine has no Wi-Fi device) must not take the accent
  colour - its text and icon would be white on white. `lit = checked && available` decides
  the face, the text and the arrow.
- `Kirigami.Icon` for every icon by name: an `Image { source: "audio-volume-high-symbolic" }`
  resolves as a file next to the QML and logs "Cannot open".
- **Both windows follow their own card, not the session's colour scheme**: `mainItem` sets
  `Kirigami.Theme.inherit: false` with `textColor`/`backgroundColor`/`highlightColor`. Without
  it a light session drew its dark symbolic icons on 10's centre, which is dark acrylic in
  **both** modes (T56 rework, "значки тёмные на тёмном"); coloured program icons stay as they are.
- A tile is 108 px wide: its name wraps onto two lines at 10 px (`lineHeight: 0.85`), a single
  long word (`Энергосбережение`) drops to 9 px rather than an ellipsis, and the icon sits at
  6 px with 18 px, so the label never covers it. Breeze has no `bluetooth-symbolic`:
  `preferences-system-bluetooth-symbolic`.
- The scenes are `quick-settings` and `notification-center` (scenes.py sends four
  notifications of three programs before them and takes them out again afterwards with the
  ids the server answered with - the next style must not inherit them). The sheets are made
  with `sheet.py --crop 985,0,381,768`, the column that holds both the full-height centre of
  10 and the flyout of 11 without cutting either.
- `plasma-apply-lookandfeel` run over ssh needs the session's `WAYLAND_DISPLAY`,
  `DBUS_SESSION_BUS_ADDRESS` and `XDG_RUNTIME_DIR` (`scenes.py`'s `SESSION_ENV`); without
  them it aborts with "Could not load the Qt platform plugin xcb" and `aeroshell-style apply`
  reports `exit code -1`.
- The `neon-6.8` VM was OOM-killed while a Windows VM was up beside it (host: 30 GB, three
  VMs); `loginctl activate <session>` of the login user's own session gives `/dev/kvm` its
  ACL back (the uaccess ACL sits with the greeter's session after such a crash).
