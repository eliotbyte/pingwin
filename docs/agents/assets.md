# Icons, cursors, window frames

## Windows 10 icons (T73)

- `plasma/icons/XPLuna`'s XP packs are not the only icon set: `styles/10.json` names `Win10`,
  built by `tools/icons/build_win10_theme.py` from the B00merang pack in `research/icon-packs/`
  into the git-ignored `icons-build/Win10` (`--check`: real files, no symlinks). Microsoft's
  artwork, so only the generator and `tools/icons/win10-mapping.json` are committed;
  `setup-atp.sh ours` installs the folder to `/usr/share/icons/Win10` when it is there.
- A style's icon theme that is not installed falls back to `breeze` in `applyplan.cpp` step 2b
  (with a warning), because writing the name alone leaves the desktop without icons. The
  test creates `icons/XPLuna` and `icons/Win10` under `XDG_DATA_HOME` (test mode) for that.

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

## Program names and icons (T68)

- The applier writes our `.desktop` files into `~/.local/share/applications`, keyed by a
  `X-Pingwin-App=` marker: a file without the marker is the person's own and is never written.
  Shared names live in `misc/apps.json` -> `/usr/share/pingwin/apps.json`; a style's
  `apply.apps` adds its theme's icon names and its own wording. `pingwinrc [Apps] Names=false`
  turns it all off. After writing, `kbuildsycoca6` must run or the menus keep the old names.
- The **window title cannot be renamed** this way: KMainWindow appends
  `QGuiApplication::applicationDisplayName()`, which KAboutData takes from the program's own
  string, not from its .desktop. A renamed .desktop leaves "Домашняя папка — Dolphin" as it is.
- `tools/icons/draw_win10_trash.py` draws the Recycle Bin over the B00merang pack's (a
  see-through basket that reads as a mug at 48 px); `build_win10_theme.py --own
  tools/icons/win10-own` puts those PNGs in first.

