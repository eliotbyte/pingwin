install(DIRECTORY
    ${CMAKE_SOURCE_DIR}/plasma/wallpapers/XPLuna
    ${CMAKE_SOURCE_DIR}/plasma/wallpapers/Seven
    ${CMAKE_SOURCE_DIR}/plasma/wallpapers/Ten
    ${CMAKE_SOURCE_DIR}/plasma/wallpapers/Eleven
    DESTINATION ${CMAKE_INSTALL_PREFIX}/share/wallpapers)

# XPLuna used to ship JPEGs (a resized and a darkened Bliss); an upgrade over
# them would leave them next to the new pictures, and Plasma would pick the
# larger old one.
install(CODE "
    foreach(dir images images_dark)
        foreach(size 1920x1200 2560x1600)
            file(REMOVE \"\$ENV{DESTDIR}${CMAKE_INSTALL_PREFIX}/share/wallpapers/XPLuna/contents/\${dir}/\${size}.jpg\")
        endforeach()
    endforeach()
")
