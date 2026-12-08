# XP's minimize animation (T55): a C++ KWin effect, because the outline it
# draws (KWin's own Outline) is a painted animation that a scripted effect
# cannot make and has no timer to time.
#
# Like AeroThemePlasma's own C++ effects (aeroglide), it is only a plugin in
# kwin/effects/plugins: its metadata.json is compiled into the library and KWin
# lists and loads it from there. A copy of the metadata in
# share/kwin/effects/<id>/ is not wanted - KWin reads that as a KPackage of
# type "KWin/Effect", warns "KPackageStructure ... does not match requested
# format", and the effect then does not run at all.
kcoreaddons_add_plugin(aeroshell-xp-outline
    SOURCES
        main.cpp
        xpoutline.cpp
        xpoutline.h
    INSTALL_NAMESPACE "kwin/effects/plugins"
)

target_link_libraries(aeroshell-xp-outline PRIVATE
    KF6::CoreAddons
    KWin::kwin
)
