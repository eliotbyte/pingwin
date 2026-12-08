# Measuring speed and filming animations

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
