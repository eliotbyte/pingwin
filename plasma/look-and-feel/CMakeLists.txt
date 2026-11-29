install(DIRECTORY ${CMAKE_SOURCE_DIR}/plasma/look-and-feel/authui7 DESTINATION ${CMAKE_INSTALL_PREFIX}/share/plasma/look-and-feel)

# Look-and-feel packages generated from styles/*.json
find_package(Python3 REQUIRED COMPONENTS Interpreter)

file(GLOB STYLE_FILES CONFIGURE_DEPENDS ${CMAKE_SOURCE_DIR}/styles/*.json)
file(GLOB_RECURSE STYLE_PREVIEWS CONFIGURE_DEPENDS ${CMAKE_SOURCE_DIR}/plasma/look-and-feel/*/contents/previews/*)

set(STYLE_GENERATOR ${CMAKE_SOURCE_DIR}/tools/styles/gen_lookandfeel.py)
set(STYLE_OUT ${CMAKE_CURRENT_BINARY_DIR}/generated)
set(STYLE_STAMP ${CMAKE_CURRENT_BINARY_DIR}/generated.stamp)

add_custom_command(
    OUTPUT ${STYLE_STAMP}
    COMMAND ${CMAKE_COMMAND} -E rm -rf ${STYLE_OUT}
    COMMAND ${Python3_EXECUTABLE} -I ${STYLE_GENERATOR}
            --source-dir ${CMAKE_SOURCE_DIR} --out ${STYLE_OUT} ${STYLE_FILES}
    COMMAND ${CMAKE_COMMAND} -E touch ${STYLE_STAMP}
    DEPENDS ${STYLE_GENERATOR} ${STYLE_FILES} ${STYLE_PREVIEWS}
    COMMENT "Generating look-and-feel packages from styles/"
    VERBATIM
)
add_custom_target(aeroshell-styles ALL DEPENDS ${STYLE_STAMP})

install(DIRECTORY ${STYLE_OUT}/ DESTINATION ${KDE_INSTALL_DATADIR}/plasma/look-and-feel)
