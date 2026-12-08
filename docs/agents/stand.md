# The test stand: VMs, building, screenshots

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
  `pingwinstyle-test::qmlSingleton` fails with "module org.aeroshell.style is not installed".
  `QT_QML_OUTPUT_DIRECTORY` then defaults to `${CMAKE_BINARY_DIR}/bin`, which is what
  `QML_IMPORT_DIR` in `autotests/CMakeLists.txt` expects. Tests: 15 (StyleTest) + 10 (apply). `StyleTest::stylePalette` loads the clock plasmoid's
  `StylePalette.qml` from `plasma/plasmoids/`, so the harness needs `plasma/` next to `libs/` and `styles/`.
- The clock plasmoid (`io.gitgud.wackyideas.digitalclocklite`) now imports `org.aeroshell.style`:
  without `libs/pingwinstyle` installed it fails to load. Install that first.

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
- A tabbox package (`share/kwin/tabbox/NAME`, T58) is read once and kept for the whole KWin
  session: an edited `main.qml` reaches the screen only after a reboot, reconfigure or another
  `LayoutName` does not reload it. While working on one, `cp -r` it to a second name and set that
  in kwinrc - a name KWin has not seen yet loads from disk.
- KWin draws its own icons (the tabbox's `model.icon` is a QIcon): a switched style keeps the
  previous style's icons in the Alt+Tab until `plasma-changeicons <Theme>` tells KWin of the new
  one. `scenes.py` sends it after the style's keys; a fresh login gets them anyway.
- Shift+Tab inside the switcher is Alt+Shift to xkb: with `grp:alt_shift_toggle` in the VM's X11
  options (from `/etc/default/keyboard`) the session switches the keyboard layout and the tab box
  closes - KDE's own `thumbnail_grid` does the same. neon-6.8b has the option cleared
  (`localectl status`: no X11 Options), so Shift+Tab pages back there.
- A GUI program started over ssh without `XDG_CURRENT_DESKTOP=KDE` has no KDE platform theme: its
  icons keep the colour in the SVG (black in dark modes). Not a bug of ours; start it through
  `scenes.py` (which sets it) or `systemd-run --user` (T79).
