file(GLOB COLOR_SCHEMES ${CMAKE_SOURCE_DIR}/plasma/color_scheme/*.colors)
install(FILES ${COLOR_SCHEMES} DESTINATION ${CMAKE_INSTALL_PREFIX}/share/color-schemes)
