# Style wallpapers

Each style's own wallpaper, in a dark version where Windows had one:

| Package | Picture | Sizes |
|---|---|---|
| `XPLuna` | Windows XP, Bliss | 1920x1200, 2560x1600 + dark |
| `Seven` | Windows 7, Harmony (`aero.msstyles` wallpaper) | 1920x1200 + dark |
| `Ten` | Windows 10, Hero | 1920x1200 |
| `Eleven` | Windows 11, Bloom | 1920x1200 + dark |

The pictures are Microsoft's, taken from the research material in `research/`
(Win7/Win10/Win11 theme data, the XP install CD): the repository's Microsoft
disclaimer applies, and a style picks its own with `[Wallpaper] Image=` in
`styles/<family>.json`. Plasma's image wallpaper takes `images_dark` by itself
when the scheme is dark.

## Where it comes from

`Bliss.jpg` is the picture Windows XP installed into
`C:\WINDOWS\Web\Wallpaper`; it is taken here from the XP install CD used for
research (`AMD64/BLISS.JP_`, a one-file cabinet with the 800x600 JPEG). It is
Microsoft's photograph: the repository's usual Microsoft disclaimer applies,
and it is the one asset here that is used unchanged rather than redrawn.

The dark version is the same picture (`-brightness-contrast -45x0` and a
`#14264a` tint at 55%), so light and dark come from one source.

## Layout

```
XPLuna/
├── metadata.json                       # KPlugin.Name = "Windows XP (Bliss)"
└── contents/
    ├── images/      1920x1200.jpg 2560x1600.jpg      # light
    └── images_dark/ 1920x1200.jpg 2560x1600.jpg      # dark
```

Plasma's image wallpaper picks `images_dark` by itself when the light/dark
scheme is dark; the sizes are picked by the screen. `styles/xp.json` sets
`[Wallpaper] Image=XPLuna`, which is how a look-and-feel package selects a
wallpaper.

## Rebuilding

```sh
7z x -y "<xp.iso>" "AMD64/BLISS.JP_" && 7z x -y AMD64/BLISS.JP_
convert bliss.jpg -resize 2560x1920 -gravity center -crop 2560x1600+0+80 +repage -quality 92 2560x1600.jpg
convert bliss.jpg -resize 2560x1920 -gravity center -crop 2560x1600+0+80 +repage \
        -brightness-contrast -45x0 -fill "#14264a" -colorize 55% -quality 92 2560x1600.jpg
```

The 800x600 original is upscaled, so it is soft at 2560 - a higher-resolution
Bliss would be better if one ever turns up.
