# Style wallpapers

Each style's own wallpaper, in a dark version where Windows had one:

| Package | Picture | Sizes |
|---|---|---|
| `XPLuna` | Windows XP, Bliss, and a night Bliss | 1920x1080 + dark |
| `Seven` | Windows 7, Harmony (`aero.msstyles` wallpaper) | 1920x1200 + dark |
| `Ten` | Windows 10, Hero | 1920x1200 |
| `Eleven` | Windows 11, Bloom | 1920x1200 + dark |

The pictures are Microsoft's, taken from the research material in `research/`
(Win7/Win10/Win11 theme data, the XP install CD): the repository's Microsoft
disclaimer applies, and a style picks its own with `[Wallpaper] Image=` in
`styles/<family>.json`. Plasma's image wallpaper takes `images_dark` by itself
when the scheme is dark.

## Where it comes from

`XPLuna` holds two pictures chosen by the project owner and committed as they
are: Bliss in high resolution (`images/1920x1080.png`) and a night version of
it (`images_dark/1920x1080.png`), a separate picture rather than a darkened
copy. Bliss is Microsoft's photograph: the repository's usual Microsoft
disclaimer applies.

## Layout

```
XPLuna/
├── metadata.json                       # KPlugin.Name = "Windows XP (Bliss)"
└── contents/
    ├── images/      1920x1080.png      # light: Bliss
    └── images_dark/ 1920x1080.png      # dark: Bliss at night
```

Plasma's image wallpaper picks `images_dark` by itself when the light/dark
scheme is dark; the sizes are picked by the screen. `styles/xp.json` sets
`[Wallpaper] Image=XPLuna`, which is how a look-and-feel package selects a
wallpaper.
