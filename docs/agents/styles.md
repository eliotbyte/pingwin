# Styles: QStyle, applying, colours, dark modes

## QStyle pilot

- `styles/xp.json` has a `tokens` block (96-DPI metrics and colours); `Aeroshell::StyleTokens`
  merges it top level -> variant -> mode. The Qt style plugin is `libs/aeroshellstyle/qstyle`
  (key `aeroshell`, `QProxyStyle` over Fusion). It draws XP push buttons, scroll bars (both
  axes, arrow buttons, thumb and gripper), check/radio indicators, line edits, combo boxes,
  spin boxes, tabs, headers, menu bar/items, tool buttons, progress bars, sliders, tooltips,
  status bars, tree branches and the tab frame; the rest is Fusion.
- Try it without touching the desktop: `AEROSHELL_STYLE=xp/blue/light
  AEROSHELL_STYLES_DIR=$PWD/styles QT_PLUGIN_PATH=<build>/bin QT_QPA_PLATFORM=offscreen
  <build>/bin/aeroshellstyle-gallery --out /tmp/g.png`. The gallery is built with
  `BUILD_TESTING=ON`; it is not a ctest. Run it with `QT_SCALE_FACTOR=1.5` for HiDPI, and
  with `--widgets` for real Qt widgets (buttons, list/table, tabs, menus) instead of the
  painted sheet.
- `tools/styles/rasters.py` counts rasters embedded in theme SVGs; XP.css (MIT) is mostly
  1:1 traced SVG, not scalable material. Other web recreations checked (Unvares/windows-xp,
  B00merang) ship no clean vector UI kit.
- The plugin can be applied system-wide in a test VM with
  `kwriteconfig6 --file kdeglobals --group KDE --key widgetStyle aeroshell`; Dolphin and
  `kdialog` then use it (checked in kubuntu-26.04). Plasma itself is QML and unaffected.
- XP dark mode lives in `styles/xp.json` `variants.blue.modes.dark`; apply it in the VM with
  `aeroshell-style apply --family xp --variant blue --mode dark`. Palette is
  `AeroshellXPBlueDark.colors`, theme `XPLunaDark`. QStyle sets the dark application palette
  in `polish(QApplication*)` and repeats it per widget in `polish(QWidget*)`; this is what
  finally made KDialog/KMessageBox dark.
- Styles 10 and 11 have their first QStyle token sets in `styles/10.json` and
  `styles/11.json`, plus Win10/Win11 Plasma themes and Aeroshell Windows 10/11 color
  schemes.  Apply them with `aeroshell-style apply --family 10 --variant default --mode light`
  (or 11); QStyle builds a light palette from the tokens (window/base/button), so the window
  background is no longer XP cream.  Win10/11 use a four-square start button in
  CompactRepresentation (Plasma 6.8 directly; 6.6 via the second patch); it opens
  `WinStartMenu.qml` (search, app list, favourite tiles, power) instead of the SevenStart dash.
  Their window decoration is Aurorae's `__aurorae__svg__Win10` / `Win11` (T12; it used to be
  Breeze as a placeholder). The Win10/Win11 Plasma
  themes' `colors` are their colour schemes; they used to be a copy of XP's (cream windows).
