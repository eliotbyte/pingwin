# libaeroshellstyle: the current shell style (family / variant / mode)
# for C++ (KWin effects, decorations, QStyle) and QML (org.aeroshell.style).

set(AEROSHELLSTYLE_VERSION 0.1.0)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2 DBus Widgets)
find_package(KF6 REQUIRED COMPONENTS Config CoreAddons I18n Service)

include(GenerateExportHeader)
include(ECMQmlModule)
include(CMakePackageConfigHelpers)

add_library(AeroshellStyle SHARED src/style.cpp src/style.h src/tokens.cpp src/tokens.h src/colour.cpp src/colour.h)
add_library(Aeroshell::Style ALIAS AeroshellStyle)
generate_export_header(AeroshellStyle BASE_NAME aeroshellstyle)
target_include_directories(AeroshellStyle
    PUBLIC
        $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/src>
        $<BUILD_INTERFACE:${CMAKE_CURRENT_BINARY_DIR}>
        $<INSTALL_INTERFACE:${KDE_INSTALL_INCLUDEDIR}>
        $<INSTALL_INTERFACE:${KDE_INSTALL_INCLUDEDIR}/AeroshellStyle>
)
target_link_libraries(AeroshellStyle
    PUBLIC Qt6::Core Qt6::Gui KF6::ConfigCore
    PRIVATE KF6::CoreAddons
)
set_target_properties(AeroshellStyle PROPERTIES
    VERSION ${AEROSHELLSTYLE_VERSION}
    SOVERSION 0
    OUTPUT_NAME aeroshellstyle
    EXPORT_NAME Style
)

install(TARGETS AeroshellStyle EXPORT AeroshellStyleTargets ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})
install(FILES src/style.h src/tokens.h src/colour.h ${CMAKE_CURRENT_BINARY_DIR}/aeroshellstyle_export.h
        DESTINATION ${KDE_INSTALL_INCLUDEDIR}/AeroshellStyle)

# CMake package for components built in other repositories (SMOD, KWin effects):
#   find_package(AeroshellStyle) + target_link_libraries(... Aeroshell::Style)
set(AEROSHELLSTYLE_CMAKECONFIG_DIR ${KDE_INSTALL_CMAKEPACKAGEDIR}/AeroshellStyle)
configure_package_config_file(AeroshellStyleConfig.cmake.in
    ${CMAKE_CURRENT_BINARY_DIR}/AeroshellStyleConfig.cmake
    INSTALL_DESTINATION ${AEROSHELLSTYLE_CMAKECONFIG_DIR})
write_basic_package_version_file(${CMAKE_CURRENT_BINARY_DIR}/AeroshellStyleConfigVersion.cmake
    VERSION ${AEROSHELLSTYLE_VERSION} COMPATIBILITY SameMinorVersion)
install(FILES ${CMAKE_CURRENT_BINARY_DIR}/AeroshellStyleConfig.cmake
              ${CMAKE_CURRENT_BINARY_DIR}/AeroshellStyleConfigVersion.cmake
        DESTINATION ${AEROSHELLSTYLE_CMAKECONFIG_DIR})
install(EXPORT AeroshellStyleTargets NAMESPACE Aeroshell:: FILE AeroshellStyleTargets.cmake
        DESTINATION ${AEROSHELLSTYLE_CMAKECONFIG_DIR})

# QML module
ecm_add_qml_module(aeroshellstyleqml URI org.aeroshell.style GENERATE_PLUGIN_SOURCE)
target_sources(aeroshellstyleqml PRIVATE qml/stylesingleton.h)
target_include_directories(aeroshellstyleqml PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/qml)
target_link_libraries(aeroshellstyleqml PRIVATE Qt6::Qml AeroshellStyle)
ecm_finalize_qml_module(aeroshellstyleqml)

# aeroshell-style: show, list and apply styles
add_library(aeroshellstyleapplier STATIC applier/stylecatalog.cpp applier/applyplan.cpp)
target_include_directories(aeroshellstyleapplier PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/applier)
target_link_libraries(aeroshellstyleapplier PUBLIC AeroshellStyle Qt6::Core Qt6::DBus Qt6::Xml KF6::ConfigCore)
set_target_properties(aeroshellstyleapplier PROPERTIES POSITION_INDEPENDENT_CODE ON)

add_executable(aeroshell-style applier/main.cpp)
target_link_libraries(aeroshell-style PRIVATE aeroshellstyleapplier)
install(TARGETS aeroshell-style ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})

# The style choice of a new user (T26, STY-024): the object behind the four
# cards and the list of styles (chooser/chooser.cpp), shared by the window
# below and by the first page of the atpootb wizard - the first login is one
# window, and both show the same cards (chooser/StyleCards.qml).
add_library(aeroshellstylechooser STATIC chooser/chooser.cpp chooser/chooser.h)
target_include_directories(aeroshellstylechooser PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/chooser)
target_link_libraries(aeroshellstylechooser PUBLIC aeroshellstyleapplier Qt6::Core Qt6::Quick KF6::I18n)
set_target_properties(aeroshellstylechooser PROPERTIES POSITION_INDEPENDENT_CODE ON)

