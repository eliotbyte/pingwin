# The desktop: menu, icons, wallpaper

## The desktop menu (T06)

- The right click on the empty desktop is **ours**: `FolderView.qml`'s MouseArea accepts
  `Qt.RightButton` when `dir.usedByContainment` and no icon is under the pointer, remembers the
  point, and opens `DesktopMenu.qml` when the button comes *up* (a menu opened from the press
  closes itself, T04). Plasma's `org.kde.contextmenu` containment action never sees the click, so
  "Enter edit mode" and the rest of its items are gone without patching plasma-workspace - the
  same way SevenStart takes the panel's right click (T05). The Menu key and Shift+F10 do the same
  from the keyboard, at the selected icon or the middle of the view.
- The rows are built when the menu opens (`DesktopMenu.qml`'s `build()`), not declared: XP has no
  "View" item at all and "Undo" comes and goes with the undo stack. Create them with
  `createObject(null)` and `addItem()`/`addMenu()` afterwards - with the Menu as the parent Qt
  prints "Created graphical object was not placed in the graphics scene" for every row, every
  time the menu is rebuilt.
- A `MenuItem` shows the widget style's own submenu arrow (`arrow`, a green icon in the XP icon
  theme) and its indicator; Windows draws neither, so `DesktopMenuItem.qml` sets
  `indicator: Item {}` and `arrow: Item {}` and draws the chevron itself.
- `Menu.popup(point)` does not put the menu's corner at the point: it comes up about ten pixels
  higher, which leaves the pointer on the first row - and a row under the pointer lights up and
  opens its submenu by itself, where Windows shows the menu with nothing lit until the pointer
  moves. Passing `point.y + 10` puts the pointer above the menu's edge.
- The clipboard of a file copied on the **desktop** holds `desktop:/name`, not a local URL.
  `KIO::link()` then makes a `.desktop` link pointing at `desktop:/name` named after that string.
  `FolderModel::pasteLink()` resolves such URLs (and the desktop as the destination) to local
  paths, and uses `KIO::linkAs()` with `"<name> - ярлык"` when the plain name is taken - Windows'
  "Paste shortcut" never overwrites the file with its shortcut.
