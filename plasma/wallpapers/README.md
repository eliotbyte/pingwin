# XPLuna wallpapers

Windows XP's own wallpaper, **Bliss**, in two sizes (1920x1200 and
2560x1600) and in a dark version for the dark mode.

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
