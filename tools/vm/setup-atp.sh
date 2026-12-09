#!/bin/bash
# Run INSIDE a test VM: install AeroThemePlasma for the VM's Plasma
# version, then build our new parts (libs/pingwinstyle, look-and-feel
# packages from styles/) from this repository on top.
#
#   tools/vm/ssh.sh NAME bash /mnt/repo/tools/vm/setup-atp.sh [base|ours|all|session]
#
#   base  upstream ATP and its components at the Plasma/<version> branches
#         (what users have today). On Plasma 6.8 everything but the
#         aerothemeplasma tree itself: ours replaces it.
#   ours  our tree from /mnt/repo (current working tree). On Plasma 6.8
#         (the neon-6.8 VM) the whole tree, built from its own CMakeLists;
#         on 6.6/6.7 only the version-independent parts plus QML copies.
#   all   both (default)
#   session  log the VM into the AeroThemePlasma session from the next boot,
#            without its first-run wizard (run after base; then reboot)
#
# Logs go to ~/atp-setup/*.log. Needs sudo without password (create.sh sets it).
set -euo pipefail

WHAT=${1:-all}
WORK=$HOME/atp-setup
mkdir -p "$WORK"
cd "$WORK"

# From the package: plasmashell --version needs a display and crashes over SSH.
plasma=$(dpkg-query -W -f='${Version}' plasma-workspace 2>/dev/null | grep -oE '^([0-9]+:)?[0-9]+\.[0-9]+' | sed 's/^[0-9]*://')
[[ -n $plasma ]] || { echo "plasma-workspace not installed" >&2; exit 1; }
BRANCH=Plasma/$plasma
echo "Plasma $plasma -> branch $BRANCH"

log() { echo "== $*"; }

# No pipe into grep -q here: with pipefail, grep closing early fails the pipe.
has_candidate() {
    local c
    c=$(LC_ALL=C apt-cache policy "$1" 2>/dev/null) || return 1
    [[ $c == *"Candidate: "* && $c != *"Candidate: (none)"* ]]
}

installed() {
    [[ $(dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null) == installed ]]
}

