#!/bin/bash
# Translations of the Alt+Tab switchers (plasma/kwin/tabbox), in one step.
#
#   tools/i18n/tabbox-po.sh [LANG...]          (default LANG: ru)
#
# The switchers are KWin QML packages, not plasmoids, so their strings do not
# live in a package's contents/locale: they share one domain, aeroshell-tabbox,
# whose .mo is installed to /usr/share/locale/<lang>/LC_MESSAGES/ (KI18n looks
# a domain up there). `i18nd("aeroshell-tabbox", ...)` is how the QML asks.
#
# 1. collects every i18n()/i18nd() string of the packages' QML into
#    plasma/kwin/tabbox/translate/template.pot;
# 2. creates or updates translate/<lang>.po (new strings come in empty, strings
#    that are gone are commented out by msgmerge);
# 3. compiles it to plasma/kwin/tabbox/locale/<lang>/LC_MESSAGES/aeroshell-tabbox.mo,
#    which CMake installs.
#
# Translate the empty msgstr "" in the .po, then run it again. Commit the .po
# and the .mo.
set -euo pipefail

cd "$(dirname "$0")/../.."
DIR=plasma/kwin/tabbox
DOMAIN=aeroshell-tabbox
LANGS=("${@:-ru}")
mkdir -p "$DIR/translate"

mapfile -t FILES < <(find "$DIR" -path '*/contents/ui/*.qml' | sort)
xgettext --from-code=UTF-8 -C --no-location --package-name="$DOMAIN" \
    -ki18n:1 -ki18nd:2 -ki18nc:1c,2 -ki18ndc:2c,3 \
    -o "$DIR/translate/template.pot" "${FILES[@]}"

for lang in "${LANGS[@]}"; do
    po=$DIR/translate/$lang.po
    if [[ -f $po ]]; then
        msgmerge --quiet --update --backup=none --no-fuzzy-matching "$po" "$DIR/translate/template.pot"
    else
        msginit --no-translator --locale="$lang.UTF-8" -i "$DIR/translate/template.pot" -o "$po" 2>/dev/null
    fi
    out=$DIR/locale/$lang/LC_MESSAGES/$DOMAIN.mo
    mkdir -p "$(dirname "$out")"
    msgfmt --check -o "$out" "$po"
    left=$(msgattrib --untranslated "$po" | grep -c '^msgid ' || true)
    echo "$po: $(( left > 0 ? left - 1 : 0 )) untranslated -> $out"
done
