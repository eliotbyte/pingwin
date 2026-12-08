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

# T58's Alt+Tab switchers: one KWin QML package per style (KPackage structure
# "KWin/WindowSwitcher"), where KWin looks for them. A style's apply.tabbox
# writes kwinrc [TabBox] LayoutName, the key KWin reads it from.
install(DIRECTORY tabbox/aeroshell_xp
                 tabbox/aeroshell_7
                 tabbox/aeroshell_10
                 tabbox/aeroshell_11
        DESTINATION ${KDE_INSTALL_DATADIR}/kwin/tabbox)

# Their strings share one domain (tools/i18n/tabbox-po.sh); KI18n looks a
# domain up in the locale folder, not in a package.
file(GLOB tabbox_mo_files RELATIVE ${CMAKE_CURRENT_SOURCE_DIR}/tabbox/locale
     ${CMAKE_CURRENT_SOURCE_DIR}/tabbox/locale/*/LC_MESSAGES/*.mo)
foreach(tabbox_mo IN LISTS tabbox_mo_files)
    get_filename_component(tabbox_locale ${tabbox_mo} DIRECTORY)
    install(FILES ${CMAKE_CURRENT_SOURCE_DIR}/tabbox/locale/${tabbox_mo}
            DESTINATION ${KDE_INSTALL_LOCALEDIR}/${tabbox_locale})
endforeach()

add_subdirectory(effects/aeroshell-snapassist)
