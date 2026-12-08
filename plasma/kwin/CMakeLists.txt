# KWin effects of the AeroShell styles. The effect is a KWin script package
# (KPackage structure "KWin/Effect"), so it goes where KWin looks for its
# effects; styles/*.json turn it on and tell it which style it is (T50).
install(DIRECTORY effects/aeroshell-windowanim
        DESTINATION ${KDE_INSTALL_DATADIR}/kwin/effects)
