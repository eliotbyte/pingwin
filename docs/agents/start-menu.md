# The Start menu and its button

## XP Start menu

- `CompactRepresentation.qml` imports `aeroshell.components` and uses its `StartButton` for the
  7 orb. That module ships with the 6.8 workspace only: on Plasma 6.6 the whole SevenStart
  applet fails to load ("module aeroshell.components is not installed") and the panel shows a
  placeholder instead of the XP button. In the 6.6 VM the import and the StartButton block are
  commented out by hand; a real fix is to vendor the component or guard it per version.
- The XP face of Start is `XpStart.qml`: the Luna button art is the three `Window::StartButton`
  frames from `luna.msstyles` (`contents/ui/images/start-*.png`, 99x33, BorderImage), with the
  flag of explorer.exe **BITMAP 143** (25x20, 32-bit, alpha in the fourth byte, not
  premultiplied - not the icon theme's `start-here`, which is a redrawing) 10 px from the left
  edge and vertically centred, and the italic "start" 36 px in (1 px after the flag, as XP has
  them). `tools/decorations/build_startbutton.py` writes those three PNGs from
  `research/xp/luna-blue/images/BLUE_STARTBUTTON_BMP.png`; `tools/decorations/build_startflag.py`
  writes `images/flag*.png` from `research/xp/assets/explorer/143.png`: `flag.png` is the bitmap
  itself (pixel for pixel), and @1.25x/@1.5x/@2x are its panes traced and drawn again at that
  size - XP has no larger copy of this drawing (shell32/msgina/logonui have none; winbrand's
  275x174 logo is a different, glossy 3D one), so a screen ratio is never a blow-up of the
  25x20 raster. `tools/vm/flagcheck.py NAME` checks the flag on the stand against the bitmap
  (0 differing pixels at 100 %, and at 200 %).
- **`Screen.devicePixelRatio` lies on this stand**: at a 125 % scale (a 1093 px logical screen)
  it says 2 while the panel is drawn at 1.25, so a @2x flag was squeezed into half its pixels
  and the flag came out soft. Read the ratio from the window - `root.Window.window.devicePixelRatio`,
  as `Panel.qml` and `FolderItemDelegate.qml` do - and give the Image its raster's size in device
  pixels divided by the ratio (`Math.round(25 * ratio) / ratio`), so the raster is drawn one
  pixel to one. At 125 % the panel's own 30 px button sits at a fractional device y, hence
  `snapped()` in `XpStart.qml`; 200 % is exact either way.
- "Flag only" (T45) is the same Luna face cut down to 6 + 25 + 52 px with the flag centred,
  written by the settings window's "Start button" group into SevenStart's `startButtonFace`
  ("label" is Windows' own, with the word). It reaches the button as `startButtonFlagOnly`.
- Since T16 the word is `i18nc("Label of the Windows XP Start button, lowercase as in Windows",
  "start")` (Windows' explorer.exe string 578; Russian `пуск`) and the button's width follows it,
  as in Windows: the BorderImage keeps the theme's `SIZINGMARGINS` 6 px left and 52 right and
  stretches the middle, and `buttonWidth` is 55 px of padding plus a `TextMetrics` advance. **Qt's
  advance is not `QFontMetricsF`'s**: there is no real bold Franklin Gothic, so the synthetic bold
  is in it (about a pixel a letter), and English "start" advances 44 px where `QFontMetricsF` on
  the host says 38 - that is why the padding is 55 and not the theme's 59. **English "start" must
  keep the picture's 99 px**: the accepted `panel-xp-*` goldens are shot with it. The width reaches
  the applet through `startWidth` in `CompactRepresentation.qml` (its `Layout.minimumWidth` and
  `maximumWidth`), so the task buttons shift by the difference; `panelcheck.py` then reports the
  XP strips as CHANGED (about 2 %, the button and the shifted first task), which is expected here
  and only here.
- Luna's `StartButton` bitmap is a copy of the taskbar: its **last two rows are the blue strip
  below the button**, not the button. Drawn as they come, they put a 2 px panel-coloured fringe
  under the green face and it stopped 2 px above the screen's bottom edge (T35, the corner click
  of Fitts' law). The generator continues the face's own bottom edge (dimmed twice) into those
  rows; the button then fills the panel down to the screen's edge. Look for such a gap in the
  art, not in the panel's margins: SevenStart declares `CanFillArea`, so its container gets no
  top/bottom margin at all (`getMargins()` in the panel's `main.qml` returns 0).
- The 7 orb is behind a `Loader`: `OrbButton.qml` wraps `AeroShellComponents.StartButton` (the
  6.8 workspace module) and `OrbFallback.qml` draws `orbs/orb.png` (three 54 px frames) on
  6.6/6.7. `MenuRepresentation.qml` sets its 6.8-only `customImagePath` inside the existing
  `Component.onCompleted` with try/catch - a second `Component.onCompleted` on the same object
  is a QML error ("Property value set multiple times").
- The orb's frame is the **texture's own 54 px** at a 40 px panel (T36): Windows 7 draws
  `explorer.exe` 6801 1:1 on its 40 px taskbar, and the sphere in that frame is 38 px (36 px
  of solid core), i.e. almost the panel's height. `buttonWidthOverride` is therefore 1.35 x the
  panel's thickness, not 1.25: at 50 the 54 px texture was resampled to 0.93 and the sphere
  came out 35-36 px and soft (measured on the `explorer` shot: 2.6 % of the taskbar strip
  differs from the old golden). The frame is drawn 1:1 - check it by looking for an exact
  pixel match of the 54x54 frame in the shot, and remember the orb shows frame 2 (pressed)
  while the Start menu is open, frame 0 otherwise. The glow of frames 1 and 2 sticks out
  above and below the panel and the panel view clips it; frame 0's own alpha starts at row 8,
  so the sphere itself is fully on the panel.
- `OrbFallback` (6.6/6.7, and whenever `aeroshell.components` is missing) draws the same
  frame square and 1:1: its three 54 px frames used to be stretched over the panel's height
  (54x40 each), which squashed the sphere. The frame is centred on the panel with
  `(parent.height - frame) / 2`, as the workspace's StartButton centres it.
- The 6.6 patch `tools/vm/patches/sevenstart-win-start-plasma6.6.patch` is **stale** in this
  area: it still writes `buttonWidthOverride` = the panel's thickness (and its comment speaks
  of the old 1.25), so the `kubuntu-26.04` stand shows the orb at 40 px whatever this tree
  says. Regenerate it from the current `CompactRepresentation.qml` when that VM is next used.
- `OrbButton` must give its own implicit size (`implicitWidth/Height: button.implicitWidth`):
  the applet's `Layout.minimumWidth` is the Loader's implicit width, and a bare `Item` around
  the StartButton leaves it 0, so the applet is 0 px wide, the orb is drawn centred on a point
  off the left edge and a click at the panel's left end misses it. Give the orb its size from
  the panel (`Plasmoid.containment.thickness`), not from its own height - the height comes back
  from the applet's layout and Qt reports a `scaledWidth` binding loop in the StartButton.

## Windows 10 Start menu (T09)

- `Win10StartMenu.qml` is 10's menu and `Win11StartMenu.qml` 11's (the old
  `WinStartMenu.qml`); `CompactRepresentation.qml` picks one by `Style.family`. Both are copied
  to the VM by `setup-atp.sh` (`Win*StartMenu.qml`).
- `tools/vm/patches/sevenstart-win-start-plasma6.6.patch` has to be cut against **upstream after
  `sevenstart-xp-plasma6.6.patch`**, not against raw upstream: setup applies the XP patch first,
  and a diff from raw upstream then fails with "2 out of 2 hunks FAILED" (a stale patch made T09
  look broken before it started). Rebuild: take upstream's `CompactRepresentation.qml`, apply the
  XP patch, `diff -u` that to ours, labels `a/CompactRepresentation.qml` and
  `b/CompactRepresentation.qml`.
- **QMP's usb-tablet moves do deliver hover** on the stands: checked on neon-6.8b (T64 round 2),
  a `qmp.py` `move` onto the 10 strip opened it and a move off folded it. A hover is tested by
  moving, then pausing longer than the item's timer; the older note here that moves leave
  `HoverHandler`/`hoverEnabled` alone was wrong, and it kept hover off the stand for two rounds.
  Windows' Start settings (sections on and off) live in the applet's own General group
  (`startShowFavorites`/`startShowRecent`/`startShowAllApps`).
- The search results are grouped by **runner id**, as Windows 10 groups them: a
  `Kicker.RunnerModel { mergeResults: false; runners: ["krunner_services", ...] }` gives the
  rows of exactly those runners, so one model per group (`Instantiator` in
  `Win10StartMenu.qml`) makes the group known without looking at the data. Do not group by a
  runner's name: `RunnerMatchesModel.name` is `AbstractRunner::name()`, an English string
  ("System Settings", "RecentDocuments"), untranslated on a Russian system; the id
  (`m_runnerId`) is private and not exposed to QML.
- Those models are created on the first query after a shell start (each builds its own
  `KRunner::RunnerManager`), so `start-search` needs about a second before the groups fill;
  the merged "best match" model was one manager more and came a second later than the groups,
  which is why "Лучшее соответствие" is now the first row of the first group instead.

## Windows 11 Start menu (T10)

- `Win11StartMenu.qml` is 11's menu: the search pill on top, the "Закреплено" grid (6 cells of
  96x84 in the 576 px of content between the 32 px margins), "Рекомендуем" over
  `Kicker.RecentUsageModel`, and the 64 px strip with the user and the power flyout. "Все
  приложения" replaces the grid with the alphabetical list. The window is 640 wide and centred
  on the **screen**, with a 12 px gap above the taskbar (`place()`), not over the Start button.
  Its numbers and colours are constants at the top of the file; they come from
  `research/vm/win11/scenes/reference/start.png` (640x665 at 1024x768 over a 48 px taskbar).
- `RecentUsageModel` shows nothing with `shownItems: OnlyDocs` on the stand (no recorded usage):
  the enum is `AppsAndDocs`/`OnlyApps`/`OnlyDocs`/`OnlyFolders`, and `AppsAndDocs` at least
  lists the applications used. The row's second line is the model's `description` (Windows shows
  the app's own subtitle, and the "when" of a file), else "Недавно".
- A delegate's `model` in a ListView/GridView over a Kicker model is the row's roles, not the
  QAbstractItemModel: `model.trigger(index, "", null)` is `undefined` there and launching
  silently does nothing (the Win10 tiles had this too). Call the model the dialog holds:
  `menu.favorites.trigger(index, "", null)`, `recentDocs.trigger(...)`,
  `allApps.modelForRow(0).trigger(...)`. Check a launch on the stand by clicking an item and
  looking for the process - nothing is logged.
- `Win10StartMenu.qml`'s `AppRow` is used by three lists, so it takes the model that launches
  a row as `triggerModel` (they are not the same). A `KSortFilterProxyModel` has no `trigger`
  of its own: give it one that maps the row with `mapToSource(this.index(index, 0)).row` -
  the call works from QML (MenuRepresentation.qml's `FilteredModel` does the same).
- A QML function named `escape` is "Illegal method name" and takes the whole applet down
  (the error dialog says `Win11StartMenu.qml:NNN: illegal method name`).

## The right click menu of Start (T05)

- A QML `Menu` (`PlasmaComponents3.Menu`, Qt Quick Controls) opened from an item in the panel is
  **clipped to the panel window** - 40 px - and shows one row with a scrollbar. A menu that hangs
  off the panel has to be a `PlasmaCore.Dialog`, a window of its own (Plasma's own panel menus
  are dialogs for the same reason). `PlasmaComponents3.MenuItem` outside a Menu has no size at
  all (its background comes from the QMenu that lays it out), so the rows of such a dialog are
  ours: `StartMenuRow.qml` is a Rectangle + Label + MouseArea.
- A `PlasmaCore.Dialog` takes the size of its `mainItem`'s **implicit** size, once, when it is
  shown: a later change does not resize it, and the dialog's own `width`/`height` leaves the
  content at the default 200x300 with "QML Dialog: trying to show an empty dialog" in the
  journal. `backgroundHints` cannot be set in a binding to the **solid** variant
  (`PlasmaCore.Types` has no name for it and a number there is "unknown enumeration"): assign
  `backgroundHints = 2` in `Component.onCompleted`, as TasksMenu does. 2 is SolidBackground
  (`PlasmaQuick/plasmaquick/dialog.h`): the theme's own background **with its 4 px margins**.
  A dialog that paints its whole background itself (the Windows 10 Start menu, dark acrylic)
  keeps `backgroundHints: PlasmaCore.Types.NoBackground` and gets no frame; with 2 the light
  style 10 theme drew a light frame around it (T09 rework).
- A `Column`'s `implicitHeight` is only as fresh as its last layout pass, and a dialog that is
  hidden never gets one: the first right click after a shell start sized the menu from a stale
  0, so it came up as a 0-pixel window with "trying to show an empty dialog" in the journal
  (T05 rework). Sum the rows' `implicitHeight` in a function and give the `mainItem` that as
  its `implicitHeight` - a row's `implicitHeight` is a plain binding, so the sum is right
  before anything has been laid out. And no `anchors.fill` inside the `mainItem`: a child that
  fills a parent whose size comes from its children is "Possible anchor loop detected on fill"
  (18 of them per open); size the background with `width: item.width; height: item.height`.
- A second dialog takes the focus, and a dialog with `hideOnWindowDeactivate: true` closes on
  that - so the submenu of "Shut down or sign out" is a second window opened only after the menu
  stopped hiding itself (`hideOnWindowDeactivate = false`), and the flag goes back when it
  closes. Its y is clamped to the panel, or the last item hangs below the screen.
- Colours: `Kirigami.Theme` inside an applet is the **panel's** theme (white text in the 7
  style), and a PlasmaCore.Dialog's palette is the application's, not the Plasma theme's. The
  menu paints its own light background and black text, like the jump list (TasksMenu.qml).
- An applet in a panel takes the right click with a `MouseArea { acceptedButtons: Qt.RightButton }`
  over its representation, and the panel's own applet menu - Configure, the panel's items - does
  not appear at all. A `TapHandler` is no use there: `CompactRepresentation.qml` imports
  QtQuick 2.0, and "TapHandler is not a type" leaves the applet as its error icon.
- `Sessions.SessionManagement` (`org.kde.plasma.private.sessions`) gives `canLogout`,
  `canSuspend`, `canShutdown`, `canReboot` and the `request…()` calls the XP and 10/11 Start
  menus use. It can be a child of an `Item`, not of a `PlasmaCore.Dialog` (whose default
  property takes only QQuickItem) - a dialog of a dialog is the same: declare them as siblings.

## The program menu of Start (T54)

- The menu of a right click on a program is one window for the whole applet
  (`StartProgramMenu.qml`, made in `main.qml`), told `owner` (the Start menu it
  came out of), `theme` (that menu's colours), `host` (the applet, which does
  the pinning and the rest) and `info` (what the row is). The items per style
  are `code/programmenu.js`; the rows are drawn here, not by Plasma's menu.
- **7's dash keeps itself above its own menu**: both windows ask for
  "on top", KWin keeps the one that raised itself last, and `raise()` on the
  menu does not help - the menu stays behind the dash and the click that opened
  it is lost. The cure is `visualParent: <the row>` (set in `openFor` when the
  Start menu says `forceMenuAbove`), which makes PlasmaQuick give the menu the
  dash's window as its parent. PlasmaQuick then places the menu **itself** (above
  the row): the menu's own `x`/`y` are ignored, so every other layout keeps
  `visualParent` null and its place at the pointer.
- `PlasmaCore.Dialog` has **no `font`** property ("Cannot assign to non-existent
  property "font""): the font goes in a property of the menu (`menuFont`) that
  every row's `Text` uses. And on Qt 6.8 one object cannot take `font: ...` and
  `font.bold:` ("Property has already been assigned a value"); a file that fails
  to load takes the whole applet down with it ("Type ProgramProperties
  unavailable", no Start menu at all).
- "Дополнительно" opens its rows in a **second column of the same window**, sized
  when the window appears: a Wayland window keeps the size it appeared with, so a
  window that grew on the click would stay as it was.
- The scene of the stand clicks a program of the list, and **the list's rows
  move with what the person pinned**: XP's and 11's menus list only pinned
  programs, and the favourites live in KActivities **not** in the applet's
  `favoriteApps` key - a config write does not reach them, so the scene cannot
  pin anything by itself. Both scenes therefore open "Все программы" first and
  click its first row; 7's dash and 10's list have their frequently used rows
  anyway. For the same reason 7's dash needs a shell restart in the scene (a
  style changed at run time leaves it "empty", AGENTS' "Test VMs").
- The menu takes the keyboard (Down/Up walk the rows, Enter runs one, Right opens
  "Дополнительно", Esc closes): the stand has no hover, so this is also how the
  second column is photographed.

## The Start menu of 10: the strip, the list, the search (T64)

- The `Win10` icon theme's `*-symbolic` files are **colour** pictures (the B00merang pack
  stores a `data:image/png` inside the SVG), so `Kirigami.Icon` with `isMask` turned every strip
  icon into a solid white square. The four places Windows 10 draws itself are ours:
  `contents/pics/strip-{user,folder,pictures,settings,power}.svg`, white line art, drawn with
  an `Image`; places without one keep the theme's icon.
- The frequent blocks sit in the **header of the apps ListView** so they scroll with the
  letters. A `ListView` has no `implicitHeight`: a `Column` header came out 0 and the list
  started at the top. Give the header an `Item` with a height summed from its parts.
- 10 types a search into the **taskbar's box**: the panel sets `searchHost` on the Start applet
  when its pane is made, `Win10StartMenu` draws no field of its own for `"box"`, and the pane
  shows `plasmoidItem.startMenuWindow.query`. The menu still holds the keyboard focus and the
  `query`; the field is only a mirror.
- `PlasmaCore.Dialog` takes its size from `mainItem`'s: the window was 640 tall but the body
  (`mainItem`) still 600, so the menu drawn was 600. Change both.
- The strip folds itself: one `HoverHandler` on the whole rail (a `MouseArea` per row cannot see
  the pointer crossing from one row to the next, and the rail flickered shut), 500 ms to open and
  300 ms to fold, `pinned` for the "≡" button (also folded by Esc or a click on a place), and
  `hoverSuppressed` so a strip folded under the pointer does not open again until it leaves.
- Headings are `i18n()` with an **English** source (`Frequent`, `Start screen`); a Russian msgid
  stays Russian on an English system, as the file's older strings did.
