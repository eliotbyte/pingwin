# XPLuna-Cursors

Windows XP's cursors as an Xcursor theme: 15 cursors and 48 aliases
(`left_ptr`, `hand2`, `xterm`, `watch`, `left_ptr_watch`, the resize arrows,
`not-allowed`, `pencil`, `up_arrow`, `help`), each at 32 and 64 px.

## Where they come from

The real XP cursors, from the install CD
(`Windows XP Professional 64-bit Corporate Edition.iso` used for research in
`~/VMs`): `AMD64/LARROW.CU_`, `LBEAM` (`LIBEAM`), `LWAIT`, `LCROSS`, `LMOVE`,
`LNS`, `LWE`, `LNWSE`, `LNESW`, `LNODROP`, `LAPPSTRT`, `HARROW`, `PEN_M`,
`UP_M`, `HELP_M`. Each `*.CU_` is a one-file cabinet holding a 32x32 `.cur`;
its hotspot comes from the `.cur` header.

## Rebuilding

```sh
7z x -y "<xp.iso>" "AMD64/LARROW.CU_" ...      # into a folder
7z x -y AMD64/LARROW.CU_                        # each cabinet -> larrow.cur
tools/cursors/make_cursors.py --cur-dir <folder> --out plasma/cursors/XPLuna-Cursors
```

Needs ImageMagick (`convert`, because Pillow drops a `.cur`'s AND mask) and
`xcursorgen` (from `x11-apps`). The generated cursors are committed, so
building ATP needs neither.

An Xcursor theme keeps its files in a `cursors/` subfolder - `kreadconfig`
and `plasma-apply-cursortheme` only see themes laid out that way.

## Not done

- XP's *animated* busy cursor: the CD's `.ani` files are not converted yet,
  `watch` is the static hourglass.
- Only 32 and 64 px exist; other sizes are scaled by the cursor loader.
