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
- The 7 style still points at `Windows 7 Aero` (upstream's theme) and 11 at
  Breeze; XPLuna is wired up in `styles/xp.json`, Win10 in `styles/10.json`.

# Win10 icon theme

Windows 10's pictures for the `10` style: `tools/icons/build_win10_theme.py`
builds them from the B00merang Windows 10 pack (`github.com/B00merang-Artwork/Windows-10`),
which lives outside the repository, in `research/icon-packs/b00merang-windows-10`.
The pictures are Microsoft's and have no licence of their own, so **nothing
built from the pack is committed**: the generator and its name table
(`tools/icons/win10-mapping.json`, 270 names: folders, drives, the empty and
full Recycle Bin, file types, programs, tray) are in git, the theme is not.

```sh
tools/icons/build_win10_theme.py          # -> icons-build/Win10 (git-ignored)
tools/icons/build_win10_theme.py --check  # every name a real file, no symlinks
tools/vm/setup-atp.sh ours                # installs icons-build/Win10 as /usr/share/icons/Win10
```

`setup-atp.sh ours` installs the theme only when `icons-build/Win10` is there.
Without it `styles/10.json` still names `Win10`, and the applier notices the
theme is not installed: it writes `breeze` into `kdeglobals [Icons] Theme`
with a warning instead, so a build without the pack has Breeze icons, not
blank squares. The theme inherits `hicolor`, `oxygen` and `breeze` itself, so
a name the pack does not have falls back the same way.

Sizes 16, 22, 32, 48, 64, 128 and 256 from the pack's rasters (resized with
Pillow), plus the pack's SVGs in `scalable/` and its own `-symbolic` set under
the pack's names. What the pack does not have are five of the names XP's table
lists - `edit-rename` and the tray's `task-attention` and `notification-*` -
and the Windows file types and aliases the pack spells another way: those are
mapped onto its own pictures in `win10-mapping.json` (`text-plain` from
`text-x-generic`, `application-x-*` from the `gnome-mime-*` set, `drive-*`
from `devices/`), and a name nothing maps to comes from Breeze.

