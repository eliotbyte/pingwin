# Window animations (KWin effects)

## Window animations (T50)

- Window animations are one KWin **scripted effect of our own**,
  `plasma/kwin/effects/pingwin-windowanim` (KPackage "KWin/Effect",
  `X-Plasma-API: javascript`), installed to `share/kwin/effects`. `styles/xp.json`, `10.json`
  and `11.json` turn it on and name the style in `apply.effects.config` -> `kwinrc
  [Effect-pingwin-windowanim] Style=xp|10|11`; KWin's own `squash`, `squashaero`, `scale`,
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
- **The "Animation effects" switch of the taskbar settings (`pingwinrc [Effects]
  Animations`, T49) carries to KWin**: `Pingwin::Style::setAnimations()` writes `kwinrc
  [KDE] AnimationDurationFactor=0` and keeps the person's own value in `pingwinrc [Effects]
  AnimationDurationFactor` (`-1` = kwinrc had no such key; switching on then deletes it).
  KWin re-reads kwinrc on its own - the animation stops without a session restart.
- A **new effect package needs no KWin restart**: `org.kde.kwin.Effects.listOfEffects`
  rescans the folder and `loadEffect` loads it, so `pingwin-style apply` makes a fresh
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
  during `pingwin-style apply` - twice in a row on 08.12, before the T50 effect existed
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
- **A panel whose background goes grey after `pingwin-style apply`**: the panel takes the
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
  `plasma/kwin/effects/pingwin-xp-outline` (a KWin `Effect`, built with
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
  of `pingwin-windowanim`'s "xp" numbers) until the outline has reached its frame.
- **Style 7's window animation is split**: `styles/7.json` enables the scripted
  `pingwin-windowanim` with `Style=7`, but only its `maximize` numbers are set; minimize,
  restore, open and close stay `null` so `squashaero` and `aeroglide` keep animating them (T50
  round 2's decision). A style's `config` block is what reaches KWin as
  `[Effect-pingwin-windowanim] Style`, and `pingwin-style apply` writes it - a hand run over
  ssh without the session env stops at `plasma-apply-lookandfeel` ("exit code -1") before the
  kwinrc writes, so use `scenes.apply()` when checking what a style really writes.
- **The Windows 11 settings page (`TaskbarSettingsPage.qml`) puts each switch at the row's right
  end**, and two things bite there: a `RowLayout` with `Layout.alignment: Qt.AlignRight` in a
  `ColumnLayout` was measured at zero width and left the switch and its "Вкл." hanging past the
  page's right edge (which read as "the switch is not drawn on 11"); and the page's
  `QQC2.ScrollBar` is drawn *over* the page's right edge, so a right-aligned row must keep a
  `Layout.rightMargin` of about `gridUnit`. Slack belongs in a filler `Item`, not in alignment.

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
- **Snap Assist is a C++ effect of ours** (`plasma/kwin/effects/pingwin-snapassist`, 10/11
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
- **A window the offer hides is hidden with `Window::setHidden(true)`**, not by returning
  `false` from the effect's `paintWindow`: in 6.8 skipping a window there left every later
  frame with all windows and the panel black (only the wallpaper painted), and
  `multiplyOpacity(0)` did not take either; `setHidden` hides it and `drawWindow` still draws
  its thumbnail. Unhide in `close()`.
- The offer's grid grows with the number of windows (1x1, 2x1, 2x2, 2x3), each cell as tall
  as the widest window's picture, and the grid sits in the middle of the half: a fixed 2x3
  grid left one thumbnail small in a corner.
- KWin loads only effects built for its **exact** version ("was built for a different version of
  KWin" in the journal): after an update 7's glass, glow and aeroglide are silently gone and Start
  looks black. `setup-atp.sh ours` rebuilds them (`stale_effects`); then reboot the VM.