- 10 and 11 have a dark mode since T20 (`--mode dark`): `AeroshellWindows10Dark` /
  `AeroshellWindows11Dark` and the Plasma themes `Win10Dark` / `Win11Dark`. A dark style needs
  its **own** Plasma theme, not only a dark colour scheme: the light themes' `dialogs` and
  `button.svg` are white pictures and the panel menu came out white otherwise; and 11's panel
  is `#eeeeee` in `Win11` and `#202020` in `Win11Dark` (the light `panel-background.svg` is
  protected - the dark modes have their own copy, the light panel is untouched). 10's taskbar
  was dark in both modes already, so its dark theme only re-colours popups. The dark theme's
  `colors` file must carry white text in `[Colors:Window]` (11's panel takes its text from
  that group, not from Complementary as 10's does). The QStyle's dark application palette for
  10/11 comes from their dark tokens (`setTokenDarkPalette`); XP's and 7's dark palettes are
  the hand-measured values of T18/T19.
- Style 7 has its QStyle slice: `styles/7.json` tokens (Aero button/scrollbar/field/
  indicator plus `chrome`: tabs, headers, menus, tool buttons, status bar) and `m_ours`
  accepts any style with tokens. Since T17 its look-and-feel block names
  `kdeglobals/KDE/widgetStyle: aeroshell` and `apply.widgetStyle: aeroshell`, as XP, 10
  and 11 do (the latter is what actually lands; see "Style application" below), so Qt apps
  (Dolphin, dialogs, window menus) in 7 are drawn by `libs/aeroshellstyle/qstyle`. It used
  to say `kvantum` (`apply.kvantum: Windows7Aero`),
  but neon has no Qt 6 Kvantum, so Plasma's look-and-feel manager left the key unset and
  Qt fell back to Breeze. `apply.kvantum` is gone from the applier with it; the
  `misc/kvantum/Windows7Aero` theme and `misc/xdg/kvantum.kvconfig` are still shipped but
  nothing names them. A disabled menu item in 7 was grey before the token existed because
  Kvantum greys it itself. The Aero window decoration/title buttons and exact
  window-frame geometry still come from SMOD, not QStyle.
- The mnemonic underlines (T08) are `SH_UnderlineShortcut` in `qstyle/aeroshellproxystyle.cpp`,
  answered by `qstyle/mnemonics.*`: a set of windows that show them, filled while Alt is held
  or a menu opened from the keyboard (F10, the menu key, Shift+F10) is up, emptied by a mouse
  click or by Alt pressed and released on its own. QCommonStyle and Fusion ask
  `proxy()->styleHint`, so overriding `styleHint` covers button, check box, tab, group box and
  menu labels at once; a widget that is a menu or a popup is mapped to the window that owns it.
  To check it by hand: a Qt program started over ssh without `XDG_CURRENT_DESKTOP=KDE`
  (`kdialog`) does not read `widgetStyle` from kdeglobals at all and runs in Breeze, where the
  underlines are always there; and `kdialog` prints nothing to stdout/stderr over ssh, so
  whether it took the style is seen in `/proc/<pid>/maps`.
- `chrome.menuDisabledText` is the grey of a disabled menu item (a maximized window's
  "Restore"): `CE_MenuItem` reads `State_Enabled` now and paints the label, the check mark
  and the submenu arrow with it, the hover highlight staying. XP says `#aca899`, dark XP
  `#7a7a80` (`variants.blue.modes.dark.tokens.chrome`), 7/10/11 `#6d6d6d`.
- `plasma/desktoptheme/XPLuna/widgets/button.svg` is the first Plasma 9-slice asset
  (normal/hover/pressed/focus/disabled/toolbutton). Check it with
  `KSvg::ImageSet("XPLuna", "/usr/share/plasma/desktoptheme")` + `KSvg::FrameSvg`
  (`setImageSet` before `setImagePath("widgets/button")`); a plain `FrameSvg` in a
  non-Plasma app does not resolve the theme, but Plasma does.

## Style application

- `aeroshell-style apply` over a bare `ssh.sh` call fails on the first step
  (`error: plasma-apply-lookandfeel: exit code -1`, exit 1) and applies **nothing**: it needs
  the session (`WAYLAND_DISPLAY=wayland-1`, `XDG_RUNTIME_DIR`, `DBUS_SESSION_BUS_ADDRESS`, as
  in `scenes.py`'s `SESSION_ENV`). Use `gallery.sh`/`scenes.py`, or export those first - a
  style that "did not change" after a manual apply is usually this. Without `WAYLAND_DISPLAY`
  `plasma-apply-lookandfeel` itself sometimes aborts instead (rc 134, a kcrash backtrace in the
  journal); with the three variables it applies and prints "Applied Windows XP Luna Blue".
- `apply.icons` and `apply.widgetStyle` (both in `styles/xp.json`) are written by the applier
  itself into `kdeglobals` `[Icons] Theme` and `[KDE] widgetStyle`. The global style writes them
  too, but through Plasma's look-and-feel manager, which does nothing outside a session - over
  ssh in the VM `plasma-apply-lookandfeel` leaves both keys unset, and the desktop falls back to
  Breeze icons.
- A look-and-feel package cannot name a widget style: Plasma's manager rewrites the
  `[kdeglobals][KDE]` group from `contents/defaults` and drops `widgetStyle` from it - a valid
  `Breeze` as well as ours - and the group rewrite also eats the key the applier wrote just
  before, so applying style 7 alternated aeroshell/absent over repeated applies. Every style
  therefore leaves `lookandfeel`'s `kdeglobals/KDE` out (XP never had it; 7 lost it in T17,
  10 and 11 in T17's round 2) and names the style only in `apply.widgetStyle`, which the
  applier writes into `kdeglobals`. `authui7`'s defaults lost the dead line too.
- XP now uses our QStyle (`widgetStyle=aeroshell`): Luna buttons, fields, tabs and dialog
  buttons in every Qt application; QML (Plasma itself) is unaffected.
- `ColorScheme` in `styles/*.json` must be the colour scheme's **file id**
  (`AeroshellXPBlue`, not its `Name=Aeroshell XP Blue`): with the display name Plasma silently
  keeps the previous scheme, which is how the dark XP scenes came out light.

## Colour inputs (T31)

- A style's colours are worked out in C++, not in QML: `styles/<family>.json` has a `colour`
  block (`inputs`: `accent`, `intensity`, `transparency`, `accentOn.*`; `derived`: one small
  formula per name), merged top level -> variant -> mode like `tokens`. The evaluator is
  `Aeroshell::ColourSet` (`libs/aeroshellstyle/src/colour.*`); QML reads `Style.colours["name"]`.
- Bind QML colours to `Style.colours["x"]`, never to `Style.colour("x")`: a method call in a
  binding has no dependency and never re-evaluates when `[Colour]` changes. `colours` is a
  `QVariantMap` of `#rrggbb`/`#aarrggbb` with the `coloursChanged` signal, fed by the same
  `Style` object that watches `aeroshellrc` (KConfigWatcher needs the writer to use
  `KConfig::Notify`, which `aeroshell-style colour` does).
- `Win10StartMenu.qml` is created in **every** style (`CompactRepresentation.qml` instantiates
  both menus and hides one), so every `styles/*.json` must describe its `start.*` colours, or
  plasmashell logs a dozen `Unable to assign [undefined] to QColor` per shell start even in
  XP/7/11 where the menu is never shown.
- `aeroshell-style colour --accent '#e81123' [--transparency on|off] [--intensity 0..1]
  [--reset]` writes `[Colour]` in `aeroshellrc` and prints the resulting colours; the shell
  recolours while the menu is open, no restart. It needs no session env (it only writes the
  config); the running `Style` picks the file up.

- `XpStartMenu.qml` has a search field (Kicker.RunnerModel) under the header; the left list
  switches to runner results while the query is non-empty.  The Start menu is a Plasma dialog;
  after changing its QML restart `plasma-plasmashell` in the VM and click Start to check.

## The colour window (T32)

- `aeroshell-colour` (`libs/aeroshellstyle/colourwindow`) is Windows' colour window in each
  style: XP's "Display Properties > Appearance", 7's "Window Color and Appearance", 10's and
  11's "Personalization > Colors" page. It is a **separate** program, not a window of the panel,
  because the desktop menu that opens it (T06) lives in another package; `DesktopMenu.qml`
  starts it with its `executable` data source. It writes through the same code as
  `aeroshell-style colour` (`readColourChoice`/`writeColourChoice` in
  `libs/aeroshellstyle/src/colour.*`), so every change is live (COL-004).
- `Style` now exposes the inputs themselves (`accent`, `intensity`, `transparency`,
  `accentOn*`) beside `colours`; the window shows those. A new engine property or QML module
  member needs a plasmashell **restart** before the running shell sees it: with the old plugin
  loaded, `Style.intensity` read undefined and a tint rectangle drew at full opacity.
- 7's glass takes the accent as a pale rectangle (`start.seven.glassTint`, a formula; the
  window sets its opacity from `Style.intensity`), drawn **above** the glass' black shading
  gradient. Under it, the accent mixes with the shading and the dialog's dark glass and comes
  out muddy brown; fill the menu first and it stops being transparent glass at all. The
  left panel's `KSvg` glass has a tint rectangle of its own, inside `backgroundRect`.
- Windows 11 paints the accent only on the taskbar, the Start button and a selected row, so an
  open 11 Start menu at rest shows no accent; the taskbar is fixed (see above), so
  `colour-red` for 11 looks like the reference Windows and nothing more.
- The desktop menu answers **no key**: `End`/`Up`/`Return` leave it as it was. Stand scenes
  click its last row, `COLOUR_ROW` in `tools/vm/scenes.py` (XP's menu is shorter than the
  others and its row offset differs from 7/10/11).
- Luna's olive and silver schemes are not in the tree: only `XPLuna` artwork exists (the
  research extract `research/xp/luna-olive|silver` is not shipped), so XP's window lists the
  installed Luna Blue and a colour of one's own, and a chosen accent only reaches the
  accent-driven parts (the window's preview, the 10 layout's tiles), not the Luna bitmaps.