- "Show desktop icons" (T06) is the containment's `showDesktopIcons` (`contents/config/main.xml`).
  `FolderView.iconsVisible` hides the icons by emptying the grid's model (`gridView.model =
  null`), not by hiding the view: the grid keeps the keyboard (Menu, Shift+F10, F5, Ctrl+V) and,
  with no item under the pointer, the right click is the empty desktop's own. Hiding the scroll
  area instead takes the keyboard away. The containment's config lives in
  `~/.config/plasma-io.gitgud.wackyideas.desktop-appletsrc`
  (`[Containments][1][General]`), not in `plasma-org.kde.plasma.desktop-appletsrc` - that one
  belongs to a plain Plasma desktop and is not the file the shell reads.
- `desktop-menu-view`'s pointer has to land in the middle of the first row: the menu asks for a
  popup at `y + 10` and Qt lifts it ~10 px more, so the row starts at `y + 12` and a pointer
  sent to `y + 12` sits on the border, lights nothing and opens no submenu (T06 round 3). Enter
  from above the edge (`y + 6`) and come down to `y + 24`.

- **The menu is a window of its own (T62)**: a `Menu` popup drawn in the desktop's window is
  part of that window, and KWin keeps the desktop under every other window - the menu went
  under the window beside it. `DesktopSubmenu.qml` is a `PlasmaCore.Dialog` holding the `Menu`;
  a popup is never wider than the window that holds it, so the window takes
  `menu.implicitWidth/implicitHeight` (correct only after the popup is open), and `fit()`
  resizes and re-places it - a plasma dialog moves by `x`/`y` after mapping, a plain Wayland
  window does not.
- **The menu inside that window must be `popupType: Popup.Item` (T62 round 2)**: with the
  default `Popup.Window` the menu is a window of its own, Wayland gives a popup window no
  keyboard, and Esc, the arrows and Enter reached nothing (`Keys`, `Shortcut` and
  `forceActiveFocus` on the dialog's mainItem all failed). As an item it holds the window's
  focus and Qt Quick Controls walks its rows: Up/Down, Enter, Right/Left, Esc (the submenu
  first, the menu after). Set `menu.currentIndex = -1` after opening, or the menu comes up
  with the last opening's row lit.
- **A submenu is a window of ours now (T77)**: Qt puts a cascading submenu's top at its row's
  top, and a popup window's place and size are the compositor's, which cuts the rows that do not
  fit above the work area (the "New" menu of T62 round 2; `margins` and a `y` in `onAboutToShow`
  change nothing, `QQuickMenuPositioner::reposition()` sets both). `DesktopSubmenu.addSubmenu()`
  makes another `DesktopSubmenu` - a window we place (`openBeside()`, and `fit()` lifts it whole
  above the panel) - and the row opens it itself (`submenuWindow`), with a `MouseArea` on such a
  row because Qt closes a whole menu whose triggered row has no `subMenu` of its own.
- **A menu and its submenu are two windows (T77)**: a click moves the active window between them,
  so `hideOnWindowDeactivate` is off and `checkDeactivated()` closes the menu only when neither
  of the two is active. `Window.activeWindow` is null inside these dialogs - use `owner`,
  `openSubmenu` and their `active`. The lift uses `Plasmoid.availableScreenRect`: Qt Quick's
  `desktopAvailableHeight` is the whole screen on Wayland, which has no work area.
- **Two menus at once (T77)**: the desktop's own menu and an icon's are separate windows, and a
  right click on the icon does not deactivate the menu over the desktop - `showMenu()` closes the
  desktop's menu and `FolderView.desktopMenuShown` closes the icon's.


## The desktop's own icons (T52)

- **A containment keeps its settings in its own group, an applet inside one under
  `[Configuration]`**: `[Containments][1][General]` is where `Plasmoid.configuration` of the
  desktop containment reads and writes, while the applet's `[Configuration][General]` gets
  nothing from it. The applier's `WriteAppletConfig` wrote the latter, so `apply.desktop`'s
  `arrangement`/`showTrashIcon` sat where nothing read them; it has `WriteContainmentConfig`
  (`writeContainmentConfig()`, found by plugin name like the applet one) for a containment.
- The two icons are an overlay above the file grid (`DesktopIcons.qml`, `DesktopIcon.qml`),
  one per cell down the first column; the file grid is pushed down by
  `folderViewLayer.anchors.topMargin = desktopIcons.reservedHeight`, so the files of the
  desktop start under them. With the arrangement the styles now write (`apply.desktop`,
  `arrangement: 1` - columns, DESK-001) the cells line up; the strip the margin leaves free
  keeps its own `MouseArea`, which opens the desktop menu on a right click, as the area
  below it does.
- **`Text.lineHeight` is a multiplier, not pixels**: `height: lineHeight * 2` gave the label
  area 3 px, and every long name came out elided to one line ("Этот…"). The label's height is
  the room left in the cell under the picture.
- A bin that is not empty is `user-trash-full`: the state comes from a `FolderListModel` over
  `~/.local/share/Trash/files` (the home folder is read once through the `executable`
  data source, `printf %s "$HOME"`), so the icon changes without a restart.
- **A question is a Widgets program, not a QML dialog**: `pingwin-confirm`
  (`libs/pingwinstyle/dialogs/`) draws Windows' "Empty Recycle Bin" question with our QStyle
  and answers with its **exit status** (0 = Да, 1 = Нет) - the desktop runs it and empties the
  bin only in the `&&` part of the same `sh -c`. Like `pingwin-run`, a change to its text is
  a `.po` in `dialogs/translate/` and `msgfmt` into `dialogs/locale/ru/...`, with all the
  traps of AGENTS' "Run and shutdown windows" (each `i18n()` a literal, an `i18nc` needs its
  `msgctxt`); T52 round 2's XP and 7 strings are marked "сверить" in the glossary, because
  the reference Windows VMs were not to be touched that round.
- **The desktop folder is not `view.url`**: the containment's own `url` is empty on a desktop
  and the grid's model answers `desktop:/` in `resolvedUrl`, a KIO URL, not a path. "Create
  shortcut" therefore lets the shell ask the session (`$(xdg-user-dir DESKTOP)`) and writes a
  `.desktop` file of `Type=Link` there; Plasma's file icons draw it **without the shortcut
  arrow** Windows puts on it (the report of T52 names this).
- **The two icons' names are settings, not files**: "Rename" writes `trashIconName` /
  `computerIconName` into the containment's own `[General]` group (`DesktopIcons.qml`), the
  same way `apply.desktop` writes its switches; an empty name means the style's own. Windows
  keeps them in its registry for the same reason.
- **10 and 11 have the bin alone by default** (`styles/10.json`, `11.json`,
  `showComputerIcon: false`, DESK-001); the `desktop-computer-menu` scene switches the icon on
  first (`set_desktop_icon()`, a `kwriteconfig6` and a shell restart - the containment reads
  the key at a start) and puts the style's default back after its shot, or every later scene of
  that style would show the icon. A style's apply writes both switches, so a hand-started scene
  run gets the style's own state back at the next style.

## The desktop's wallpaper

- `pingwin-style apply` sets the wallpaper itself (`buildApplyPlan`, step 7b), through
  `org.kde.PlasmaShell.evaluateScript` as the panel is: `wallpaperPlugin = "org.kde.image"`,
  `writeConfig("Image", ...)`. Plasma's look-and-feel manager does paint `[Wallpaper] Image`
  from the package, but over ssh and right after a style change the desktops keep the previous
  picture, so "the style is applied whole" was untrue of the wallpaper.
- The image plugin's `Image` is **the wallpaper package's folder as a URL**, not the package
  id - `plasma-apply-wallpaperimage` writes `file://` too. `Image=XPLuna` loads nothing and the
  desktop silently keeps the old picture (the config even shows the value written).
- The mode goes into the URL as a fragment: `file:///usr/share/wallpapers/XPLuna#dark` (or
  `#light`). Solid fragments "force a variant" in the image plugin, and they matter: without one,
  switching light <-> dark inside the same package (XP light -> XP dark) changes no config value,
  no reload happens, and going back to light XP kept the night Bliss. A package without an
  `images_dark` folder (Ten) simply keeps its one picture.
- A style whose wallpaper package is not installed is a warning and no script, not a value that
  leaves the previous style's picture. `applytest` has a fake `wallpapers/<id>` folder in its
  test data for the plan tests.
