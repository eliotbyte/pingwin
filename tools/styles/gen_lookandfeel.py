#!/usr/bin/env python3
"""Generate Plasma look-and-feel packages from style descriptions.

Each file in styles/ describes one family (xp, 7, 10, 11). For every
variant and mode in it, one look-and-feel package is generated:

    org.aeroshell.<family>.<variant>.<mode>/
        metadata.json
        contents/defaults
        contents/previews/...

Style file format (JSON):

    family, name, authors, license, website   package metadata
    lookandfeel   {"file/Group": {key: value}}  written to contents/defaults
    apply         settings Plasma cannot apply from a look-and-feel package
                  (Kvantum theme, cursor size, fonts, KWin effects, ...);
                  read by the style applier, not by this script
    variants      {variant: {name, lookandfeel?, apply?, modes}}
    modes         {light|dark: {previews, lookandfeel?, apply?}}

"lookandfeel" and "apply" are merged top level -> variant -> mode, later
levels override earlier ones key by key.

Plasma only applies the groups it knows from contents/defaults and
silently ignores the rest, so unknown groups are an error here.

The family, variant and mode are stored in metadata.json under
"X-Aeroshell-Style". Plasma records the applied package id in
kdeglobals [KDE] LookAndFeelPackage, which is how our components find the
current style.

Usage: gen_lookandfeel.py --source-dir REPO --out OUTDIR styles/7.json ...
"""

import argparse
import json
import shutil
import sys
from pathlib import Path

ID_PREFIX = "org.aeroshell"
MODES = ("light", "dark")
MODE_NAMES = {"light": "Light", "dark": "Dark"}

# Groups the Plasma look-and-feel manager reads from contents/defaults
# (checked against libklookandfeel in Plasma 6.6).
KNOWN_GROUPS = {
    "kdeglobals/General",
    "kdeglobals/Icons",
    "kdeglobals/KDE",
    "kdeglobals/WM",
    "kcminputrc/Mouse",
    "kwinrc/org.kde.kdecoration2",
    "kwinrc/WindowSwitcher",
    "kwinrc/DesktopSwitcher",
    "kwinrc/Windows",
    "plasmarc/Theme",
    "plasmashellrc/Shell",
    "KSplash",
    "Wallpaper",
}


class StyleError(Exception):
    pass


def merge(*layers):
    """Merge {group: {key: value}} dicts, later layers win per key."""
    out = {}
    for layer in layers:
        for group, entries in (layer or {}).items():
            out.setdefault(group, {}).update(entries)
    return out


def package_id(family, variant, mode):
    return f"{ID_PREFIX}.{family}.{variant}.{mode}"


def format_value(value):
    if isinstance(value, bool):
        return "true" if value else "false"
    return str(value)


def defaults_text(lookandfeel, where):
    lines = []
    for group in sorted(lookandfeel):
        if group not in KNOWN_GROUPS:
            raise StyleError(
                f"{where}: group '{group}' is not applied by Plasma's "
                f"look-and-feel manager; move it to 'apply'")
        header = "".join(f"[{part}]" for part in group.split("/"))
        lines.append(header)
        for key in sorted(lookandfeel[group]):
            lines.append(f"{key}={format_value(lookandfeel[group][key])}")
        lines.append("")
    return "\n".join(lines)


def metadata(style, family, variant, variant_name, mode, modes):
    mode_name = MODE_NAMES[mode]
    style_info = {"Family": family, "Variant": variant, "Mode": mode}
    for other in modes:
        style_info[MODE_NAMES[other]] = package_id(family, variant, other)
    return {
        "KPackageStructure": "Plasma/LookAndFeel",
        "KPlugin": {
            "Authors": style.get("authors", []),
            "Category": "",
            "Description": f"{style['name']} {variant_name} style, {mode_name.lower()}",
            "Icon": "user-desktop",
            "Id": package_id(family, variant, mode),
            "License": style.get("license", ""),
            "Name": f"{style['name']} {variant_name} ({mode_name})",
            "Version": "1.0",
            "Website": style.get("website", ""),
        },
        "X-Aeroshell-Style": style_info,
        "X-KDE-ParentApp": "org.kde.plasmashell",
        "X-Plasma-APIVersion": "2",
    }


def generate(style_path, source_dir, out_dir):
    style = json.loads(style_path.read_text(encoding="utf-8"))
    family = style.get("family")
    if not family or "name" not in style:
        raise StyleError(f"{style_path}: 'family' and 'name' are required")

    generated = []
    for variant, vdesc in style.get("variants", {}).items():
        modes = vdesc.get("modes", {})
        for mode in modes:
            if mode not in MODES:
                raise StyleError(f"{style_path}: unknown mode '{mode}' in '{variant}'")
        for mode, mdesc in modes.items():
            where = f"{style_path}:{variant}.{mode}"
            lookandfeel = merge(style.get("lookandfeel"),
                                vdesc.get("lookandfeel"),
                                mdesc.get("lookandfeel"))
            defaults = defaults_text(lookandfeel, where)
            meta = metadata(style, family, variant, vdesc.get("name", variant),
                            mode, modes)
            previews = mdesc.get("previews")
            if not previews:
                raise StyleError(f"{where}: 'previews' is required")
            src = source_dir / previews
            if not src.is_dir():
                raise StyleError(f"{where}: previews directory '{src}' not found")

            pkg = out_dir / package_id(family, variant, mode)
            if pkg.exists():
                shutil.rmtree(pkg)
            contents = pkg / "contents"
            contents.mkdir(parents=True)
            (contents / "defaults").write_text(defaults, encoding="utf-8")
            (pkg / "metadata.json").write_text(
                json.dumps(meta, indent=4, ensure_ascii=False) + "\n",
                encoding="utf-8")
            shutil.copytree(src, contents / "previews")
            generated.append(pkg.name)
    return generated


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--source-dir", type=Path, required=True,
                        help="repository root; previews paths are relative to it")
    parser.add_argument("--out", type=Path, required=True,
                        help="directory to write the packages to")
    parser.add_argument("styles", type=Path, nargs="+")
    args = parser.parse_args()

    args.out.mkdir(parents=True, exist_ok=True)
    try:
        for style_path in args.styles:
            for name in generate(style_path, args.source_dir, args.out):
                print(name)
    except (StyleError, json.JSONDecodeError) as e:
        print(f"gen_lookandfeel: {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