## The style choice window (T26)

- The style choice is the **first page of the atpootb wizard** (`plasma/atpootb`), not a
  second window: the first login is one window. The four cards, the heading and the line about
  styles are `libs/aeroshellstyle/chooser/StyleCards.qml`, installed in
  `/usr/share/aeroshell/chooser`; the wizard loads it through a `Loader` whose `source` is the
  context property `StyleCardsQml` (a `file://` URL from `QStandardPaths::locate`), and both
  windows get the same `Chooser` object (`aeroshellstylechooser`, chooser/chooser.cpp) as a
  context property. Both hosts keep their own dark switch and Next button.
- `StyleCards.qml` is a `ColumnLayout`; its cards must be `Layout.fillWidth` with
  `Layout.maximumWidth: 168`, not a computed width: a `RowLayout` inside a `Loader` has no
  usable `width` when the delegate is built, and four cards came out 0 px wide, stacked in the
  middle. `implicitHeight` bound to the card's own `width` keeps them square-ish. A host with
  its own page title (the wizard) sets `showTitle: false`, or the heading shows twice.
  The delegate is a plain `Item` with `property var entry: Chooser.families[index]`: an inline
  `component StyleCard` does not see the Repeater's `modelData`/`index` over a `QVariantList`,
  and a binding to it created cards with no data.
