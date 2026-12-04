#!/bin/bash
# Translations of one Plasma package (applet or containment), in one step.
#
#   tools/i18n/plasmoid-po.sh [--extra DIR] PACKAGE_DIR [LANG...]     (default LANG: ru)
#
# PACKAGE_DIR is the folder with metadata.json and contents/, e.g.
# plasma/plasmoids/io.gitgud.wackyideas.panel
#
# --extra DIR   also collects the i18n() strings of the package's C++ sources
#               (*.cpp, *.h under DIR): a package with a C++ side (SevenStart,
#               the tray, the desktop containment) keeps them in
#               plasma/plasmoids/src/<name>, and its menu is half QML and half
#               C++ - one domain, one .po.
#
# 1. collects every i18n()/i18nc()/i18np()/i18ncp() string of contents/ui/**/*.qml
#    into PACKAGE_DIR/translate/template.pot;
# 2. creates or updates PACKAGE_DIR/translate/LANG.po (new strings come in
#    empty, strings that are gone are commented out by msgmerge);
# 3. compiles it to contents/locale/LANG/LC_MESSAGES/plasma_applet_<Id>.mo,
#    where Plasma looks for the package's own translations.
#
# Translate the empty msgstr "" in LANG.po, then run it again to compile.
# Commit the .po and the .mo. Prints how many strings are still untranslated.
set -euo pipefail

EXTRA=()
while [[ ${1:-} == --extra ]]; do
    EXTRA+=("${2:?--extra needs a directory}")
    shift 2
done

PKG=${1:?package dir}
shift
LANGS=("${@:-ru}")
[[ -f $PKG/metadata.json ]] || { echo "$PKG: no metadata.json" >&2; exit 1; }
ID=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["KPlugin"]["Id"])' "$PKG/metadata.json")
DOMAIN=plasma_applet_$ID
mkdir -p "$PKG/translate"

mapfile -t FILES < <({ find "$PKG/contents" -name '*.qml' -o -name '*.js'
    for dir in "${EXTRA[@]}"; do find "$dir" -name '*.cpp' -o -name '*.h'; done; } | sort)
xgettext --from-code=UTF-8 -C --no-location --package-name="$ID" \
    -ki18n:1 -ki18nc:1c,2 -ki18np:1,2 -ki18ncp:1c,2,3 \
    -o "$PKG/translate/template.pot" "${FILES[@]}"

for lang in "${LANGS[@]}"; do
    po=$PKG/translate/$lang.po
    if [[ -f $po ]]; then
        msgmerge --quiet --update --backup=none --no-fuzzy-matching "$po" "$PKG/translate/template.pot"
    else
        msginit --no-translator --locale="$lang.UTF-8" -i "$PKG/translate/template.pot" -o "$po" 2>/dev/null
    fi
    out=$PKG/contents/locale/$lang/LC_MESSAGES/$DOMAIN.mo
    mkdir -p "$(dirname "$out")"
    msgfmt --check -o "$out" "$po"
    left=$(msgattrib --untranslated "$po" | grep -c '^msgid ' || true)
    # msgattrib counts the header's empty msgid as one entry
    echo "$po: $(( left > 0 ? left - 1 : 0 )) untranslated -> $out"
done