# aeroshell-style-welcome: the style choice shown once, at a new user's first
# login (T26, STY-024). It applies through aeroshell-style, like the settings do.
add_executable(aeroshell-style-welcome chooser/main.cpp)
target_link_libraries(aeroshell-style-welcome PRIVATE aeroshellstylechooser Qt6::QuickControls2)
install(TARGETS aeroshell-style-welcome ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})
install(FILES chooser/StyleChooser.qml chooser/StyleCards.qml DESTINATION ${KDE_INSTALL_DATADIR}/aeroshell/chooser)
install(FILES chooser/previews/xp.png chooser/previews/7.png chooser/previews/10.png chooser/previews/11.png
        DESTINATION ${KDE_INSTALL_DATADIR}/aeroshell/chooser/previews)
install(FILES chooser/locale/ru/LC_MESSAGES/aeroshell-style-welcome.mo
        DESTINATION ${KDE_INSTALL_LOCALEDIR}/ru/LC_MESSAGES)

# aeroshell-colour: Windows' colour window in each style (T32, COL-007). It
# writes the person's colour choice through the same path as
# "aeroshell-style colour" (ColourOverrides in libaeroshellstyle).
add_executable(aeroshell-colour colourwindow/main.cpp colourwindow/colourwindow.cpp colourwindow/colourwindow.h)
target_link_libraries(aeroshell-colour PRIVATE AeroshellStyle Qt6::Quick Qt6::QuickControls2 KF6::I18n)
install(TARGETS aeroshell-colour ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})
install(FILES colourwindow/ColourWindow.qml colourwindow/ColourPageClassic.qml colourwindow/ColourPageTen.qml
        DESTINATION ${KDE_INSTALL_DATADIR}/aeroshell/colourwindow)
install(FILES colourwindow/locale/ru/LC_MESSAGES/aeroshell-colour.mo
        DESTINATION ${KDE_INSTALL_LOCALEDIR}/ru/LC_MESSAGES)

# aeroshell-run and aeroshell-shutdown: Windows' "Run" and shutdown windows
# (T15, KEY-007, DLG-RUN-001, DLG-SHUT-001). Qt Widgets, so our QStyle draws
# their controls; the text is in each program's own translation domain.
add_library(aeroshelldialogs STATIC dialogs/sessionactions.cpp dialogs/sessionactions.h
    dialogs/windowplacement.cpp dialogs/windowplacement.h)
target_link_libraries(aeroshelldialogs PUBLIC AeroshellStyle Qt6::Core Qt6::Gui Qt6::DBus KF6::I18n)
set_target_properties(aeroshelldialogs PROPERTIES POSITION_INDEPENDENT_CODE ON)

add_executable(aeroshell-run dialogs/runmain.cpp dialogs/rundialog.cpp dialogs/rundialog.h)
target_link_libraries(aeroshell-run PRIVATE aeroshelldialogs Qt6::Widgets KF6::I18n KF6::Service)
install(TARGETS aeroshell-run ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})
install(FILES dialogs/locale/ru/LC_MESSAGES/aeroshell-run.mo
        DESTINATION ${KDE_INSTALL_LOCALEDIR}/ru/LC_MESSAGES)

# aeroshell-confirm: the question before the Recycle Bin is emptied (T52
# round 2, MENU-TRASH), a Widgets program like the two above so our QStyle
# draws its Yes and No; one run asks once and its exit status is the answer.
add_executable(aeroshell-confirm dialogs/confirmmain.cpp dialogs/confirmdialog.cpp dialogs/confirmdialog.h)
target_link_libraries(aeroshell-confirm PRIVATE aeroshelldialogs Qt6::Widgets KF6::I18n)
install(TARGETS aeroshell-confirm ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})
install(FILES dialogs/locale/ru/LC_MESSAGES/aeroshell-confirm.mo
        DESTINATION ${KDE_INSTALL_LOCALEDIR}/ru/LC_MESSAGES)

add_executable(aeroshell-shutdown dialogs/shutdownmain.cpp dialogs/shutdowndialog.cpp dialogs/shutdowndialog.h)
target_link_libraries(aeroshell-shutdown PRIVATE aeroshelldialogs Qt6::Widgets KF6::I18n)
install(TARGETS aeroshell-shutdown ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})
install(FILES dialogs/locale/ru/LC_MESSAGES/aeroshell-shutdown.mo
        DESTINATION ${KDE_INSTALL_LOCALEDIR}/ru/LC_MESSAGES)

# Qt style plugin: XP push buttons and scroll bars from the style tokens,
# the rest from Fusion.  Select it with `-style aeroshell`.
add_library(aeroshellstyleplugin MODULE
    qstyle/aeroshellplugin.cpp
    qstyle/aeroshellproxystyle.cpp
    qstyle/aeroshellproxystyle.h
    qstyle/mnemonics.cpp
    qstyle/mnemonics.h
    qstyle/aeroshell.json
)
set_target_properties(aeroshellstyleplugin PROPERTIES AUTOMOC ON)
target_link_libraries(aeroshellstyleplugin PRIVATE AeroshellStyle Qt6::Widgets)
install(TARGETS aeroshellstyleplugin LIBRARY DESTINATION ${KDE_INSTALL_QTPLUGINDIR}/styles)

# Style descriptions, read by aeroshell-style
install(DIRECTORY ${CMAKE_SOURCE_DIR}/styles/ DESTINATION ${KDE_INSTALL_DATADIR}/aeroshell/styles
        FILES_MATCHING PATTERN "*.json")

if(BUILD_TESTING)
    add_subdirectory(autotests)
endif()