- The wizard's "Далее" on page 1 calls `Chooser.apply()` and moves on only when it succeeds
  (`BasicPage.advanceOnNext: false` + `Chooser.applied`), the error is a label on the page.
  Closing the window or Esc calls `Chooser.closeAndRemember()` and `App.markWizardRun()`: both
  `aeroshellrc [Welcome] StyleChosen` and `aerothemeplasmarc [OOTB] wizardRun`, so the next
  login shows nothing (QUIET-002).
- `misc/xdg/autostart/x-aeroshell-welcome.desktop` is gone; only atpootb autostarts. The window
  `aeroshell-style-welcome` still exists as a standalone program (it reuses StyleChooser.qml and
  StyleCards.qml) but nothing starts it. The stand scene `style-welcome` deletes both keys and
  starts `atpootb` with `PLASMA_DEFAULT_SHELL=io.gitgud.wackyideas.desktop`, otherwise the
  program returns at once.
- atpootb's text is translated by `plasma/atpootb/po/ru.po` compiled with `msgfmt` to
  `plasma/atpootb/locale/ru/LC_MESSAGES/atpootb.mo` and installed by hand (the tree has no
  ki18n_install). Its "apply" step runs `aeroshell-style apply` **without** `--mode`: with
  `--mode light` the "Применить" page turned a dark choice light again.
- With nothing applied the style is 10/default/light (`resolveStyle`), `install.sh` applies it
  only when `aeroshellrc` has no `[Style] Family` yet.
- A `Window` is white unless `color: Kirigami.Theme.backgroundColor` - in dark XP the page was
  white under white text.
- The wizard's window title read "Настройка AeroThemePlasma — atpootb": Qt's Wayland client sends
  `title + " — " + applicationDisplayName` and KWin shows it as is. `KAboutData::setApplicationData`
  sets the display name to the program's name, so atpootb clears it right after
  (`QGuiApplication::setApplicationDisplayName(QString())`). Any Qt app in this tree with a
  `KAboutData` gets the same suffix.

## Dark modes and screen scale (notes)

- Dark 7 (T19) does not reuse the light Aero glass art: `MenuRepresentation.qml` draws the
  Start menu flat when `Style.family === "7" && Style.dark` (its `dialog.svgz`, `menuitem.svg`,
  `lineedit.svg` and `startmenu-buttons.svg` are light pictures; white `start.seven.text` on
  them is unreadable). The same gate is on the task-button jump list (`TasksMenu.qml`) and the
  desktop menu (`DesktopMenuStyle.js` takes `dark`); 10 and 11 got dark branches of their own
  in T20, XP's menus stay light in its night mode and the light art is untouched.
