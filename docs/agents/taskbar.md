# The taskbar and the tray

## The taskbar is fixed

- The look of the taskbar in all five styles was tuned by the reviewer against the reference
  Windows and accepted by the project owner (04.12.2026). **Do not change how it looks in a
  task.** `tools/protected-taskbar.txt` lists the files that make it; `.githooks/pre-commit`
  refuses a commit touching them (`git config core.hooksPath .githooks` once per clone). If a
  task seems to need one of them, stop and write it in the report instead.
- `tools/vm/panelcheck.py neon-6.8 --shoot` compares each style's taskbar (the bottom 50 px of
  the `explorer` scene, the clock blanked) with `tools/vm/golden/panel-<style>.png`; run it
  before putting any task to review - "CHANGED" means the task broke the taskbar. Only the
  reviewer runs `--update`, after the owner accepted a change.
- What each style draws: XP - Luna's TaskBand buttons with the window title
  (`svgs/tasks-xp*.svg`, `tools/decorations/build_taskbuttons.py`), the round Luna chevron of
  the tray, no Show Desktop strip; 7 - the Aero glass buttons and glow, the darker glass
  outside the task buttons (`gradientRect` in the panel); 10 - `FlatTaskButton.qml` (plate,
  2 px bar `#76b9ed`), a dark blurred panel (`Win10/plasmarc` asks for the blur), white text
  and icons, a 5 px Show Desktop strip; 11 - `FlatTaskButton.qml` (40 px rounded plate, pill),
  Start and tasks centred, one tray row, an 8 px strip. Labels, grouping and the Aero glow are
  `apply.tasks` in `styles/*.json` (T21).
