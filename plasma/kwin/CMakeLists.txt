# KWin effects of the AeroShell styles.
#
# T50's window animations are a KWin script package (KPackage structure
# "KWin/Effect"), so it goes where KWin looks for its effects; styles/*.json
# turn it on and tell it which style it is. T55's XP frame outline is painted
# by KWin's own outline, which a script cannot drive, so it is a small C++
# plugin of ours.
install(DIRECTORY effects/aeroshell-windowanim
        DESTINATION ${KDE_INSTALL_DATADIR}/kwin/effects)

add_subdirectory(effects/aeroshell-xp-outline)
add_subdirectory(effects/aeroshell-snapassist)
