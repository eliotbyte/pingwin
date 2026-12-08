# The Start menu's settings, layouts and places

## Start menu settings (T27)

- The settings window lives in the panel containment, and an applet cannot
  reach the containment's QML object (`Plasmoid.containment` is the C++
  `Plasma::Containment`). The panel's applet container therefore hands its root
  item to every applet (`root.registerPanelApplet(applet)` →
  `applet.setPanelSettingsHost(root)` in the container's `onAppletChanged`
  and `Component.onCompleted`), and SevenStart's right-click menu calls
  `appletRoot.openStartProperties()`; the panel then runs
  `settingsDialog.reload(true)` and shows the window. `reload()` without the
  flag opens the taskbar page (the panel's own menu item).
- `reload(startPage)` passes the page to the views: the classic one reads
  `dialog.startPage` in its `sync()` (it also resets the tab on every open), the
  10/11 one has `selectTab(index)` and a `TabBar`; a view without those methods
  gets neither, so `TaskbarSettingsDialog` calls them after a reload.
- A `QQC2.RadioButton` with a custom `contentItem` in the classic sheet took no
  click at all (the label overlapped the indicator whatever the size, and the
  same code as a checkbox worked). "Large icons / Small icons" is therefore
  drawn by hand (an `Item` with a `Row` and a `MouseArea` filling it); keep it
  that way for a new radio in that window.
- `Plasmoid.configuration` does return main.xml's defaults for a new key, but
  only after plasmashell is restarted - `aeroshell-style apply` reloads the
  theme without recreating the applets. The menus still read the keys through
  applet properties (`startLargeIcons: ... !== false`, a numeric fallback for
  `startRecentCount`), so an old configuration can never turn a switch into
  "false" by accident.
- The property sheet's Apply button sits at a different y after the panel's
  height changes (XP's bar is 30 px in some runs, 40 in others); a click at the
  previous place lands under the window, closes it, and looks like "Apply wrote
  nothing". Take a shot before clicking there.

## Start menu layouts (T28)

- The menu's layout is `startLayout` in SevenStart's `main.xml`: `auto` (the style's own,
  the default), `xp`, `seven`, `ten`, `eleven`. `CompactRepresentation.qml` picks the menu by
  it (`styleLayout` + `startLayout`); the **button** stays the style's own (ST-017), so in XP
  the green "start" opens the 10 menu when the layout says so.
- XP's own button toggles its own menu inside `XpStart.qml` (a protected file). When the
  layout is another one, `CompactRepresentation` therefore puts a `MouseArea` over it that
  takes the left click (and the right one: the same `StartMenu`), so the chosen layout opens.
  XP's `XpStartMenu` is instantiated by `CompactRepresentation` for the case "layout xp, style
  not XP"; `button: root` places it.
- Every style describes the colours of **all four** layouts in its `colour.derived`
  (`start.*` for 10's menu, `start.xp.*`, `start.seven.*`, `start.eleven.*`); a style that
  leaves them out logs `Unable to assign [undefined] to QColor`. XP, 7 and 11 used to hold
  the 10 menu's dark numbers (T31, to avoid that warning); since T28 they are their own
  (Luna cream, Aero glass, Win11 grey), which is what "the 10 layout in XP" draws.
- The 7 dash is drawn from its own theme SVG art (`svgs/background.svg`, `svgs/dialog.svgz`
  as `customImagePath`, `menuitem.svg` hover). That art belongs to the 7 style alone: in
  another style `windowFill` / a flat rectangle inside `backgroundRect` fills the menu with
  `start.seven.window` / `start.seven.panel`, otherwise the menu was 7's white glass with the
  style's light text on it (invisible).
- Stand: the scenes `start-xp`, `start-seven`, `start-ten`, `start-eleven` write the key with
  a desktop script and restart plasmashell - a desktop script's `writeConfig` does not reach
  the running applet's `Plasmoid.configuration` (the settings window's does, that is the same
  `KConfigPropertyMap`, so the switch applies at once there). `tools/vm/layoutsheet.py` builds
  the 5 styles x 4 layouts sheet.
- Two traps in that stand tooling: `systemctl --user restart plasma-plasmashell` counts against
  systemd's start limit - a run of 20 layout switches ends with "start request repeated too
  quickly" and a dead shell, so `reset-failed` first; and after a restart the PlasmaShell
  object answers `evaluateScript` only 20-50 s later, so `wait_plasma()` polls until it does
  instead of sleeping a fixed 8 s.
- The layout list on the Start menu page has its own row (label + list + a drawn scheme of the
  layout, `StartLayoutPreview.qml`). Keep it to one row: the 10/11 page already fills a 768 px
  screen, and a line above the list pushed "Restore defaults" off the bottom.

## Classic Start menu (T29)

- `ClassicStartMenu.qml` is the single-column "classic" layout (`startLayout: "classic"`);
  `ClassicSubMenu.qml` is one cascade, `ClassicMenuRow.qml` one row. Colours are the style's
  `start.menu.*`, with `start.menu.highlightText`, `start.menu.band` and `start.menu.bandText`
  added to every `styles/*.json` for the highlighted row and the left band.
- A `PlasmaCore.Dialog`'s default property is `mainItem`, so a `TextMetrics`, `Timer` or
  `Component` written directly inside it is taken for the main item and fails with "Cannot
  assign object of type ... to property of type QQuickItem*". They go inside `mainItem`.
- A dialog's size comes from its own `width`/`height`, not from the main item's implicit size:
  with only `implicitWidth`/`implicitHeight` the window stays 1x1 ("trying to show an empty
  dialog"). XpStartMenu's fixed-size rectangle only looks like the opposite.
- A Wayland window is placed from the client when it appears; a later move of a `PlasmaCore.
  Dialog` never reaches the shell. The cascade therefore sets its size and place before
  `visible = true` and nudges `place()` once 150 ms later - setting `x`/`y` afterwards alone
  does nothing, and PlasmaQuick's `popupPosition` is only applied to dialogs with a layout.
- A cascade must not take the keyboard: activating its window makes the level above lose
  focus, and (even with the row as `visualParent`) the menu then closes on Wayland. The menu
  that has focus keeps it and passes every key to `deepestMenu()`, which ends at the last
  level opened; `requestActivate()` is not called on the cascades.
- "Programs" is `Kicker.RootModel { flat: false; showAllApps: false; showTopLevelItems: true }`:
  the rows are the application menu's groups (Графика, Интернет, ...), each with its own child
  model from `modelForRow()`; a child model is an `AppsModel` and its `trigger(row, "", null)`
  starts the program (with `showAllApps: true` the model also has "Все приложения" and an empty
  separator row at the top).
- `TaskbarSettingsDialog.reload()` keeps its own whitelist of layout ids; a new layout has to
  be added there as well as to `layouts`/`CompactRepresentation`, or opening the settings
  window and pressing Apply quietly writes `auto` back.

## Start menu places and the Start button's picture (T30)

- The eight places of ST-018 (`documents`, `pictures`, `music`, `downloads`, `computer`,
  `controlpanel`, `network`, `run`) are one key of SevenStart's, `startPlaces`, a StringList
  of `id=mode` entries with the modes `link`, `menu`, `hidden`. The list itself, its labels,
  icons and targets are `main.qml`'s `startPlaceList` / `startPlace()` / `startPlaceMode()`;
  **the ids are the interface**: the settings window (`TaskbarSettingsDialog.startPlaces`,
  its own `defaultPlaceMode()`) holds a second copy of the labels and of the per-style
  defaults, because it lives in the panel's package and cannot import a file of another one.
  A new place has to be added in both, or the window writes modes for an id the menus do not
  know.
- A place the key does not name keeps its style's default, so a profile that never touched
  the setting looks exactly as before (STY-022, QUIET); "Restore defaults" **empties** the
  key instead of writing today's defaults into it, so the next style still decides. The
  defaults per style are what each layout drew before T30: XP all of its column (including
  `run`), 7 without `run` (it has no "Run..." there), 10 its two folders and its settings,
  11 nothing (its folder row is new and off until asked for).
- `PlacesMenu.qml` is one window per level; a folder row opens the next level. Three traps,
  each cost a run on the stand:
  - a `PlasmaCore.Dialog`'s default property takes **items only**: the `FolderModel`, the
    `Connections` and the `Component` of a level have to be inside `mainItem`, or the file
    fails with "Cannot assign object of type ... to property of type QQuickItem*".
  - a QML file cannot instantiate itself in a `Component` ("PlacesMenu is instantiated
    recursively"): the next level comes from `Qt.createComponent(Qt.resolvedUrl(...))` at run
    time.
  - a Wayland window keeps the place and the size it *appeared* with, and a client's later
    move is only a hint the shell ignores. So the level is created hidden, the opener sets
    its colours, its row height and its anchor row on it, and `revealIfListed()` shows it once
    the folder's listing is in (`Folder.FolderModel.Ready`/`Canceled`, plus a 700 ms fallback
    timer) - with its real height, and `place()` having run just before `visible = true`.
    Showing it at creation gave a one-row-high window at 0,0 that never moved.
  - the level is placed from `anchorItem`, **not** `visualParent`: with a visualParent
    PlasmaQuick positions the dialog itself, and in the 7 dash and the 10 strip its answer put
    the level over the menu's own list instead of at the row's right end.
  - while a level is open the Start menu that opened it must not treat the level's click as a
    click outside itself: the level sets `owner.hideOnWindowDeactivate = false` before it
    shows and puts it back in `closeAll()`. Each menu re-arms its own
    `hideOnWindowDeactivate = true` when it opens - without that the menu stops closing on a
    click on the desktop after the first cascade.
- `Folder.FolderModel` (the desktop containment's plugin, `io.gitgud.wackyideas.
  desktopcontainment.folder`) is the only directory model in QML here. Its `Status` is a
  `Q_ENUM`, its role enums are **not**: read the roles in a delegate (`model.isDir`,
  `model.url`, `model.display`), never as `FolderModel.UrlRole`. It has no `count` property -
  `rowCount()` - and no count signal: the level counts rows in `onRowsInserted` /
  `onRowsRemoved` / `onModelReset` / `onStatusChanged` (its `Ready` arrives before the rows do,
  so the count is taken again on every insert).
- The 10/11 settings page scrolls now (`Flickable` + `QQC2.ScrollBar.vertical: QQC2.ScrollBar
  {}`): the Start page carries the folders and the button, and the rows no longer fit 768 px.
  `ScrollView` with the *attached* `ScrollBar` put the bar at the page's left edge; the
  Flickable's content also has to be `Kirigami.Units.smallSpacing * 2` narrower than the
  flickable, or the lists end under the bar.
- "Своя картинка" uses `QtQuick.Dialogs.FileDialog` (the portal's own picker). It could not be
  clicked on the stand - the scenes write `customButtonImage` through the applet's config map
  instead - so whether the picker comes up in the session is unchecked.
- The stand's `PLACE_ROW` in `scenes.py` holds where the first place of each style's own menu
  is: XP and 7 at the top of their columns, 10 after opening its "≡" strip, 11 in the row of
  folders at the foot of the window.
- The picture of the user's own **replaces** the style's face (`hasCustomButton` in
  `CompactRepresentation.qml` hides XpStart, the 7 orb Loader and the four squares). Drawn
  over the face instead, XP showed the Luna flag on one side of a picture that is not the
  button's shape and the tail of the "start" label on the other; the picture's own MouseArea
  opens the menu, so a hidden XP button still answers a click (it goes through `showMenu()`,
  which makes the XP menu of `XpStartMenu.qml` itself).
- The 10/11 settings window has two tabs since T30 ("Панель задач", "Меню «Пуск»") and its
  TabBar answers no `Ctrl+Tab`: the stand's `taskbar-settings-start` clicks the second tab
  there, while XP and 7 keep the key. Both styles' windows are placed by KWin at the same
  spot, the tab's click at (566, 66).
- `open_place_row` moves the pointer off the row before the shot: a place row shows its tool
  tip, and in 7's dash it covered the cascade's own rows. The classic scene walks the column
  with the keyboard at 0.25 s per key: at 0.15 s Qt dropped one and the menu stopped on
  "Настройка" instead of "Документы".
