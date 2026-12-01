# XPLuna icon theme

Windows XP (Luna) icons for the `xp` style: the parts of the desktop a user
actually looks at — My Computer, folders, Recycle Bin, drives, the Control
Panel applets, the bundled programs, file types, tray status icons.

275 icons, six sizes each (16, 22, 32, 48, 64, 256); the battery states and the
start flag are drawn here (`extra/*.svg`), the rest comes from the two packs. Everything else falls
back to `hicolor`, `oxygen` and `breeze` (`Inherits` in `index.theme`), so a
missing icon is a Breeze icon, never a blank square.

## Where the pictures come from

Two packs by the Windows XP modding community, neither of them in this
repository (they are Microsoft-derived artwork, and the PNG pack alone is
157 MB):

| Pack | Used for | Notes |
|---|---|---|
| Windows XP High Resolution Icon Pack 2 | most icons | 500 PNG, 1024×1024, redrawn XP art |
| WinXP High Resolution Icon and Resource Pack 0.9.0.6 | file types, drives, devices | 410 ICO, 16/32/48/256; based on PaneXP, remakes by marchmountain |

`mapping.json` records which source picture became which freedesktop icon
name, so the theme can be rebuilt and every icon traced back to its source.
Attribution: the packs' own credits (marchmountain, viictor, graywiz, travis,
kfh83) apply to the pictures; the mapping and the build script are ours.

## Rebuilding

```sh
tools/icons/build_icon_theme.py \
    --png-pack ~/Downloads/xp-png/ \
    --ico-pack ~/Downloads/xp-ico/Icons \
    --out plasma/icons/XPLuna --clean
```

`--png-pack` is the folder holding `Windows XP Icons/`, `--ico-pack` the one
holding `Folders/`, `File Types/` and the other categories. The script writes
the PNGs and `index.theme`; the PNGs are committed, so building ATP needs
neither pack.

To see the result without touching the desktop:

```sh
mkdir -p /tmp/icontest/data/icons /tmp/icontest/config
cp -r plasma/icons/XPLuna /tmp/icontest/data/icons/
printf '[Icons]\nTheme=XPLuna\n' > /tmp/icontest/config/kdeglobals
XDG_CONFIG_HOME=/tmp/icontest/config XDG_DATA_DIRS=/tmp/icontest/data:/usr/share \
    kiconfinder6 computer
```

## Still missing

- Sounds: the XP sound scheme (`apply.sounds`) needs the real `.wav` files,
  which the install CD does not carry.
- A wallpaper: Bliss is Microsoft's photograph and stays out of the
  repository.
- The Start button flag (`start-here`): neither pack has the XP flag, and the
  panel draws its start button from its own SVG, so KDE menus still get
  Breeze's flag.
- `media-playback-pause` and `media-skip-*`: the packs only have play, stop
  and record.
- Symbolic icons: XP has none, so Dolphin's toolbars still fall back to
  Breeze's symbolic set.
- The 7 and 10/11 styles still point at `Windows 7 Aero` and Breeze; this
  theme is only wired up in `styles/xp.json`.
