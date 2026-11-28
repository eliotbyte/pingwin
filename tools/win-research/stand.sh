#!/bin/sh
# Copy the stand page into research/ and list the extracted datasets.
# Then serve it with: python3 -m http.server 8765 --directory research
set -e
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
R="$ROOT/research"
mkdir -p "$R"
cp -r "$ROOT/tools/win-research/stand/." "$R/"
# Windows fonts for the stand (extracted earlier from the Windows 7 image).
F="$HOME/.local/share/fonts/windows7"
mkdir -p "$R/fonts"
for f in framd framdit tahoma tahomabd trebuc trebucbd segoeui segoeuib segoeuisl segoeuil segmdl2 SegoeIcons SegUIVar lucon; do
  [ -f "$F/$f.ttf" ] && cp -u "$F/$f.ttf" "$R/fonts/"
done
# Windows XP fonts (older versions, extracted from the XP image) under their
# own family names, so XP scenes do not pick up the Windows 7 versions.
X="$HOME/VMs/xp-files/more"
mkdir -p "$R/fonts/xp"
for f in framd framdit tahoma tahomabd trebuc trebucbd; do
  [ -f "$X/$f.ttf" ] && cp -u "$X/$f.ttf" "$R/fonts/xp/"
done
# Glyph atlases rendered like GDI (see bitmapfont.py).
B="$ROOT/tools/win-research/bitmapfont.py"
if [ -f "$X/tahoma.ttf" ]; then
  python3 "$B" "$X/tahoma.ttf" 11 mono "$R/fonts/xp/tahoma-11"
  python3 "$B" "$X/tahomabd.ttf" 11 mono "$R/fonts/xp/tahomabd-11"
  python3 "$B" "$X/trebucbd.ttf" 13 gray "$R/fonts/xp/trebucbd-13"
  python3 "$B" "$X/framd.ttf" 19 gray "$R/fonts/xp/framd-19"
  python3 "$B" "$X/framdit.ttf" 19 gray "$R/fonts/xp/framdit-19"
fi
cd "$R"
python3 - > datasets.json <<'PY'
import json, os
sets = []
for root, dirs, files in sorted(os.walk('.')):
    name = os.path.relpath(root, '.')
    if 'properties.json' in files:
        sets.append({'name': name, 'kind': 'theme'})
    elif 'index.json' in files:
        sets.append({'name': name, 'kind': 'markup'})
print(json.dumps(sets))
PY
cat datasets.json
