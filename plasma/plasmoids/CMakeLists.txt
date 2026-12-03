add_subdirectory(src)

set(plasmoids
    io.gitgud.wackyideas.panel
    io.gitgud.wackyideas.battery
    io.gitgud.wackyideas.digitalclocklite
    io.gitgud.wackyideas.win7showdesktop
    io.gitgud.wackyideas.networkmanagement
    io.gitgud.wackyideas.volume
    io.gitgud.wackyideas.keyboardlayout

    io.gitgud.wackyideas.SevenStart
    io.gitgud.wackyideas.seventasks
    io.gitgud.wackyideas.desktopcontainment
)

foreach(plasmoid IN LISTS plasmoids)
    plasma_install_package(${plasmoid} ${plasmoid})

    # A C++ applet (SevenStart, the tray, the containment) does not find the
    # .mo in the package's own contents/locale: KLocalizedString looks its
    # domain up under QLibraryInfo's translations path (/usr/share/locale).
    # The QML-only applets (panel, clock, ...) get theirs from the package,
    # which is why the XP Start menu stayed English while the panel was
    # Russian. Installing the same files system-wide covers both.
    file(GLOB po_files RELATIVE ${CMAKE_CURRENT_SOURCE_DIR}/${plasmoid}/contents/locale
         ${CMAKE_CURRENT_SOURCE_DIR}/${plasmoid}/contents/locale/*/LC_MESSAGES/*.mo)
    foreach(po_file IN LISTS po_files)
        get_filename_component(locale_dir ${po_file} DIRECTORY)
        install(FILES ${CMAKE_CURRENT_SOURCE_DIR}/${plasmoid}/contents/locale/${po_file}
                DESTINATION ${KDE_INSTALL_LOCALEDIR}/${locale_dir})
    endforeach()
endforeach()

