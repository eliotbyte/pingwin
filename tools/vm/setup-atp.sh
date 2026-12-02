#!/bin/bash
# Run INSIDE a test VM: install AeroThemePlasma for the VM's Plasma
# version, then build our new parts (libs/aeroshellstyle, look-and-feel
# packages from styles/) from this repository on top.
#
#   tools/vm/ssh.sh NAME bash /mnt/repo/tools/vm/setup-atp.sh [base|ours|all|session]
#
#   base  upstream ATP and its components at the Plasma/<version> branches
#         (what users have today)
#   ours  only our parts from /mnt/repo (current working tree)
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

deps() {
    log "build dependencies"
    # From INSTALL.md (Ubuntu section) plus what our parts need.
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
        build-essential cmake ninja-build curl git rsync python3 \
        libqt6virtualkeyboard6 libqt6multimedia6 libqt6core5compat6 libplasma5support6 \
        libkdecorations3-dev libkf6colorscheme-dev libkf6i18n-dev libkf6iconthemes-dev \
        libkf6kcmutils-dev libkirigami-dev libkf6kio-dev libkf6notifications-dev libkf6svg-dev \
        libkf6crash-dev libkf6globalaccel-dev libplasma-dev libplasmaactivities-dev \
        libxcb-composite0-dev libxcb-randr0-dev libxcb-shm0-dev libxcb-damage0-dev libepoxy-dev \
        libqt6svg6-dev kwin-dev plasma-wayland-protocols libkf6qqc2desktopstyle-dev \
        libplasma5support-dev libkf6auth-dev libkf6newstuff-dev libkf6notifyconfig-dev \
        libkf6attica-dev libkf6runner-dev libkf6dbusaddons-dev libkf6sonnet-dev libkf6xmlgui-dev \
        libkf6coreaddons-dev libkf6widgetsaddons-dev libkf6guiaddons-dev qt6-base-dev \
        qt6-5compat-dev qml-module-org-kde-qqc2desktopstyle libplasmaactivitiesstats-dev \
        plasma-workspace-dev libkf6statusnotifieritem-dev \
        qml6-module-org-kde-kirigamiaddons-sounds \
        liblayershellqtinterface-dev libpolkit-qt6-1-dev qt6-base-private-dev \
        qt6-declarative-private-dev qt6-wayland-dev qt6-wayland-private-dev \
        libkf6package-dev libkf6config-dev qt6-declarative-dev \
        libksysguard-dev libplasmaactivitiesstats-dev libkf6service-dev libkf6windowsystem-dev libdrm-dev wayland-protocols \
        qt-style-kvantum \
        > "$WORK/apt.log" 2>&1 || { tail -20 "$WORK/apt.log"; exit 1; }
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
    build_repo aerothemeplasma https://gitgud.io/wackyideas/aerothemeplasma.git "$BRANCH" -DCMAKE_INSTALL_LIBEXECDIR=lib
}

ours() {
    deps
    log "our parts from /mnt/repo"
    [[ -d /mnt/repo/libs ]] || { echo "/mnt/repo is not mounted" >&2; exit 1; }
    rsync -a --delete --exclude .git --exclude build --exclude research /mnt/repo/ "$WORK/ours-src/"
    # Only the parts that do not depend on the Plasma version: a small
    # wrapper project around libs/ and plasma/look-and-feel/.
    mkdir -p "$WORK/ours"
    cat > "$WORK/ours/CMakeLists.txt" <<'EOF'
cmake_minimum_required(VERSION 3.16)
project(aeroshell-ours CXX)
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

    # The clock widget is only QML and data: copy ours over upstream's. A copy
    # in the home folder would shadow it.
    local clock=io.gitgud.wackyideas.digitalclocklite
    sudo mkdir -p "/usr/share/plasma/plasmoids/$clock"
    sudo rsync -a --delete "$WORK/ours-src/plasma/plasmoids/$clock/" "/usr/share/plasma/plasmoids/$clock/"
    rm -rf "$HOME/.local/share/plasma/plasmoids/$clock"

    # Copies from by-hand installs would shadow what was just installed.
    rm -rf "$HOME/.local/share/aurorae/themes/XPLuna" "$HOME/.local/share/aurorae/themes/XPLuna-Dark"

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
    sudo cp "$ours/$start"/contents/ui/Xp*.qml "$ours/$start"/contents/ui/WinStartMenu.qml "$plasmoids/$start/contents/ui/"
    # Our translations (tools/i18n/plasmoid-po.sh) live inside the packages.
    local p
    for p in "$panel" "$start"; do
        if [[ -d "$ours/$p/contents/locale" ]]; then
            sudo rsync -a "$ours/$p/contents/locale/" "$plasmoids/$p/contents/locale/"
        fi
    done
}

session() {
    log "AeroThemePlasma session at login"
    [[ -f /usr/share/wayland-sessions/aerothemeplasma.desktop ]] || { echo "run base first" >&2; exit 1; }
    sudo sed -i 's/^Session=plasma$/Session=aerothemeplasma/' /etc/sddm.conf.d/*.conf
    # startatp-wayland is built with LIBEXECDIR=lib, but Ubuntu has Plasma's
    # helper in the multiarch libexec: without this the session exits at once.
    sudo sed -i "s|/usr/lib/plasma-dbus-run-session-if-needed|/usr/lib/$(gcc -print-multiarch)/libexec/plasma-dbus-run-session-if-needed|" /usr/bin/startatp-wayland
    # The wizard waits for clicks; apply styles with aeroshell-style instead.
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