- `plasma/desktoptheme/Seven-Black` is the panel theme of both 7 modes, and its panel is dark
  either way. It is not a dark theme: popups made from its SVGs (the clock's calendar) stay
  light in dark 7. A real dark Plasma theme is a separate piece of work.
- `tools/vm/golden` has no `panel-<style>.png` for a new style (`7-aero-dark`), and
  `panelcheck.py` cannot compare it without `--update`. Comparing it against the light 7
  golden is meaningless: the panel is translucent, and the bottom strip takes its colour from
  the wallpaper, so nearly every pixel differs even though the panel's own art is untouched.
- Dark 10 and 11 (T20): 10's Start menu is dark in **both** modes (Windows 10 draws it dark),
  so `styles/10.json`'s dark mode only re-colours windows, menus and the clock popup; 11's
  Start is white in light and turns dark through the `start.eleven.*` overrides of dark 11.
  The jump list and the desktop menu gate on `Style.dark` for 7, 10 and 11 now (their light
  `svgs/jumplistitem.svg` hover art is a picture and stays off in the dark); XP's stay light
  in its night mode. The task buttons needed nothing: `FlatTaskButton` takes `dark` since T11.
- The frames are **not** dark: `__aurorae__svg__Win10` / `Win11` are one set of pictures for
  both modes, so dark 10/11 have a light title bar while Windows' is dark. A dark Aurorae set
  is a piece of work of its own (as SMOD's glass was for dark XP/7).
- `tools/vm/reference.py --dark` switches the Windows VMs to dark through Settings and shoots
  into `scenes/reference-dark/`, so the light references stay; `sheet.py` compares a style
  whose folder ends in `-dark` with those. Win10 is driven by clicks (Start > Settings >
  Personalization > Colors), not by typing `ms-settings:colors`: its layout is Russian, and
  toggling the layout is not repeatable. Win10 keeps its Windows mode dark already and the
  app mode light, so that page's second group is the one to set.
- `panelcheck.py` has no golden for `10-default-dark` / `11-default-dark` either; only the
  five accepted light styles are checked (with `--style`), as for `7-aero-dark`.
- XP's size on a wide screen (T41) is the **screen's scale**, not the bar's: Windows XP's
  "Large size (120 DPI)" made the whole interface 125 %, and growing the taskbar alone left
  the Start menu and the fonts miniature next to it (the reviewer's round 2 of T41). The
  bar, the Start button and the task labels are back at their 96-DPI sizes; nothing in QML
  scales them. A style asks for the scale in `styles/xp.json` (`apply.display = {scale:
  1.25, whenLogicalWidthOver: 1600}`) and `buildApplyPlan` turns it into
  `kscreen-doctor output.<name>.scale.1.25` plus `aeroshellrc [Display]
  ScaledByStyle=<output>`, only while the scale is still 100 % and the logical width is over
  the style's threshold. A style without `apply.display` puts 100 % back only when that mark
  is there, and erases it - a scale the person chose survives. An empty `WriteConfig` value
  deletes the key (that is how the mark is taken back), so no `apply.*` entry may write an
  empty string.
- The screen's state for that step comes from `kscreen-doctor -j`, not from QScreen or
  libkscreen: `aeroshell-style` is a `QCoreApplication`, also when it is run over ssh, and
  libkscreen's backends want a `QGuiApplication` on the session's Wayland socket. With no
  answer from `kscreen-doctor` there is simply no scale step - silently, so a hand run over
  ssh without `SESSION_ENV` (scenes.py's) looks as if the style had no `apply.display`.
- `tools/vm/scenes.py` works in device pixels while Plasma's scripting answers in logical
  ones: `read_panel()` reads the scale (`screen_scale()`, `kscreen-doctor -j`) and
  `widget_box()` multiplies a widget's geometry by it; `PANEL["height"]` is kept in device
  pixels. Without this a click on Start on a 1920 screen at 125 % lands 16 px above the panel
  and the `start` scene shoots the bare desktop.
- **`Kirigami.Theme.defaultFont` is read-only in Kirigami 6**, so QML cannot raise the
  theme's font: system fonts only grow with the screen scale (KScreen 125 %).