deps() {
    log "build dependencies"
    # From INSTALL.md (Ubuntu section) plus what our parts need. Ubuntu names;
    # KDE neon (Plasma 6.8 VM) calls a few of them differently (ALT below), and
    # has no Qt 6 Kvantum - a package with no candidate is skipped with a note.
    local want=(
        build-essential cmake ninja-build curl git rsync
        python3 libqt6virtualkeyboard6 libqt6multimedia6 libqt6core5compat6 libplasma5support6 libkdecorations3-dev
        libkf6colorscheme-dev libkf6i18n-dev libkf6iconthemes-dev libkf6kcmutils-dev libkirigami-dev libkf6kio-dev
        libkf6notifications-dev libkf6svg-dev libkf6crash-dev libkf6globalaccel-dev libplasma-dev libplasmaactivities-dev
        libxcb-composite0-dev libxcb-randr0-dev libxcb-shm0-dev libxcb-damage0-dev libepoxy-dev libqt6svg6-dev
        kwin-dev plasma-wayland-protocols libkf6qqc2desktopstyle-dev libplasma5support-dev libkf6auth-dev libkf6newstuff-dev
        libkf6notifyconfig-dev libkf6attica-dev libkf6runner-dev libkf6dbusaddons-dev libkf6sonnet-dev libkf6xmlgui-dev
        libkf6coreaddons-dev libkf6widgetsaddons-dev libkf6guiaddons-dev qt6-base-dev qt6-5compat-dev qml-module-org-kde-qqc2desktopstyle
        libplasmaactivitiesstats-dev plasma-workspace-dev libkf6statusnotifieritem-dev qml6-module-org-kde-kirigamiaddons-sounds liblayershellqtinterface-dev libpolkit-qt6-1-dev
        qt6-base-private-dev qt6-declarative-private-dev qt6-wayland-dev qt6-wayland-private-dev libkf6package-dev libkf6config-dev
        qt6-declarative-dev libksysguard-dev libplasmaactivitiesstats-dev libkf6service-dev libkf6windowsystem-dev libdrm-dev
        wayland-protocols qt-style-kvantum cabextract
        # notify-send: the notification scenes and NOTIF-001's check use it, and
        # a bare Kubuntu/neon image has no libnotify's program.
        libnotify-bin
    )
    declare -A ALT=(
        [libplasma5support6]=plasma5support [libplasma5support-dev]=plasma5support-dev
        [libplasmaactivities-dev]=plasma-activities-dev
        [libplasmaactivitiesstats-dev]=plasma-activities-stats-dev
    )
    local pkgs=() p
    for p in "${want[@]}"; do
        if [[ -n ${ALT[$p]:-} ]] && installed "${ALT[$p]}"; then
            continue
        elif installed "$p"; then
            continue
        elif has_candidate "$p"; then
            pkgs+=("$p")
        elif [[ -n ${ALT[$p]:-} ]] && has_candidate "${ALT[$p]}"; then
            pkgs+=("${ALT[$p]}")
        else
            echo "   (no package $p here, skipped)"
        fi
    done
    # Only what is missing, and never an upgrade: `base` installs its own
    # libplasma over the distribution's, and an apt-get install of an already
    # installed -dev package upgrades it together with its runtime library
    # whenever the distribution has a newer one. That is how neon's 6.8.4
    # (03.12) overwrote ATP's libplasma and the task buttons stopped loading
    # (Task.qml: no property "windowTitle").
    if (( ${#pkgs[@]} )); then
        sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-upgrade "${pkgs[@]}" \
            > "$WORK/apt.log" 2>&1 || { tail -20 "$WORK/apt.log"; exit 1; }
    fi
}

build_repo() { # name url branch [cmake args...]
    local name=$1 url=$2 branch=$3
    shift 3
    log "$name ($branch)"
    if [[ ! -d $name ]]; then
        git clone -q "$url" "$name"
    fi
    git -C "$name" fetch -q origin
    git -C "$name" checkout -q "$branch"
    git -C "$name" reset -q --hard "origin/$branch"
    # Upstream asks for the newest patch release; Ubuntu ships PlasmaActivities
    # a few behind (6.6.4 next to Plasma 6.6.7). Any 6.x of it will do here.
    find "$name" -name CMakeLists.txt -exec sed -i -E \
        -e 's/(find_package\(PlasmaActivities(Stats)? [0-9]+\.[0-9]+)\.[0-9]+/\1/' \
        -e 's/(find_package\(WaylandProtocols) 1\.48/\1 1.47/' {} +   # 26.04 has 1.47
    cmake -S "$name" -B "$name/build" -G Ninja -DCMAKE_INSTALL_PREFIX=/usr "$@" > "$WORK/$name.log" 2>&1 &&
        cmake --build "$name/build" >> "$WORK/$name.log" 2>&1 &&
        sudo cmake --install "$name/build" >> "$WORK/$name.log" 2>&1 ||
        { tail -30 "$WORK/$name.log"; exit 1; }
}

base() {
    deps
    build_repo libplasma https://gitgud.io/aeroshell/libplasma.git "$BRANCH"
    build_repo uac-polkit-agent https://gitgud.io/aeroshell/uac-polkit-agent.git "$BRANCH" -DCMAKE_INSTALL_LIBEXECDIR=lib
    build_repo smod https://gitgud.io/aeroshell/smod.git "$BRANCH"
    build_repo aeroshell-workspace https://gitgud.io/aeroshell/aeroshell-workspace.git "$BRANCH"
    sudo update-mime-database /usr/share/mime
    build_repo aeroshell-kwin-components https://gitgud.io/aeroshell/aeroshell-kwin-components.git "$BRANCH" -DKWIN_BUILD_WAYLAND=ON
    build_repo aeroshell-sddm-kcm https://gitgud.io/aeroshell/aeroshell-sddm-kcm.git master
    build_repo aerothemeplasma-icons https://gitgud.io/aeroshell/atp/aerothemeplasma-icons master
    build_repo aerothemeplasma-sounds https://gitgud.io/aeroshell/atp/aerothemeplasma-sounds master
    # This tree is written for 6.8: there it is built whole by `ours`.
    if [[ $BRANCH != Plasma/6.8 ]]; then
        build_repo aerothemeplasma https://gitgud.io/wackyideas/aerothemeplasma.git "$BRANCH" -DCMAKE_INSTALL_LIBEXECDIR=lib
    fi
}

# Windows 10's icons (T73) are Microsoft's artwork: they are built from the
# pack on the host by tools/icons/build_win10_theme.py into a folder the
# repository ignores, so the tree carries the generator and the name table,
# never the pictures. Install that folder when it is there; without it the 10
# style names an icon theme that is not installed, and the applier writes
# Breeze instead (with a warning) - no picture and no error either way.
win10_icons() {
    if [[ -d $WORK/ours-src/icons-build/Win10 ]]; then
        sudo mkdir -p /usr/share/icons/Win10
        sudo rsync -a --delete "$WORK/ours-src/icons-build/Win10/" /usr/share/icons/Win10/
        sudo gtk-update-icon-cache -f -t /usr/share/icons/Win10 >/dev/null 2>&1 || true
    else
        sudo rm -rf /usr/share/icons/Win10
    fi
}

# Plasma 6.8: this repository is the whole AeroThemePlasma tree, so build and
# install all of it, tests included. Incremental: a second run rebuilds only
# what changed.
full_tree() {
    log "the whole tree from /mnt/repo (Plasma 6.8)"
    local build=$WORK/full-build
    cmake -S "$WORK/ours-src" -B "$build" -G Ninja -DCMAKE_INSTALL_PREFIX=/usr \
        -DCMAKE_INSTALL_LIBEXECDIR=lib -DBUILD_TESTING=ON > "$WORK/full.log" 2>&1 &&
        cmake --build "$build" >> "$WORK/full.log" 2>&1 &&
        (cd "$build" && QT_QPA_PLATFORM=offscreen ctest --output-on-failure -R pingwin) >> "$WORK/full.log" 2>&1 &&
        sudo cmake --install "$build" >> "$WORK/full.log" 2>&1 ||
        { tail -40 "$WORK/full.log"; exit 1; }
    grep -E "tests passed|Failed" "$WORK/full.log" || true
    win10_icons
    rm -rf "$HOME/.local/share/aurorae/themes/XPLuna" "$HOME/.local/share/aurorae/themes/XPLuna-Dark"
    rm -rf "$HOME/.local/share/aurorae/themes/Win10" "$HOME/.local/share/aurorae/themes/Win11"
    sudo fc-cache -f >/dev/null 2>&1 || true
    bash "$WORK/ours-src/tools/fonts/install-trebuchet.sh" || echo "   (Trebuchet MS not installed, XP titles fall back)"
    session_path
}

# KWin loads only the effects built for its exact version: after an update
# Windows 7's glass, its glow and the rest are silently gone. Rebuild them.
stale_effects() {
    local kwin plugins=/usr/lib/x86_64-linux-gnu/qt6/plugins/kwin/effects/plugins
    kwin=$(kwin_wayland --version | awk '{print $2}')
    if [[ -f $plugins/aeroglassblur.so ]] && ! grep -aqF "EffectPluginFactory$kwin" $plugins/aeroglassblur.so; then
        rm -rf aeroshell-kwin-components/build
        build_repo aeroshell-kwin-components https://gitgud.io/aeroshell/aeroshell-kwin-components.git "$BRANCH" -DKWIN_BUILD_WAYLAND=ON
    fi
    if [[ -f $plugins/smodglow.so ]] && ! grep -aqF "EffectPluginFactory$kwin" $plugins/smodglow.so; then
        rm -rf smod/build
        build_repo smod https://gitgud.io/aeroshell/smod.git "$BRANCH"
    fi
}

ours() {
    deps
    stale_effects
    log "our parts from /mnt/repo"
    [[ -d /mnt/repo/libs ]] || { echo "/mnt/repo is not mounted" >&2; exit 1; }
    rsync -a --delete --exclude .git --exclude build --exclude research /mnt/repo/ "$WORK/ours-src/"
    if [[ $BRANCH == Plasma/6.8 ]]; then
        full_tree
        return
    fi
    # Only the parts that do not depend on the Plasma version: a small
    # wrapper project around libs/ and plasma/look-and-feel/.
    mkdir -p "$WORK/ours"
    cat > "$WORK/ours/CMakeLists.txt" <<'EOF'
cmake_minimum_required(VERSION 3.16)
project(pingwin-ours CXX)
set(CMAKE_CXX_STANDARD 20)
find_package(ECM 6.0.0 REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
# Qt before ECMQmlModule: it picks its Qt5 or Qt6 implementation when included.
find_package(Qt6 REQUIRED COMPONENTS Core Qml)
set(CMAKE_AUTOMOC ON)
include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)
set(PROJECT_VERSION "0")
add_subdirectory(libs)
add_subdirectory(plasma/look-and-feel)
add_subdirectory(plasma/color_scheme)
add_subdirectory(plasma/desktoptheme)
add_subdirectory(plasma/aurorae)
add_subdirectory(plasma/icons)
add_subdirectory(plasma/cursors)
add_subdirectory(plasma/wallpapers)
add_subdirectory(plasma/sounds)
EOF
    for d in libs styles tools plasma; do ln -sfn "$WORK/ours-src/$d" "$WORK/ours/$d"; done
    cmake -S "$WORK/ours" -B "$WORK/ours/build" -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DBUILD_TESTING=ON > "$WORK/ours.log" 2>&1 &&
        cmake --build "$WORK/ours/build" >> "$WORK/ours.log" 2>&1 &&
        (cd "$WORK/ours/build" && QT_QPA_PLATFORM=offscreen ctest --output-on-failure) >> "$WORK/ours.log" 2>&1 &&
        sudo cmake --install "$WORK/ours/build" >> "$WORK/ours.log" 2>&1 ||
        { tail -30 "$WORK/ours.log"; exit 1; }
    grep -E "tests passed|Failed" "$WORK/ours.log" || true
    win10_icons

    # The clock widget is only QML and data: copy ours over upstream's. A copy
    # in the home folder would shadow it.
    local clock=io.gitgud.wackyideas.digitalclocklite
    sudo mkdir -p "/usr/share/plasma/plasmoids/$clock"
    sudo rsync -a --delete "$WORK/ours-src/plasma/plasmoids/$clock/" "/usr/share/plasma/plasmoids/$clock/"
    rm -rf "$HOME/.local/share/plasma/plasmoids/$clock"

    # Copies from by-hand installs would shadow what was just installed.
    rm -rf "$HOME/.local/share/aurorae/themes/XPLuna" "$HOME/.local/share/aurorae/themes/XPLuna-Dark"
    rm -rf "$HOME/.local/share/aurorae/themes/Win10" "$HOME/.local/share/aurorae/themes/Win11"

    xp_shell
    qml_packages
}

# Plasmoids that are QML only and the same on 6.6 as in this tree: copied
# whole. (The C++ ones - desktop containment, start menu and task manager
# plugins - stay the base build's; see AGENTS.md "Where things get built".)
qml_packages() {
    local plasmoids=/usr/share/plasma/plasmoids src="$WORK/ours-src/plasma/plasmoids"
    sudo rsync -a --delete "$src/io.gitgud.wackyideas.seventasks/" "$plasmoids/io.gitgud.wackyideas.seventasks/"
    sudo rsync -a --delete "$src/src/systemtray_src/systemtray/package/" "$plasmoids/io.gitgud.wackyideas.systemtray/"
}

# The XP taskbar parts, on top of what base installed. Our SevenStart is
# written for Plasma 6.8; on 6.6 the new XP files go into upstream's copy,
# hooked in by a patch.
xp_shell() {
    local plasmoids=/usr/share/plasma/plasmoids ours="$WORK/ours-src/plasma/plasmoids"
    local panel=io.gitgud.wackyideas.panel start=io.gitgud.wackyideas.SevenStart
    local upstream="$WORK/aerothemeplasma/plasma/plasmoids"
    [[ -d $upstream/$start ]] || return 0 # no base here
    sudo cp "$ours/$panel"/contents/ui/*.qml "$plasmoids/$panel/contents/ui/"
    if [[ $BRANCH == Plasma/6.6 ]]; then
        sudo cp "$upstream/$start/contents/ui/CompactRepresentation.qml" "$plasmoids/$start/contents/ui/"
        sudo patch -s -d "$plasmoids/$start/contents/ui" -p1 < "$WORK/ours-src/tools/vm/patches/sevenstart-xp-plasma6.6.patch"
        sudo patch -s -d "$plasmoids/$start/contents/ui" -p1 < "$WORK/ours-src/tools/vm/patches/sevenstart-win-start-plasma6.6.patch"
    else
        sudo cp "$ours/$start/contents/ui/CompactRepresentation.qml" "$plasmoids/$start/contents/ui/"
    fi
    # The Start button's right click menu (T05) and the faces of Start: both
    # Start menus, the XP ones, and the dialog of StartMenu.qml with its rows.
    sudo cp "$ours/$start"/contents/ui/Xp*.qml "$ours/$start"/contents/ui/Win*StartMenu.qml "$ours/$start"/contents/ui/Win11StartLogo.qml \
        "$ours/$start"/contents/ui/Classic*.qml "$ours/$start"/contents/ui/PlacesMenu.qml \
        "$ours/$start"/contents/ui/StartMenu.qml "$ours/$start"/contents/ui/StartMenuRow.qml \
        "$plasmoids/$start/contents/ui/"
    # The SevenStart metadata - X-Plasma-Provides with the launcher menu of the
    # style (T02: KWin's single Meta press asks plasmashell for the applet that
    # provides org.kde.plasma.launchermenu). Its .desktop file names the
    # package, so the applet is found by this file alone.
    sudo cp "$upstream/$start/metadata.json" "$plasmoids/$start/metadata.json"
    # Our translations (tools/i18n/plasmoid-po.sh) live inside the packages.
    local p mo lang
    for p in "$panel" "$start"; do
        if [[ -d "$ours/$p/contents/locale" ]]; then
            sudo rsync -a "$ours/$p/contents/locale/" "$plasmoids/$p/contents/locale/"
            # SevenStart's C++ side calls i18n(), and Plasma then asks Qt's
            # translation paths for the whole package, not the .mo inside it
            # (AGENTS.md, "Translations"). The 6.6 wrapper builds no plasmoids
            # CMakeLists, so nothing installs them there and the Start menu shows
            # English on a Russian system; put them in by hand as well.
            for mo in "$ours/$p"/contents/locale/*/LC_MESSAGES/*.mo; do
                [[ -f $mo ]] || continue
                lang=$(basename "$(dirname "$(dirname "$mo")")")
                sudo install -Dm644 "$mo" "/usr/share/locale/$lang/LC_MESSAGES/$(basename "$mo")"
            done
        fi
    done
}

# startatp-wayland is built with LIBEXECDIR=lib, but Ubuntu/neon have Plasma's
# helper in the multiarch libexec: without this the session exits at once and
# plasmalogin's autologin loops on a black screen. `ours` installs the script
# again, so it runs this too.
session_path() {
    [[ -f /usr/bin/startatp-wayland ]] || return 0
    sudo sed -i "s|/usr/lib/plasma-dbus-run-session-if-needed|/usr/lib/$(gcc -print-multiarch)/libexec/plasma-dbus-run-session-if-needed|" /usr/bin/startatp-wayland
}

session() {
    log "AeroThemePlasma session at login"
    [[ -f /usr/share/wayland-sessions/aerothemeplasma.desktop ]] || { echo "run base first" >&2; exit 1; }
    # SDDM on Kubuntu, plasmalogin on neon (Plasma 6.8).
    sudo sed -i 's/^Session=plasma$/Session=aerothemeplasma/' /etc/sddm.conf.d/*.conf /etc/plasmalogin.conf 2>/dev/null || true
    session_path
    # A test VM must not lock or blank the screen while the stand shoots it
    # (a locked one: `sudo loginctl unlock-sessions` over ssh).
    kwriteconfig6 --file kscreenlockerrc --group Daemon --key Autolock false
    kwriteconfig6 --file kscreenlockerrc --group Daemon --key LockOnResume false
    kwriteconfig6 --file powerdevilrc --group AC --group Display --key DimDisplayWhenIdle false
    kwriteconfig6 --file powerdevilrc --group AC --group Display --key TurnOffDisplayWhenIdle false
    kwriteconfig6 --file powerdevilrc --group AC --group SuspendAndShutdown --key AutoSuspendAction 0
    qdbus6 org.kde.screensaver /ScreenSaver configure >/dev/null 2>&1 || true
    # The wizard waits for clicks; apply styles with pingwin-style instead.
    mkdir -p "$HOME/.config/autostart"
    printf '[Desktop Entry]\nType=Application\nName=atpootb\nHidden=true\n' > "$HOME/.config/autostart/x-atpootb.desktop"
}

case $WHAT in
    base) base ;;
    ours) ours ;;
    all) base; ours ;;
    session) session ;;
    *) echo "usage: $0 [base|ours|all|session]" >&2; exit 2 ;;
esac
log "done"
