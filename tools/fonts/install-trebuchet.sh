#!/bin/bash
# Install Trebuchet MS, the Windows XP window title font (styles/xp.json,
# fonts.windowTitle: Trebuchet MS 10 bold).
#
#   tools/fonts/install-trebuchet.sh            # system-wide (sudo or doas)
#   tools/fonts/install-trebuchet.sh --user     # into ~/.local/share/fonts
#
# The font is not in the repository: it comes from Microsoft's "Core fonts for
# the Web" package (trebuc32.exe, the same file ttf-mscorefonts-installer and
# the distributions' msttcorefonts packages download), checked by its SHA-256
# and unpacked with cabextract. Using it means accepting Microsoft's EULA for
# those fonts (it is inside the archive). Does nothing if Trebuchet MS is
# already installed.
set -euo pipefail

URLS=(
    https://downloads.sourceforge.net/corefonts/trebuc32.exe
    https://sourceforge.net/projects/corefonts/files/the%20fonts/final/trebuc32.exe/download
)
SHA256=5a690d9bb8510be1b8b4fe49f1f2319651fe51bbe54775ddddd8ef0bd07fdac9

# No `fc-list | grep -q` under pipefail: grep stops reading early, fc-list
# dies of SIGPIPE and the check fails although the font is there.
families=$(fc-list : family)
if grep -qx 'Trebuchet MS' <<<"$families"; then
    echo "Trebuchet MS is already installed"
    exit 0
fi

if [[ ${1:-} == --user ]]; then
    DEST=${XDG_DATA_HOME:-$HOME/.local/share}/fonts/trebuchet-ms
    SU=()
else
    DEST=/usr/share/fonts/truetype/trebuchet-ms
    SU=(sudo)
    command -v sudo >/dev/null || SU=(doas)
fi

if ! command -v cabextract >/dev/null; then
    echo "cabextract is needed (apt install cabextract / dnf install cabextract / pacman -S cabextract)" >&2
    exit 1
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for url in "${URLS[@]}"; do
    curl -fsSL --retry 2 -o "$tmp/trebuc32.exe" "$url" && break || true
done
[[ -s $tmp/trebuc32.exe ]] || { echo "could not download trebuc32.exe" >&2; exit 1; }
echo "$SHA256  $tmp/trebuc32.exe" | sha256sum -c --quiet - || { echo "trebuc32.exe: wrong checksum" >&2; exit 1; }

cabextract -q -L -d "$tmp/fonts" -F 'trebuc*.ttf' "$tmp/trebuc32.exe"
"${SU[@]}" mkdir -p "$DEST"
"${SU[@]}" install -m 644 "$tmp"/fonts/trebuc*.ttf "$DEST/"
"${SU[@]}" fc-cache -f "$DEST" >/dev/null 2>&1 || true
echo "Trebuchet MS installed in $DEST"
