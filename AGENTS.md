# Notes for AI agents

## Start here

1. Read `VISION.md` and `docs/experience/README.md` once: we carry over the *experience* of
   Windows (menus, names, keys, paths to a setting, cursors, fonts, feel), not a pixel clone.
   **What to build is defined by the interface spec `docs/experience/spec/README.md`**
   (requirements with ids: `KEY-001`, `MENU-DESK`, ...). Tasks and code follow it.
2. Work goes by tasks: **`docs/experience/tasks/README.md`** has the queue, the cycle of one
   task, how to check on the stand and the report template. Take the first `rework`, then
   the first `todo`; never mark a task `done` yourself - the reviewer does.
3. Names of menu items and windows come from `docs/experience/tasks/glossary.md` (official
   Russian Windows wording), not from KDE.
4. Everything below is reference: read the section of the area you touch before touching it.

The stand in one screen (details: `docs/experience/tasks/README.md`, "Стенд"):

```bash
tools/vm/run.sh neon-6.8 --headless                            # in the background
tools/vm/ssh.sh neon-6.8 'bash /mnt/repo/tools/vm/setup-atp.sh ours'
tools/vm/gallery.sh neon-6.8 --scene panel-menu                # all five styles
tools/vm/sheet.py neon-6.8 --scene panel-menu                  # previous | current | Windows
tools/vm/timing.py neon-6.8                                    # ms to a window, a folder, a menu (T25)
```

## Test VMs

| VM | Made by | What it is |
|---|---|---|
| `neon-6.8` | `tools/vm/create-neon.sh` | Ubuntu 24.04 cloud image + KDE neon User (Plasma 6.8). `setup-atp.sh all` builds the ATP components at Plasma/6.8 and **this whole tree** from `/mnt/repo` (`full_tree`). The main VM. |
| `kubuntu-26.04` | `tools/vm/create.sh` | Plasma 6.6 with upstream ATP; `ours` adds only QML-identical parts. For 6.6 compatibility only. |
| `win10`, `win11` | `tools/vm/create-windows.sh` | Reference Windows 10 22H2 ru / 11 24H2 en, driven only over QMP (`tools/vm/reference.py`, `tools/vm/vmctl.py`). Nothing from them goes into git. |

- Since T47 a Linux VM gets a **GL display**: `virtio-vga-gl` with `-display egl-headless`
  for `--headless` and `gtk,gl=on` in a window; `--no-gl` (or `VM_GL=0`) gives the old plain
  `virtio-vga`, and the Windows VMs keep it. KWin then composites with OpenGL ES over virgl
  (`qdbus6 org.kde.KWin /KWin supportInformation`: "OpenGL renderer string: virgl (...)"),
  which is what its QML effects need; the journal no longer says "Creating a swapchain for
  OffscreenQuickView failed" or "KMS: DRM_IOCTL_MODE_CREATE_DUMB failed". `egl-headless`
  renders on the host's `/dev/dri/renderD128`; QEMU must be able to open that node (here
  both `/dev/dri` nodes carry an ACL for the login user; on a host where only the `render`
  group has them, add the user to `render`). QEMU refuses the device outright if no display
  backend has `gl=on`: "The display backend does not have OpenGL support enabled" - VNC is
  such a backend, `gtk,gl=on` and `egl-headless` are not.
- **QMP `screendump` cannot work with a GL display**: the scanout is a GL texture, so
  `qemu_console_surface()` is NULL and the command answers "no surface" (ui/console.c, QEMU
  10.2). `qmp.py`'s `screendump()` falls back to `guest_screendump()`: spectacle in the guest
  (`-b -n -f -o`) writes the screen, base64 brings it back over the same ssh (about 0.6-1 s a
  shot). `scenes.py`, `panelcheck.py`, `vmctl.py shot` and `live.sh` need no change for it,
  and the frame is always the current one (the stale-frame trap of T42 goes away with GL).
  `timing.py` is the exception: it asks QEMU for raw PPM screendumps itself, 130 a second, so
  measure it on a VM started with `--no-gl`.
- The GL frame is the same picture as the old VGA one: `panelcheck.py` on the GL stand gives
  the XP and 7 strips at 0.00 % against their goldens (10 and 11 differ only by T42's search
  box and Task View button, which their goldens predate).
- neon logs in with **plasmalogin** (Plasma Login Manager), not SDDM: autologin and the
  session live in `/etc/plasmalogin.conf` (`[Autologin] User= Session=`); cloud-init writes
  it, `setup-atp.sh session` switches it to `aerothemeplasma`. The session's Wayland
  socket there is `wayland-1` (the greeter holds `wayland-0`); `scenes.py` finds it itself.
- neon names some -dev packages differently (`plasma5support-dev`, `plasma-activities-dev`)
  and has no Qt 6 Kvantum; `deps` maps or skips them. `apt-cache` output is localised in
  the VMs: parse it under `LC_ALL=C`, and never pipe it into `grep -q` under `pipefail`.
- `base` installs ATP's own libplasma and aeroshell-workspace over neon's packages, so a neon
  upgrade of `kf6-plasma-framework`/`plasma-workspace` silently undoes them: the task buttons
  then fail with `Task.qml: Cannot assign to non-existent property "windowTitle"` (a red
  error icon next to Start). `deps` installs only missing packages, `--no-upgrade`, for this
  reason; never `apt upgrade` the VM. If it happened anyway, run `setup-atp.sh all`.
- `/usr/bin/startatp-wayland` is installed with a path to
  `/usr/lib/plasma-dbus-run-session-if-needed`, while neon keeps that helper in
  `/usr/lib/$(gcc -print-multiarch)/libexec/`; with the wrong path plasmalogin's autologin loops
  (black screen, journal: `Auth: plasmalogin-helper exited with 127`). `setup-atp.sh` fixes
  the path in `session` and at the end of every `ours` (`session_path`).
- The QMP socket of a VM that has been up for days can die while QEMU goes on running: `ss`
  shows the socket listening but connecting gives `ECONNREFUSED` and `vmctl.py`/`scenes.py`
  cannot take a shot. The guest is fine over ssh. Restart the VM (`sudo systemctl poweroff`
  in it, then `tools/vm/run.sh NAME --headless`) - a dead chardev does not come back on a
  guest reboot.