- The Start buttons are part of it: XP's flag is BITMAP 143 of explorer.exe (see "XP Start
  menu"), drawn as `images/flag*.png` at the button's own 25x20 and not the icon theme's
  `start-here` (a redrawing, not a white silhouette); 7's orb frame is 1.35 x the panel's
  thickness (54 px, the texture's own size, the sphere 38, as tall as the taskbar - T36) -
  `buttonWidthOverride` in
  SevenStart's `CompactRepresentation.qml`. Task labels have an explicit colour per style: the
  inherited theme colour in the XP panel came out black or white from one shell start to the
  next.
- Centring (11): the task manager fills the panel by default (`fill`), which leaves the panel
  nothing to centre; with the containment's `startCentred` it takes the width of its buttons
  (`tasks.centred` in its `main.qml`). Its scroll arrows are off then.
- Colours in 10's dark panel: the Win10 Plasma theme is light, so the panel sets
  `Kirigami.Theme.colorSet: Complementary` on itself - through a `Binding` with `when`, since
  merely assigning a colorSet beats inheritance in every style. The tray is a containment of
  its own and **its applets do not inherit it** (a tray icon reported colorSet Window while the
  clock was Complementary): `items/PlasmoidItem.qml` sets it on each applet, and the expander
  arrow sets it on itself.
- The Plasma theme in `plasmarc` looks unset over ssh (`plasma-apply-desktoptheme
  --list-themes` says "default") while the session uses ours: Plasma 6 writes look-and-feel
  values into `~/.config/kdedefaults/`, which is in the session's `XDG_CONFIG_DIRS` only.

## Panel and taskbar settings

- Right click on the empty part of the panel is Plasma's panel menu (`PanelView`), and the
  items it shows for our panel come from the panel containment's `Plasmoid.contextualActions`
  (`plasma/plasmoids/io.gitgud.wackyideas.panel/contents/ui/main.qml`). No plasma-workspace
  fork is needed; checked in the VM, our item sits next to Plasma's own.
- The old `PanelMenu.qml` popup (a hidden `MouseArea` with z: -1 behind the applets) is
  gone: it duplicated the containment's menu item. Put new options in `contextualActions` and
  in the settings window, not in a popup of our own.
- "Taskbar settings…" opens `TaskbarSettingsDialog.qml`, a plain `Window` with OK / Cancel /
  Apply: Start button left or centred, panel height, icons vs icons and text, the Start menu's
  search box. Another plasmoid's config is reached through `appletsModel` ->
  `applet.plasmoid.configuration` by `pluginName` (`appletConfig()` in `main.qml`) and written
  with `writeConfig()`; the panel's own keys go through `Plasmoid.configuration`, and the
  height must also be set on `panel.thickness` (`panelRoot.panel.thickness`) to take effect.
- Never name a property of that Window `height` or `width`: it collides with Window's own and
  the containment silently fails to load - the whole panel disappears. That is why the panel
  height in it is `panelHeight`. `PlasmaCore.Action { separator: true }` does not exist and has
  the same effect (no separators in the containment's actions).
- `startCentred` moves Start and the task buttons to the middle of the panel (Windows 11 only:
  Windows 10 has Start at the left), the tray, clock and show-desktop staying at its right;
  XP, 7 and 10 keep it at the left, and
  `apply.panel.startCentred` in `styles/*.json` writes the default. The shift is margins in the
  layout, not spacer applets (`org.kde.plasma.spacer` is not installed on a minimal Kubuntu):
  `panelLayout` in `main.qml` gives the first item a left margin of `(width - group) / 2` and
  the item after `seventasks` the rest of the slack, and the trailing `lastSpacer` gives up
  exactly that much. Slack and the group's width are computed from the children's widths only,
  never from `x` or `lastSpacer`'s width: both already include the margins, the result feeds
  back into a GridLayout polish loop and the tray is pushed off the screen. Indices are the
  containers' `appletIndex`, not positions in `currentLayout.children` (the Repeater is a child
  too). Centring only when Start is the
  first item; the right margin is set in every style, and the same margin is what puts XP's
  notification area and clock at the right edge instead of right after the task buttons.
- The tray's hidden area has two behaviours: Plasma's popup above the tray (Windows 7+), and
  XP's, where the icons come out in the panel itself. The key is `hiddenArea`
  ("popup"/"panel") in the tray's `main.xml`, written by `apply.tray.hiddenArea`.
- Hidden icons cannot be in the panel row and in the popup's grid at once: each creates its own
  delegate for the same applet and the popup then comes up empty until the shell restarts. That
  is why `HiddenItemsView` returns false for every row while `hiddenArea` is "panel" (the panel
  row shows them then - `shownItemsModel` takes Passive items while `inlineExpanded`), and why
  the arrow takes its count from `hiddenCheckModel` in XP's mode: the popup's grid is empty
  there on purpose.
- "Hide inactive icons" in the taskbar settings is Plasma's `showAllItems` inverted; "Show the
  Show Desktop button" is `showDesktopButton` on the panel, which only hides that applet's
  container (it stays in the layout, so the order is kept).
- "Notification Area Icons" (`NotificationSettings.qml` in the tray package) is Windows' window
  for the icons of the notification area: every item with hide-when-inactive / always hide /
  always show, which are the tray's `hiddenItems` and `shownItems`. It opens from the Customize…
  link of the hidden-icons popup and from the tray's own right-click menu (that is the XP path).
  Its two lists must be `property list<string>`, not `property var`: an empty JavaScript array
  does not convert into an empty `QStringList`, so clearing them would silently do nothing -
  which is what Restore defaults and removing the last item need.
- The Customize… link used to open the tray's KCM page; `ExpandedRepresentation` now emits
  `customizeRequested()` for it when no applet of the tray is expanded, and `main.qml` (which
  owns the ExpandedRepresentation instance) shows our window.
- The panel's menu (T03) is Windows' taskbar menu: Show desktop, Task manager, Lock the taskbar
  and the window with the options, with `PlasmaCore.Action { isSeparator: true }` between them
  (`separator: true` does not exist). The names follow `Style.family`: XP and 7 say "Свойства",
  10 and 11 "Параметры панели задач", 7's task manager is "Запустить диспетчер задач".
- "Lock the taskbar" is Plasma's immutability on the containment (`Plasmoid.immutability`), which
  takes Plasma's own "Add or Manage Widgets…" and "Open Panel Configuration" out of the menu, plus
  it on every widget (`Plasmoid.applets`): libplasma asks the *corona* for a widget's immutability,
  not its containment (`Applet::immutability()`), so a locked panel still offers each widget's
  "Configure …" otherwise. Plasma's own item for the widget under the cursor - "Настроить виджет
  «SevenTasks»…" - is the applet's `internalAction("configure")`, and libplasma keeps it visible on
  a locked widget: it asks `KAuthorized::authorize("plasma/allow_configure_when_locked")`, which
  allows configuring while locked by default. Worse, on every immutability change
  `flushPendingConstraints()` writes that action's `visible` itself, so a QML `Binding` on it holds
  at shell start and is destroyed on the first toggle. The task manager hides it in
  `updateConfigureAction()`, called from `Component.onCompleted` and from the `immutabilityChanged`
  of both the applet and its containment (that signal comes *after* the write).
- A widget's own `Plasmoid.contextualActions` are the same list in the panel menu. The task manager
  has none: its six old items (task manager, labels, the Start menu's search box, three heights)
  repeated T03's menu and the settings window and were English, so T03 removed them, with
  `panelScript()` and the executable data source only they used.
- `Plasmoid.contextualActions: condition ? [] : [ ... ]` does not parse; gate each action with
  `visible` instead (or the whole applet fails to load).
- The VM's tray is the base ATP build: only its `package/` (QML and config) is ours, so
  `rsync .../systemtray/package/ /usr/share/plasma/plasmoids/io.gitgud.wackyideas.systemtray/`
  and a plasmashell restart is enough to try a QML change. A new key in `main.xml` is read from
  the file; the C++ side needs a full build only if it reads the key itself.
- The stand scene `taskbar-settings` (`tools/vm/scenes.py`) right-clicks the empty panel and
  presses Up once, then Enter: with the taskbar locked (the styles' default) our item is the last
  one in the menu - Plasma's "Open Panel Configuration" is hidden. It used to press `t`, the
  mnemonic Qt gave "Taskbar settings…" while the interface was English; once the menu is
  translated (`Свойства` / `Параметры панели задач`) `t` picks another item.
- The tray's `RangeError: Maximum call stack size exceeded` on Plasma 6.8 is **not** from our
  main.qml: a pristine upstream copy of it (gitgud wackyideas/aerothemeplasma, Plasma/6.8) shows
  it too, and it seemed to go away when the `tasksGrid` `GridView` was taken out - a minimal
  `GridView` (no Layout properties, fixed size, empty model) in its place brought it back, a
  plain `Item` did not; that was a change of timing, not the cause. Sorting, the filters and
  `onChanged`'s `invalidateFilter()` were each ruled out by hand. Resolved in T00 round 3 -
  see below.
- Elaborated on 03.12 (T00, round 2): it is **not** the panel's layout either. With
  `panelLayout` returning zero margins, with the tray's `Layout.minimumWidth` fixed, with
  `mainLayout` turned from a `GridLayout` into an `Item`, with Plasma's own `icontasks` or a
  non-filling `minimizeall` in place of `seventasks` - still 2 `RangeError` per shell start
  (style 7). Not the model (`Plasmoid.systemTrayModel` directly), not the delegate (a bare
  `Rectangle`), not `activeModel.sort()`. The claim that the error goes away once the
  `GridView`'s `cellWidth`, `cellHeight`, `implicitWidth` and `implicitHeight` are all constant
  did **not** reproduce for the reviewer (all four constant: still 2), so "a Qt `GridView`
  bug, rewrite the strip on `Flow`" is unproven. Find the recursion from a backtrace before
  changing the tray's layout: attach gdb to plasmashell and break on
  `QV4::ExecutionEngine::throwRangeError`.
- Found on 03.12 (T00, round 3), and the `GridView` had nothing to do with it: the popup
  `PlasmaCore.Dialog` of the tray positions itself in `setDialogPosition()`, which assigns `y`,
  and `onYChanged` calls `setDialogPosition()` again. At shell start the dialog is still 1x1 at
  0,0, so `y = 0 - 1 - 10 = -11` and the top-edge clamp moves it to 10: two assignments per
  call, each emitting `yChanged`, and `firstTimePopup` is set only after the call - the cycle
  never settles (1054 `QWindow::setY` calls, then `RangeError`). Fixed with a re-entrancy flag
  in `setDialogPosition()` (`295d537`); upstream has the same code. To see such a stack: run
  plasmashell under gdb from a systemd drop-in, `set breakpoint pending on` before the break on
  `QV4::ExecutionEngine::throwRangeError(QString const&)`, and set
  `Environment=QV4_FORCE_INTERPRETER=1` - with the JIT on, gdb stops unwinding at the first
  compiled JS frame and the backtrace is 11 frames of nothing.
- Our second proxy on `Plasmoid.systemTrayModel` (`hiddenCheckModel`) costs a
  `QML KSortFilterProxyModel: Binding loop detected for property "sourceModel"` and a
  `TypeError: Cannot read property '<applet id>' of undefined` per icon in `getItemOrder()`
  (there `orderObject` is still `undefined`: `property var orderObject: {}` is read as an empty
  block, not an object). Count the hidden items without a second proxy if it is touched.
- A C++ method our QML calls must be `Q_INVOKABLE`: `Positioner::loadAndApplyPositionsConfig`
  was not, so `FolderView.qml` failed at every shell start and the desktop never re-applied its
  saved icon positions.
- The taskbar's position (TB-012) is the **panel view's** location, not the applet's:
  `Plasmoid.location` is read-only in QML (`Plasma::Applet::location` has no WRITE), while
  `root.panel` (the shell's `PanelView`, a `PlasmaQuick::ContainmentView`) has a writable
  `location` - `panelRoot.panel.location = PlasmaCore.Types.TopEdge` moves the panel at once and
  libplasma keeps it in the appletsrc (a shell restart stays on that edge). The taskbar settings
  window does exactly that; `panels()[0].location = "top"` in a desktop script is the same call.
  The enum starts at `Floating = 0` (`Desktop 1`, `TopEdge 3`, `BottomEdge 4`, `LeftEdge 5`,
  `RightEdge 6`), so debug logs of `Plasmoid.location` print 5 for a left panel.
- `Plasmoid.containment.thickness` reads **undefined** in the SevenStart applets (the > 0 guard
  in `CompactRepresentation.qml` hides it and falls back to 40). A dialog that has to know the
  panel's thickness takes the Start button's side across the panel instead:
  `button.width` on a left/right panel, `button.height` on a top/bottom one. A NaN there is
  silent - the dialog is left to KWin, which clamps it to the screen's edge, so the menu opens
  *over* the panel instead of beside it.
- Windows' "Use small taskbar buttons" (TB-015) is a panel thickness (`smallButtons` in the
  panel's config, read by `main.qml`): 10 goes 40 -> 30, 11 48 -> 40, at once, no logout, and
  the bar is held at that height while the switch is on (`Connections` on the view's
  `thicknessChanged` - a style's `apply.panel.height` would otherwise raise it again). The task
  buttons' **icons** stay 24 px: `Task.qml` returns 24 whenever `flatButtons` is set (10/11)
  before it looks at the height, and it is in `tools/protected-taskbar.txt`.
- At a shell start the containment asks for AutoHide before the panel view is exposed;
  `PanelView` makes its screen edge then and never again, and the panel then stays out for the
  whole session (and can even stop hiding after a hover). Ask `root.panel.restoreAutoHide()`
  again for a few seconds after the switch - T63, `f806673`.
- `PanelView` moves a press inside the shell's `Panel.qml` `left/rightPadding` further into the
  panel; hover is not moved, so a thing at the panel's end lights up but cannot be clicked. The
  paddings along the panel are 0 for that reason (T63, Show Desktop).
- A `Loader` makes its item even while `visible: false`: the Windows 7 orb in SevenStart was
  created in 10 too and drew over the four squares as a floating 30 px button. Use `active:`,
  not only `visible:`, for a Loader whose item draws a window of its own (T63, `27468817`).

## Taskbar search and Task View (T42)

- They are part of the panel containment, not a widget: `TaskbarSearchPane.qml` is drawn
  into the space the panel reserves with a right margin on Start's own cell
  (`taskbarPaneMargin` in the panel's `main.qml`), so every other widget keeps its place,
  and the pane follows Start wherever the person moves it. A widget of its own would need an
  `addWidget` in every panel that already exists (the shell's `layout.js` runs only when a
  panel is made), and could be removed by the person, which Windows' taskbar does not allow.
- The pane is declared **before** the GridLayout: the containers' `Layout.rightMargin` reads
  its `implicitWidth`, and a binding that reads an id created later comes out empty at the
  panel's first layout. It carries `z: 1` so it still paints over the applets.
- Windows 10's three search choices are flat items in the panel's menu: Plasma's panel menu
  is a QMenu built from `PlasmaCore.Action`s, and QML cannot make a QMenu to hang under one
  of them (`PlasmaCore.Action.menu` is a QMenu; QML has no QMenu type, and the private
  QMenu component in `org.kde.plasma.core` exposes no `addAction`). Do not spend time on a
  real submenu - the report of T42 names this difference.
- A `const` inside a QML function shadows a property of the same name for the **whole**
  function (temporal dead zone): `const search = Plasmoid.configuration.taskbarSearch;`
  later in `reload()` made an earlier `search = ...` throw `ReferenceError: search is not
  defined`, and the settings window then never showed (`visible = true` was never reached).
  Name such locals differently (`searchKey`).
- KWin's "Overview" (Meta+W) and "Grid View" (Meta+G) do open on the stand since T47, and
  Alt+Tab shows its thumbnails: they are QML effects and need a GL compositor. With the old
  plain `virtio-vga` they were drawn by nothing at all - `invokeShortcut Overview` returned
  success, the effect was loaded, and no frame appeared (C++ effects such as `view_zoom_in`
  did work then). That is also why the Task View button's effect cannot be shown without GL.
  The scenes are `task-view`, `grid-view` and `window-switcher`.
- Restarting plasmashell over ssh can start it without the session's
  `PLASMA_DEFAULT_SHELL`: the shell then falls back to `org.kde.plasma.desktop`, which
  **rewrites the panel in `appletsrc` as Plasma's own default panel** (digitalclock,
  kickoff, icontasks...) and the ATP panel is gone. Check
  `/proc/$(pgrep -x plasmashell)/environ` and the panel's `plugin=` before blaming the
  panel's QML. A reboot does not bring the old panel back; recreate it with the layout
  (`new Panel("io.gitgud.wackyideas.panel")` and `addWidget`) or from a fresh session.
  A QML-only change needs the shell restarted to be seen at all: the running plasmashell
  is not a child of `plasma-plasmashell.service` (`systemctl --user restart` starts a second
  instance that exits at once, PID unchanged, old QML still on screen). The way that works
  is `killall plasmashell`, then `systemctl --user set-environment
  PLASMA_DEFAULT_SHELL=io.gitgud.wackyideas.desktop` and `systemctl --user restart
  plasma-plasmashell.service` (T51).
- `panelcheck.py` compares the bottom 50 px of the `explorer` scene, which includes 20 px
  above the panel. On 07.12 the stand's screendumps returned stale frames there: the
  explorer shot kept a Dolphin window at full height (and the panel from an older style),
  so all five styles reported CHANGED although the panel itself was fine. A click on the
  panel (opening and closing its menu) forces the frame; a pointer move does not. Before
  trusting a panelcheck number, look at the style's `explorer.png` - the window must end
  above the strip.
