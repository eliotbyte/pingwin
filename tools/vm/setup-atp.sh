#!/bin/bash
# Run INSIDE a test VM: install AeroThemePlasma for the VM's Plasma
# version, then build our new parts (libs/aeroshellstyle, look-and-feel
# packages from styles/) from this repository on top.
#
#   tools/vm/ssh.sh NAME bash /mnt/repo/tools/vm/setup-atp.sh [base|ours|all]
#
#   base  upstream ATP and its components at the Plasma/<version> branches
#         (what users have today)
#   ours  only our parts from /mnt/repo (current working tree)
#   all   both (default)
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
EOF
    for d in libs styles tools plasma; do ln -sfn "$WORK/ours-src/$d" "$WORK/ours/$d"; done
    cmake -S "$WORK/ours" -B "$WORK/ours/build" -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DBUILD_TESTING=ON > "$WORK/ours.log" 2>&1 &&
        cmake --build "$WORK/ours/build" >> "$WORK/ours.log" 2>&1 &&
        (cd "$WORK/ours/build" && QT_QPA_PLATFORM=offscreen ctest --output-on-failure) >> "$WORK/ours.log" 2>&1 &&
        sudo cmake --install "$WORK/ours/build" >> "$WORK/ours.log" 2>&1 ||
        { tail -30 "$WORK/ours.log"; exit 1; }
    grep -E "tests passed|Failed" "$WORK/ours.log" || true
}

case $WHAT in
    base) base ;;
    ours) ours ;;
    all) base; ours ;;
    *) echo "usage: $0 [base|ours|all]" >&2; exit 2 ;;
esac
log "done"