- KWin's **Zoom effect** is the stand's most convincing fake bug (T44). A test of Win+"+"
  (KEY-033) turns it on and it stays on screen *and in the config*
  (`kwinrc [Effect-zoom] InitialZoom=1.44`): the whole desktop is drawn 1.44x larger, the
  bottom of the screen (the panel) falls off it, every dialog and menu appears where its
  window is not, and clicks land on another row of it. That is what "the Start menu's items
  do nothing", "Start is cut at the top", "the window menu is off the left edge" and "the
  save dialog hangs off the right edge" in T40's audit were. Read `InitialZoom` in kwinrc
  before believing such a report; `qdbus6 org.kde.KWin /Effects
  org.kde.kwin.Effects.unloadEffect zoom` puts the screen back at once, and
  `kwriteconfig6 --file kwinrc --group Plugins --key zoomEnabled false` keeps it off.
- `kwin_wayland` on the stand can crash on its own (`QSGRenderLoop::
  handleContextCreationFailure`, ABRT; three times in an hour in T46). Two things go with
  it: `uac-polkit-agent` loses Wayland ("There are no outputs - creating placeholder
  screen") and then exits at once when started by hand, so no "User Account Control"
  window until the session is restarted; and the shortcuts of programs (PrtScn, Win+Shift+S
  and Win+PrtScn for Spectacle) start working only after such a restart — before it they
  did nothing, which T40 recorded as "снимков экрана нет". Check `pgrep -a kwin_wayland`
  and the crasher before believing either.
- A locked neon screen: `sudo loginctl unlock-sessions` over ssh (`session` turns autolock
  off for the future).
- Windows 10 Setup refuses any answer file without a product key, even one that only sets
  the language: `win10` was installed by hand over QMP (no key, local account `Тест`
  without a password). `win11` installs from the answer file, stopping once on the product
  key page ("I don't have a product key"). We never put a product key anywhere.
- Windows shots are 1024x768 (the basic display driver offers no 1366x768): same height as
  the stand. Widgets are switched off in `win11` (policy `AllowNewsAndInterests=0`): their
  news feed got into the scenes.
- **Frames of an animation come from KWin, and one frame is one process.** KWin hands the
  composited frame over `org.kde.KWin.ScreenShot2` (`CaptureActiveScreen({}, <pipe fd>)`,
  about 13 ms a frame; the reply's `width`/`height`/`stride` describe raw RGBA - read it as
  `RGBA`, not `BGRA`, or the whole desktop comes out with red and blue swapped, which once
  made a blue Win11 wallpaper look orange). But a second request **from the same process**
  gets the picture KWin took first: a loop of 150 requests answers with 150 copies of one
  frame, even with a window opening in the middle of it. One frame per process
  (`spectacle -b -n -f -o` is ~200 ms a shot; a small helper that connects and asks once is
  ~30 ms), or the animation is not in the frames at all. A gesture and its frames are timed
  in one place by pressing with a uinput pointer **inside the guest** (`/dev/uinput`, an
  absolute device; `chmod 666 /dev/uinput` there first) and grabbing in the same script -
  QMP's press from the host plus a frame from the guest cannot be timed closer than the ssh
  round trip (~200 ms), which is longer than the 83 ms press-in of T43.
- `scenes.py`'s `AFTER["button"]` lets go of a mouse button after the shot, which is how the
  `start-press` and `task-press` scenes photograph a held button without leaving it down for
  the next scene.
- The task manager's pinned launchers are `launchers` (lower case) in the applet's own
  `plasma-io.gitgud.wackyideas.desktop-appletsrc` (not `plasma-org.kde.plasma.desktop-appletsrc`,
  which holds Plasma's fallback panel), and a `StringList` there has **no space** after the
  comma: `applications:org.kde.dolphin.desktop,applications:org.kde.konsole.desktop`. With
  the space the second entry is dropped and the shell rewrites the key without it.
- `vmctl.py`/`qmp.py` take **QEMU qcodes**, not key names: the Meta key is `meta_l`, space is
  `spc`, PrtScn is `sysrq` (`space` and `print` are rejected with "Parameter 'data' does not
  accept value"). A tap is press+release at once, so a switcher that lives only while Alt is
  held (Alt+Tab) cannot be photographed with a plain `key`.

## Where things get built

- The checkout pins `PROJECT_VERSION 6.8.0` and asks Plasma for that version, so the full
  project configures only against Plasma 6.8 (KDE neon or a 6.8 dev setup). A host with Plasma
  6.6/6.7 fails at `find_package(Plasma)`. This is expected — do not chase dependencies for it.
- The test VM runs Plasma 6.6 with **upstream** AeroThemePlasma (branch Plasma/6.6, built by
  `setup-atp.sh base`). Our tree goes on top with `tools/vm/setup-atp.sh ours`, and only these
  parts of it:
  - built in a wrapper project (ctest runs there): `libs/`, `plasma/look-and-feel`,
    `color_scheme`, `desktoptheme`, `aurorae`, `icons`, `cursors`, `wallpapers`, `sounds`;
  - copied as QML: the panel (`contents/ui/*.qml` and translations), the clock, the tray
    package, the task manager package (`qml_packages`), and named files of SevenStart
    (`xp_shell`; on 6.6 its `CompactRepresentation.qml` is upstream's plus
    `tools/vm/patches/sevenstart-*-plasma6.6.patch`).
  Anything else - C++ of the desktop containment, SevenStart, task manager, tray - is
  upstream's in the VM: a change there cannot be checked on 6.6. Before copying a QML file of
  another package, `diff` it against the VM's copy: copy only if the rest of the package is the
  same. A by-hand copy into `~/.local/share` shadows what `ours` installs - do not leave any.
  Use the wrapper rather than a hand-written project.
- If a standalone harness is needed anyway: `find_package(Qt6 REQUIRED COMPONENTS Core Qml)` must
  come **before** `include(ECMQmlModule)`. ECM picks its Qt5 or Qt6 QML implementation from
  `QT_MAJOR_VERSION` at include time; otherwise it silently takes the Qt5 path, no
  `qmltyperegistrar` runs, no plugin metadata is generated, and
  `aeroshellstyle-test::qmlSingleton` fails with "module org.aeroshell.style is not installed".
  `QT_QML_OUTPUT_DIRECTORY` then defaults to `${CMAKE_BINARY_DIR}/bin`, which is what
  `QML_IMPORT_DIR` in `autotests/CMakeLists.txt` expects. Tests: 15 (StyleTest) + 10 (apply). `StyleTest::stylePalette` loads the clock plasmoid's
  `StylePalette.qml` from `plasma/plasmoids/`, so the harness needs `plasma/` next to `libs/` and `styles/`.
- The clock plasmoid (`io.gitgud.wackyideas.digitalclocklite`) now imports `org.aeroshell.style`:
  without `libs/aeroshellstyle` installed it fails to load. Install that first.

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
- QMP delivers no hover: a strip that opens on hover cannot be checked on the stand, only the
  "≡" click (the mouse moves leave `HoverHandler`/`hoverEnabled` alone). Windows' Start settings
  (sections on and off) live in the applet's own General group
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

## Translations

- `tools/i18n/plasmoid-po.sh PACKAGE_DIR` collects every `i18n()` string of the
  package into `translate/template.pot`, merges `translate/ru.po` and compiles
  `contents/locale/ru/LC_MESSAGES/plasma_applet_<Id>.mo`, which is where Plasma
  looks for a **QML-only** package's translations (the panel, the clock).
- A package whose C++ side calls `i18n()` - SevenStart, the tray - asks Qt's
  translation paths instead (`/usr/share/locale/ru/LC_MESSAGES/`), and the `.mo`
  inside the package is not read at all: the menu stays English with the `.mo`
  sitting right next to the QML. `plasma/plasmoids/CMakeLists.txt` and
  `systemtray_src/systemtray/CMakeLists.txt` therefore install every package's
  `.mo` into `${KDE_INSTALL_LOCALEDIR}` too.
- `i18nd("plasma_lookandfeel_org.kde.lookandfeel", …)` is translated only if
  that domain's Russian `.mo` is installed - a minimal KDE (the stand) has
  none, so the 7 Start menu showed "Shut down" in English. Use the package's
  own `i18n()` for our strings.
- `msgattrib` counts the po header as an entry: the script subtracts it, so
  `0 untranslated` means every visible string has a translation.

## Stand screenshots

- Every style has its own wallpaper package (`plasma/wallpapers/{XPLuna,Seven,Ten,Eleven}`)
  and states its icons in `styles/*.json`; 10/11 fall back to Breeze until they have a set of
  their own. Without an explicit icon theme a style keeps the previous one's icons (that is
  why the 7 shots once showed XP Luna icons), and KIconLoader's cache has to be cleared on a
  switch - `~/.cache/icon-cache.kcache`.
- The 7 face of Start needs the 6.8 workspace: its menu is a PlasmaCore.Dialog built with
  6.8-only properties and does not come up on 6.6, so `scenes.py` lists `start` and
  `start-hover` as missing for family 7 (`SKIP` in the tool).
- `tools/vm/gallery.sh [VM] [--style F/V/M] [--scene ID]` is the one command: it starts the VM
  headless if needed, shoots the scenes with `tools/vm/scenes.py` (which rewrites
  `research/vm/VM/scenes.json`), and serves `research/` on 8765. `--timer N` puts it on a
  systemd --user timer. The browser caches the images: Ctrl+Shift+R after a run.
- `scenes.py` closes every open window before a scene (Alt+F4 x5): a leftover Dolphin was what a
  right-click landed on, so `desktop-menu` shot that window's folder menu instead of the desktop.
- Dolphin remembers its geometry from one run to the next, maximized included: `open_dolphin()`
  therefore sets the window's state itself with KWin scripting
  (`workspace.activeWindow.setMaximize(v, h)` through `org.kde.kwin.Scripting.loadScript`, as
  `set_dolphin_maximized()` does), because the Maximize shortcut (Meta+PgUp) is a toggle and a
  second run of `explorer-max` would restore the window instead of maximizing it. A window left
  maximized also made `panelcheck` fail: the `explorer` scene's bottom 50 px then hold the
  window's edge instead of the desktop above the taskbar.
- Over ssh `plasma-apply-lookandfeel` does nothing, so `scenes.py` applies the look-and-feel
  keys itself (`apply_visuals`): colour scheme, Plasma theme, decoration, wallpaper, icons.
  It also clears `~/.cache/plasma-svgelements*` - otherwise the previous theme's panel
  background is drawn.
- The scenes know where the panel is: `read_panel()` also records `panels()[0].location` and
  `widget_xy()` turns an applet's geometry inside the panel into a screen point for any edge
  (bottom panels used to be the only ones). `desktop-top`/`start-top`, `-left`, `-right` put the
  panel there themselves through `set_panel_edge()`, and `taskbar-small` writes the panel's
  `smallButtons`; the scene loop puts the panel back at the bottom and the small buttons off
  after the shot, so every other scene (and the next style) starts as the style gives it.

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

## XP style assets (icons, cursors, window frame)

- `plasma/icons/XPLuna` (261 names, 16-256 px) is generated from the two community HD icon
  packs by `tools/icons/build_icon_theme.py`; mapping in `plasma/icons/XPLuna/mapping.json`.
  The packs are 157 and 129 MB and stay outside the repo, the PNGs are committed.
- `plasma/cursors/XPLuna-Cursors` comes from the XP install CD's `AMD64/*.CU_` cabins
  (`tools/cursors/make_cursors.py`); Xcursor themes need their files in a `cursors/`
  subfolder of the theme or `plasma-apply-cursortheme` will not list them.
- `plasma/aurorae/XPLuna` and `XPLuna-Dark` are Aurorae decorations cut by
  `tools/decorations/build_decoration.py` from the Luna bitmaps themselves (`Window::*` of
  `luna.msstyles`, embedded as PNG pieces; the dark one recoloured). The older hand-drawn
  vector frame looked flat, with square buttons cut off at the caption's edge. XP uses Aurorae
  rather than SMOD: the frame is a flat 29 px caption, and Aurorae ships with KWin.
  `kwinrc` needs `library=org.kde.kwin.aurorae.v2` and `theme=__aurorae__svg__XPLuna`.
- FrameSVG gotcha: element gradients must be defined once in `<defs>` and referenced by the
  *same* id; a typo makes FrameSvg paint nothing at all (not just the gradient), which looks
  like "the decoration is ignored". Check by swapping a solid colour in first.
- `plasma-apply-aurorae` only reloads when the theme name changes - apply Breeze and back.
- KWin reads the caption font (`kdeglobals [WM] activeFont`) once: after writing fonts the
  applier sends `org.kde.KDEPlatformTheme.refreshFonts` (`dbus-send --type=signal`), which is
  what makes XP's bold Trebuchet title appear without a new login. A font in
  `apply.fonts` may carry a third element, `"bold"`.
- Over SSH, GUI tools in the VM need the session env
  (`WAYLAND_DISPLAY=wayland-0` on Kubuntu, `wayland-1` on neon, `XDG_RUNTIME_DIR=/run/user/$(id -u) DBUS_SESSION_BUS_ADDRESS=...`).
  `plasma-apply-lookandfeel` still fails there (xcb); it applies `[kdeglobals][Icons]` and
  `[kwinrc][org.kde.kdecoration2]` only from inside a real session, so in the VM set those
  keys with `kwriteconfig6` for a quick look.
- Dolphin is single-instance: after an icon or palette change kill it with `pkill -x dolphin`
  (`pkill -f dolphin` also kills the ssh command line it is part of).
- Plasma keeps an SVG cache per theme (`~/.cache/plasma-svgelements-*`): after editing a
  desktop theme's widgets and restarting `plasma-plasmashell`, an old panel background can
  still show. `rm -rf ~/.cache/plasma-svgelements*` then restart the shell.
- Restarting `plasma-plasmashell` in the VM loses the XP panel layout (the panel comes back as
  Plasma's default one), so take desktop screenshots before restarting, or restore the panel.
- `plasma-apply-wallpaperimage <path>` sets one picture for all desktops; the wallpaper package
  (`plasma/wallpapers/XPLuna`) is picked by `[Wallpaper] Image=` in the look-and-feel instead.
- The XP sound theme has no playback check in the VM (it has no audio sink): it is verified by
  the theme folder, `index.theme` and `[Sounds] Theme` in `kdeglobals`.
- `tools/decorations/build_decoration.py` writes all four themes from one place (`THEMES`):
  `--theme xp|xp-dark|win10|win11` (default: all), `--out plasma/aurorae`. XP's output is byte
  for byte what the old XP-only generator wrote - checked by regenerating both into two folders
  and `diff -r` (the XP art is cut from `luna.msstyles`; 10/11 are drawn flat: a 30/32 px
  caption, a 1 px #c0c0c0/#d0d0d0 border, 46 px buttons flush with the right edge, 10x10 1 px
  glyphs, close #e81123/#c42b1c under the pointer). Numbers are measured on the reference
  Windows 10 and 11 (Explorer and Notepad at 1024x768).
- A maximized window's bar (T33) is the theme's `decoration-maximized-center` and
  `decoration-maximized-inactive-center` in `decoration.svg`, with
  `TitleEdgeTopMaximized`/`TitleEdgeBottomMaximized` (and the left/right ones) in the rc: XP
  5/3 keeps its 29 px bar and its buttons where the normal frame has them, 10/11 keep the
  30/32 px caption. Aurorae paints that item with `NoBorder`, so only the prefix's **center**
  element is drawn - the nine-slice's sides and bottom of a maximized frame would never
  appear (a maximized window has none). Two traps come with that element: it must not sit
  at **x=0** in the SVG (KSvg's `SvgPrivate::makeUniform()` hands the target rect back
  unchanged when the element's own x is 0, and the bar came out as one smeared row of the
  strip), and it must carry **`hint-tile-center`**: a *stretched* center is drawn with the
  wrong part of itself in KWin's texture path (the top two rows over the whole bar), while a
  tiled one is exact - the bar is as tall as the strip, and the strip is uniform across, so
  tiling it sideways looks like a stretch. Flat fills (10/11) hid the bug; XP's gradient
  showed it.
- A button is not always square: XP's is 21x21, Windows 10/11's is 46 wide and 30/32 tall, so
  the rc's `ButtonWidth` and `ButtonHeight` come from two keys (`button`, `button_height`).
  With `ButtonHeight=ButtonWidth` the buttons are 46 px tall, the glyph is centred on 23 px and
  the whole caption ends up 46 px high with the glyphs below its bottom edge.
- Aurorae can't round a window's corners: a transparent pixel in the frame shows the window's
  own background, not the wallpaper (the frame is drawn over the window, and shaping the window
  would need a mask the engine does not offer). Win11 is drawn with straight corners; its
  `corner` key is kept in THEMES for the day the engine learns to shape.
- `plasma-apply-lookandfeel` sets the decoration's `library` and `ButtonsOnLeft/Right` but not
  `theme`: over ssh a style applied through it comes out in [org.kde.kdecoration2] without a
  theme name, i.e. with no frame (Breeze's own look-and-feel does not name a theme either).
  `buildApplyPlan()` therefore repeats the `lookandfeel` section's
  `kwinrc/org.kde.kdecoration2` keys itself, like it repeats Icons and widgetStyle from
  `apply`, and the plan's final `org.kde.KWin.reconfigure` makes KWin read them. A style that
  leaves the decoration out keeps the previous one, as with the cursor.
- KWin keeps a decoration's SVG in memory per theme *name*: after editing `Win10`/`Win11` on
  disk, apply another theme and back (10 -> 11 -> 10) or the old frame stays on screen. The
  same is true after `setup-atp.sh ours` installs a changed `decoration.svg` while the theme
  is already in use - a scene shot without the switch (or a KWin restart) shows the old art,
  which is how the first T33 shots kept coming out without a title bar.
- The caption's left button `M` is the window's own icon, not a drawn one: Aurorae builds a
  `FallbackMenuDecorationButton`, an `IconDecorationButton`, whose `paint()` is
  `window()->icon().paint(painter, geometry())` - a 16 px icon in a `ButtonWidthMenu` x
  `ButtonHeight` box, and a click on it opens the window menu, as in Windows. The title starts
  at `leftButtons.right() + TitleBorderLeft` (`v2/decoration.cpp`, `updateCaption()`), so with
  `TitleEdgeLeft=8`, `ButtonWidthMenu=16` and `TitleBorderLeft=4` it lands 30 px from the
  window's edge - the reference Windows 10 Run dialog's own distance.
- The 10x10 caption glyphs are drawn pixel for pixel (`glyph()` in the generator): an even size
  whose centre falls between the pixels, so every line runs from index 0 to size-1 - going
  `cx-r .. cx+r` instead gives 11 px, and the minimize bar belongs on the *middle* row of that
  square (Windows 10's row 89 of 84..93), not on its bottom edge. PIL's `LANCZOS` at an integer
  4x reduction is not a 4x4 average: it smears a full-coverage line over three output pixels
  (alpha ~145 for a 255 line). For 11's soft ends the art is blown up 4x, blurred by a quarter
  pixel, shrunk with `LANCZOS` and its alpha stretched back; that keeps the line as dark as the
  crisp one and every pixel inside the square.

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

## The desktop's wallpaper

- `aeroshell-style apply` sets the wallpaper itself (`buildApplyPlan`, step 7b), through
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


## Repository

- `VISION.md`, `docs/experience/` and `research/` are deliberately gitignored (local notes and
  Windows source material); keep them out of commits.
- Research on real Windows lives in `~/VMs/*-files/` and `research/`; only measurements and
  behavioural descriptions may go into the repository.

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

## Speed measurements (T25)

- `tools/vm/timing.py NAME [--style ...] [--action ...] [--runs 10] [--frames DIR]` times
  the explorer's window, a folder change, a file's menu and the desktop's menu per style:
  raw PPM screendumps over QMP (130+ a second at 1366x768, ~70 with the diff in Python),
  each compared inside a region with the frame taken before the input - the address bar for
  a folder, the strip right of the clicked icon for a menu. It prints median/worst and
  writes `research/vm/NAME/timing.json`; nothing there is in git. A whole style (4 actions
  x 10 runs) takes 12-14 minutes, mostly Dolphin's restarts between runs.
- **Meta+E does nothing on the stand** (checked 07.12, neon-6.8, Plasma 6.8.4): the action
  is registered as component `org.kde.dolphin.desktop`, action `_launch`, bound to Meta+E
  and `Component.invokeShortcut _launch` opens Dolphin, but a real press is ignored - no
  component holds that key (`getGlobalShortcutsByKey 268435525` is empty), and
  Ctrl+Shift+Esc (the system monitor's `_launch`) is the same. It is not the keyboard
  layout (US gave the same) and not the config group: `kglobalshortcutsrc` keeps the entry
  under `[services][org.kde.dolphin.desktop]`, which is what `apply.shortcuts` writes. T02
  had verified Win+E, so this regressed with Plasma 6.8.4, where kglobalacceld is a library
  inside kwin_wayland and no longer a process of its own. T37 fixed it with the
  `aerothemeplasma-shortcuts` client (see "Keyboard shortcuts"); the press now works in
  all five styles and after a reboot. `timing.py` therefore calls the
  action itself and says so in its report; the product bug is not T25's to fix.
- Restarting `plasma-kwin_wayland.service` by hand kills the session: kwin comes back on a
  new Wayland socket while the plasmashell unit still exports the old `WAYLAND_DISPLAY`, it
  dies in `createPlatformIntegration`, and only a VM poweroff and `run.sh` bring it back.
- Two traps in aiming the pointer (each cost a run of measurements that looked like "the
  click does nothing"):
  - a double click is two presses inside the double-click interval (400 ms). Put the
    pointer on the target and *then* press twice 80 ms apart; a helper that pauses before
    every press makes the second one too late and the explorer only selects the icon.
  - a click after `QMP.move` can be delivered at the pointer's *previous* place, the move
    turning it into a drag: every icon between the two points comes out selected. Two moves
    and ~0.2 s settle it (`timing.py`'s `place()`).
  - the click that remains - a right click on the desktop - starts the clock at the press,
    not at the pointer's journey: the run places the pointer first, then takes the baseline.
- QEMU's framebuffer keeps the last frame the card drew: with no damage it serves a picture
  minutes old (another style's window, another zoom, another sidebar width). Anything read
  from a screendump - an icon's place, say - has to come from a frame taken right after
  something forced a repaint; a pointer move alone does not. The explorer's window on the
  stand also keeps its own size and comes back with a tab bar (folders open in tabs), so its
  icons are not at a fixed row: `timing.py` measures the folder and the file's menu from the
  keyboard (Home, Enter; Home, Right, Right, Shift+F10) and does not aim at an icon at all.
  With the tabs gone (`rm -rf ~/.config/dolphinrc ~/.local/state/dolphinstaterc
  ~/.local/share/dolphin` before every window, as the tool does) the view is the same each
  run.

- A pass of `timing.py` takes 15 minutes per style and **the stand drifts during it**: every
  style measured later comes out slower, so a single pass shows the installed order as a
  style's cost (10 < 11 < 7 < XP dark < XP light - exactly the order, in T25's table and
  again in T38's first pass, 830 -> 1376 and 1553 -> 2172 ms). Run `--style` in the reverse
  order and the order flips with it. Rotate the order between rounds (T38's
  `research/vm/neon-6.8/timing-interleaved.txt`) and the five styles come out within 5 % of
  one another. Never read a style's own start-up time from one pass.
- What the explorer's window costs is Dolphin's own start, not the stand and not our parts:
  with `QT_QPA_PLATFORM=offscreen` (nothing drawn, no window) it still burns the same 1.2 s of
  user CPU, `QT_STYLE_OVERRIDE=Fusion`, the Breeze icons and a whole Breeze look-and-feel
  change nothing (Breeze is 200 ms *slower*), and a Qt dialog with our style starts in 60 ms.
  The same launch measured 0.83 s at 11:06, 1.47 s at 12:20 and 2.0 s at 14:00 on one boot -
  always with the guest idle, at full clock speed and with a warm page cache, so it is not
  the measurement: something in Dolphin's start-up grows over the day (kactivitymanagerd's
  resource database and the plugin scan are the two suspects left). Check a start-up number
  against the same hour before blaming a style.
- `perf record` in the guest is not usable for this: a 2.5 s run where the process burns 1.9 s
  of CPU comes back with ~120 samples, all in the first 100 ms (the vPMU counts a fraction of
  it), which made the dynamic loader look like 50 % of a launch it is not. Time a launch with
  `/proc/<pid>/stat` (utime+stime) and KWin's own clock: a script that does
  `workspace.windowAdded.connect(...)` and `console.info(Date.now())` marks the moment the
  window exists without a single screendump.
- The desktop menu's 140 ms is not its rows: `build()` is ~20 ms of item creation, the rest is
  the click (the tool holds the button 50 ms) and Qt's popup. Since T38 the rows are made on
  the *press* (`DesktopMenu.rebuild()`, called from FolderView's press handler; `show()` only
  pops the menu up), which takes those 20 ms out of the number the user feels.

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

## Notes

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

## Reference animation frames (T48)

- `tools/vm/animref.py NAME --action ID --repeat N --sheet` films one action of a
  reference Windows VM over QMP: the input and the frames come from one script, so each
  frame has a time; frames (full screen PNG, only those that differ) go to
  `~/VMs/NAME-files/anim/<action>/<run>/` with `frames.json`, the sheet to
  `research/vm/NAME/anim/<action>.png`. `--action all` does the whole set.
- **The guest composites slowly**: the capture loop takes 150 PPM frames a second, but the
  Windows compositor over the basic display driver draws 8-30 a second, so a duration is
  good to ±50 ms and a 43-90 ms transition is one or two frames. Do not read a short
  duration off the frames; the exact keyframes are in the taskbar's own binary (below).
- The taskbar's group is **centred and moves** when a program's button joins it, so fixed
  x coordinates go stale between takes: `animref.py` finds the Start button each time by
  the light-blue of its four squares (`start_x`) and measures the rest from it. Windows 10's
  logo is white and its Start does not move - there the place is a constant.
- The Windows 11 taskbar's icons are **Lottie, compiled by LottieGen into C++/WinRT** in
  `Windows/SystemApps/MicrosoftWindows.Client.Core_cw5n1h2txyewy/Taskbar.View.dll`
  (`AnimatedVisuals::StartLight`, `TaskViewLight`, `SearchLight`, `Dashboard`) together with
  the shared button animations (`SharedAnimations`: press 0.8 in 167 ms, release to 1.02 in
  165 and to 1 in 500, entrance/minimize bounce 667 ms). No `.json`, no rasters; the marker
  names are UTF-16 strings in the dll, the keyframes are numbers in the LottieGen code.
  `~/VMs/win11-files/taskbar-scripts/` reads them out (public PDB from
  `msdl.microsoft.com` for the names, a small register emulator for the keyframes);
  `research/vm/win11/anim/decompile.md` has the tables.
- **The system dlls on a Windows VM's disk are WOF-compressed**: `ntfscat` and `7z` on the
  partition image give otherwise-sized files full of zeros (the real content is in an NTFS
  alternate stream). Read them from `sources/install.wim` of the same ISO with
  `7z x .../install.wim -oDIR '2/Windows/...'` - byte-identical to what the VM runs. The
  disk itself can be read without root: `qemu-img convert -O raw` (short qcow2 read) and
  `sfdisk`/`7z l` for the partitions; `qemu-storage-daemon`'s fuse export is refused here
  ("fusermount3: failed to open ... Permission denied").
## Window animations (T50)

- Window animations are one KWin **scripted effect of our own**,
  `plasma/kwin/effects/aeroshell-windowanim` (KPackage "KWin/Effect",
  `X-Plasma-API: javascript`), installed to `share/kwin/effects`. `styles/xp.json`, `10.json`
  and `11.json` turn it on and name the style in `apply.effects.config` -> `kwinrc
  [Effect-aeroshell-windowanim] Style=xp|10|11`; KWin's own `squash`, `squashaero`, `scale`,
  `maximize`, `fade` and `aeroglide` are turned off, so exactly one thing animates a window.
  The durations and curves per style are the table at the top of `contents/code/main.js`.
- **Style 7 does not use it** (T50 round 2): its windows are animated by AeroThemePlasma's
  own Aero effects, `squashaero` (minimize/restore, a scripted effect in `share/kwin/effects`)
  and `aeroglide` (open/close, a C++ plugin of `aeroshell-kwin-components`), which `styles/7.json`
  enables; the reviewer wanted the Aero perspective tilt kept for 7. `maximize` stays off
  there, as it was before T50.
- The minimize fade is **its own curve** (`fadeCurve` on the `Effect.Opacity` animation of
  `main.js`; `animate()`'s `animations[]` entries take a `curve` that overrides the global
  one): Windows keeps the window opaque until it is a sliver at the taskbar button, so 10 and
  11 use `InExpo` going in and `OutExpo` coming back. Measured on the frames: opaque to
  ~85-90 % of the animation.
- **The "Animation effects" switch of the taskbar settings (`aeroshellrc [Effects]
  Animations`, T49) carries to KWin**: `Aeroshell::Style::setAnimations()` writes `kwinrc
  [KDE] AnimationDurationFactor=0` and keeps the person's own value in `aeroshellrc [Effects]
  AnimationDurationFactor` (`-1` = kwinrc had no such key; switching on then deletes it).
  KWin re-reads kwinrc on its own - the animation stops without a session restart.
- A **new effect package needs no KWin restart**: `org.kde.kwin.Effects.listOfEffects`
  rescans the folder and `loadEffect` loads it, so `aeroshell-style apply` makes a fresh
  install work at once. Unload and load again after changing `main.js` (`unloadEffect` +
  `loadEffect`); KWin keeps the first copy otherwise.
- **`effect.readConfig()` returns nothing without `contents/config/main.xml`**: KWin builds
  the config object only for a package with the KConfigXT schema. With the schema an unset
  key reads the *schema's* default and not the JS one - that is why the duration entries
  default to `-1` ("the style's own number") and `Style` to an empty string. `html`/JSON
  typos there fail silently: the effect then animates with KWin's default style.
- **`animationTime()` is read when an animation starts**, not when the effect loads, so
  KWin's animation speed (`kwinrc [KDE] AnimationDurationFactor`, System Settings ->
  General Behaviour -> Animation speed) scales the numbers and 0 makes them instant - that
  is the stand-in for Windows' "Animation effects" switch. `0` also has to reach the effect:
  a duration cached at load only changes after the effect is reloaded.
- Frames on the stand: `tools/vm/winanim.py` (host) and `tools/vm/winanim_guest.py` (in the
  guest). `--tag NAME` names a take (`<style>/<action>-NAME` in `~/VMs/<VM>-shots/t50` and
  `<style>-<action>-NAME.png` in `research/`): that is how the same action is filmed with the
  "Animation effects" switch off beside the one with it on. **ScreenShot2 is at
  `/org/kde/KWin/ScreenShot2`, not `/KWin`** (the note above the VMs section names the
  interface only); `CaptureActiveScreen({}, fd, signature="a{sv}h")` from python-dbus. One frame is one **process** - a loop of 50 requests from one process,
  each on a fresh connection, returned 50 copies of one picture. The child processes are
  deliberately plain (no PIL: raw RGBA out, the host makes the PNG): a dozen PIL-importing
  children on 4 vCPUs start late and their frames land out of order.
- KWin's scripting API reaches `w.minimized = true/false` and `w.setMaximize(v, h)` (how the
  tool triggers an action) but **not a window's geometry**, so the frames use Dolphin's own
  remembered size. A program needs 50-600 ms to put its window up and it differs from run to
  run: `open` is filmed densely from moment 0 and the still frames are dropped afterwards.
- The host's **amdgpu loses the GL context under the guest** ("The CS has cancelled because
  the context is lost. This context is guilty of a hard recovery") and QEMU core-dumps
  during `aeroshell-style apply` - twice in a row on 08.12, before the T50 effect existed
  too. `VM_GL=0 tools/vm/run.sh NAME --headless` gets a pass through: KWin then composites
  with llvmpipe (27 fps) and ScreenShot2 works the same - but **nothing animates there at
  all**: `EffectsHandler::animationsSupported()` is the scene's, false on the software
  renderer, and `ScriptedEffect::supported()` returns it, so neither our effect nor
  `squashaero` loads - silently, no journal line, and `isEffectSupported` answers false for
  every effect of an exclusive category (even KWin's own `fade`/`scale`). Use `VM_GL=0` for
  `panelcheck.py` and the scenes, and the **GL** stand for frames of an animation. On either
  renderer `panelcheck.py` reports the 7/10/11 strips as CHANGED (the glass over a wallpaper
  drawn by llvmpipe) and XP at 0.00 %.

- **A QEMU crash can leave recently written files on the guest disk as 0 bytes**, and
  `cmake --install` then reports them "Up-to-date" (it keeps source mtimes) and does not put
  them back: after the crash of 08.12 twelve installed QML files and four applier binaries
  were empty, plasmashell failed with "Expected token `numeric literal'" at 1:1, and a clean
  rebuild still installed 0 bytes until the *installed* copies were deleted. Check
  `sudo find /usr/share/plasma/plasmoids -type f -size 0` (and the appliers in `/usr/bin`),
  and copy from `~/atp-setup/ours-src/...` rather than trusting the install step.
- **Frames of an animation from KWin on the GL stand**: one `python-dbus` helper per frame is
  ~200 ms even when forked, which is too coarse for a 167 ms press; forking a child per frame
  and starting them every 30 ms (each child makes its own D-Bus connection) gives a burst of
  ~30 ms frames - the children run in parallel and answer late, but each frame is taken at its
  request. An absolute pointer needs `/dev/uinput` (`sudo chmod 666 /dev/uinput`) and
  `UI_ABS_SETUP` with `HB1xiiiiii` (a `uinput_abs_setup` is 4 + 24 bytes, not 6 + 24):
  libinput otherwise logs "kernel bug: device has min == max on ABS_X" and ignores the device.
- **A panel whose background goes grey after `aeroshell-style apply`**: the panel takes the
  theme's `panel-background` only at a plasmashell start, so a shot taken right after an apply
  (`tools/vm/panelcheck.py --shoot`, which is `scenes.py --style …`) can show a white or grey
  taskbar at the right size and report "CHANGED, 44 %" on an untouchable panel. Apply, restart
  plasmashell, then shoot without another apply (T49 round 2).
- **A popup's own opening animation starts when the dialog is shown, not at
  `Component.onCompleted`**: Plasma makes the system tray's expanded representation with the
  applet, long before it maps the dialog, so a 150 ms slide begun on completion was over before
  the first composited frame (no frame of the opening ever caught it). Use
  `onShownDialogChanged` / `dialog.visible` (T49 round 2, `ExpandedRepresentation.qml`).

## XP's frame outline (T55)

- XP's minimize is **not** a shrinking window but its title bar drawn as an outline and collapsed
  into the taskbar button (`DrawAnimatedRects`). A scripted effect cannot draw it: the JS API
  has no painter and no timer. The effect is a small C++ plugin of ours,
  `plasma/kwin/effects/aeroshell-xp-outline` (a KWin `Effect`, built with
  `kcoreaddons_add_plugin(... INSTALL_NAMESPACE "kwin/effects/plugins")`); `styles/xp.json`
  enables it, the other styles disable it in their `disable` list.
- **The effect paints the outline itself, in `paintScreen`** - four thin strips with
  `GLVertexBuffer` + `ShaderBinder`, exactly as KWin's own "show paint" effect does: call
  `effects->paintScreen(...)` first, then map the rectangle with
  `viewport.mapToDeviceCoordinatesAligned(rect)` and subtract `viewport.renderOffset()`.
  `addRepaint(rect)` of the old and the new outline (not `addRepaintFull()`) keeps the
  compositor at the animation's own rate. `Rect()` as the outline means "draw nothing".
- **KWin's own `Workspace::outline()` is not usable for this** (T55 round 1 did and was sent
  back): it is a QML window of KWin's (`kwin/outline/plasma/outline.qml`, a `QuickWindow` whose
  content follows `Outline::setGeometry`). Driven at 60 geometry changes a second it does not
  follow them on this stand: the contour lagged, drifted to the screen's top-left corner and
  never reached the taskbar button, and its `Outline::hide()` is one-way anyway (it `destroy()`s
  the QML window while `show()` builds it only once, so a hidden outline is gone for the
  session). Its frame is the Plasma theme's `widgets/translucentbackground` too - a soft white
  rounded frame, not XP's 3 px dark line. Paint it yourself.
- **Frames of a 200 ms outline**: a dozen `ScreenShot2` children at once (winanim.py's own grid)
  starve the stand's compositor, and a whole take then holds only the first third of the
  animation - the end of the flight is never in the frames, which reads as "the contour does not
  reach the button". `winanim.py --times` takes a lighter grid, and the sheets of T55 were made
  from **one capture per take** (each moment its own run, the frame keeps its own ms).
- **A C++ effect's metadata must live in the plugin only.** Installing a copy of `metadata.json`
  to `share/kwin/effects/<id>/` makes KWin read it as a KPackage of type "KWin/Effect", warns
  "KPackageStructure … does not match requested format" and **never runs the effect** (it still
  answers `isEffectLoaded` true). `aeroglide` ships no such folder - `kcoreaddons_add_plugin`
  with an `INSTALL_NAMESPACE` of `kwin/effects/plugins` and `KWIN_EFFECT_FACTORY_SUPPORTED`
  is all. Also leave `"Id"` out of the `KPlugin` block, or KWin asks for it to be removed.
- **A changed C++ effect needs a new KWin**: `unloadEffect`/`loadEffect` re-reads a *scripted*
  effect but KWin keeps the C++ plugin it has mapped (`KPluginMetaData` is cached), so a rebuilt
  `.so` installed under a running KWin keeps answering with the old code - restart the session
  (`systemctl --user restart plasma-kwin_wayland.service` **kills plasmashell and leaves the
  user bus without `org.kde.KWin`** for a while; `sudo reboot` in the guest is the quick,
  reliable way). `cmake --install` will not relink a plugin from a JSON-only change: `touch` the
  sources of the plugin.
- The window itself is not animated: on minimize it is gone at once, on restore the style's
  scripted effect keeps it invisible (`Effect.Opacity` with `InExpo`, the `outline: true` entry
  of `aeroshell-windowanim`'s "xp" numbers) until the outline has reached its frame.
- **Style 7's window animation is split**: `styles/7.json` enables the scripted
  `aeroshell-windowanim` with `Style=7`, but only its `maximize` numbers are set; minimize,
  restore, open and close stay `null` so `squashaero` and `aeroglide` keep animating them (T50
  round 2's decision). A style's `config` block is what reaches KWin as
  `[Effect-aeroshell-windowanim] Style`, and `aeroshell-style apply` writes it - a hand run over
  ssh without the session env stops at `plasma-apply-lookandfeel` ("exit code -1") before the
  kwinrc writes, so use `scenes.apply()` when checking what a style really writes.
- **The Windows 11 settings page (`TaskbarSettingsPage.qml`) puts each switch at the row's right
  end**, and two things bite there: a `RowLayout` with `Layout.alignment: Qt.AlignRight` in a
  `ColumnLayout` was measured at zero width and left the switch and its "Вкл." hanging past the
  page's right edge (which read as "the switch is not drawn on 11"); and the page's
  `QQC2.ScrollBar` is drawn *over* the page's right edge, so a right-aligned row must keep a
  `Layout.rightMargin` of about `gridUnit`. Slack belongs in a filler `Item`, not in alignment.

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
- **A question is a Widgets program, not a QML dialog**: `aeroshell-confirm`
  (`libs/aeroshellstyle/dialogs/`) draws Windows' "Empty Recycle Bin" question with our QStyle
  and answers with its **exit status** (0 = Да, 1 = Нет) - the desktop runs it and empties the
  bin only in the `&&` part of the same `sh -c`. Like `aeroshell-run`, a change to its text is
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

## Snapping and Snap Assist (T57)

- **KWin 6.8 already snaps**: left/right within 20 px of the edge is the half, the same within
  the top or bottom quarter (`ElectricBorderCornerRatio`, 0.25) is that quarter, the top 5 px a
  maximize - checked in `Window::checkQuickTilingMaximizationZones`. It shows the preview
  before the button is let go (`Window::setElectricBorderMaximizing` -> `Workspace::outline()`).
  What a style sets is `kwinrc [Windows] ElectricBorderTiling/ElectricBorderMaximize/ElectricBorderCornerRatio`, through
  the applier's new **`apply.kwinrc`** block (group -> key -> value); XP turns both off (Windows
  XP has no snapping). Tiling needs no effect of ours; dragging the shared border of two tiled
  windows resizes both (`Tile::resizeFromGravity`), so SNAP-003 needs nothing either.
- **The preview's look is the Plasma theme's `widgets/translucentbackground`**, drawn by KWin's
  own `outline.qml` (KSvg FrameSvg). Breeze's is a drop shadow, invisible under our styles, so
  `tools/decorations/build_snap_hint.py` writes the 9-slice asset of Win10/Win11 (light / dark):
  a translucent veil and a 1 px line, rounded in 11. A *per-style QML hint* is not an option:
  `[Outline] QmlPath` is read once, when the outline window is first created, so a style change
  would need a KWin restart. 7 keeps AeroThemePlasma's SMOD Snap (`libkwin_effect_smodsnap`),
  which paints its own glass hint.
- **An effect's enabled state is sticky across styles**: `apply.effects` only names what it
  changes, so `libkwin_effect_smodsnap` (enabled by 7) stayed on in 10 and drew *its* hint
  there. Every style must name both what it turns on and what it turns off; 10/11/XP list SMOD
  Snap in `disable`.
- **Snap Assist is a C++ effect of ours** (`plasma/kwin/effects/aeroshell-snapassist`, 10/11
  only): a scripted effect has no painter, and a scripted QML one (`SceneEffect`) replaces the
  whole scene - it would hide the window that was just snapped. The effect paints in
  `paintScreen` after `effects->paintScreen` (thumbnails with `effects->drawWindow` +
  `setPositionTransformations`, as KWin's thumbnailaside does) and takes the mouse and keyboard
  with `startMouseInterception()` + `grabKeyboard()`; `EffectFrame` is **not** in the installed
  KWin headers, so the captions are a QImage from QPainter uploaded as a `GLTexture` - and that
  draw needs `glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA)`, or the transparent pixels come out
  as black bars.
- **The moment a snap is known is `Window::tileChanged`, not the geometry change**: the tile is
  committed after the window's new geometry, so `windowFrameGeometryChanged` still answers
  `quickTileMode() == None`. The selected window is tiled with the public
  `Window::handleQuickTileShortcut()` (the same path as Meta+Left), and the effect must not
  offer again for that window (a time guard).
- **KDE apps remember their window size in `~/.local/state/<app>staterc`** ("1366x768 screen:
  Width=..."), not in their rc: KWin's placement tracker is per-session only. A scene that
  leaves Dolphin snapped poisons every later `explorer` shot *and* `panelcheck` (the half-size
  window's bottom edge lands in the taskbar strip: XP then reported 10 % instead of 0.00 %).
  The T57 scenes use KCalc/Kate/Konsole, which no other scene uses, and `open_dolphin()` now
  untiles too (`setMaximize(false, false)` alone does not leave a quick tile).
- QMP: one `send-key` with Meta+Left does **not** reach KWin's Quick Tile (the modifier is not
  held); hold `meta_l`, send the arrow, release it - that is how the scenes snap.
