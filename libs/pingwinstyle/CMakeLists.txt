# libpingwinstyle: the current shell style (family / variant / mode)
# for C++ (KWin effects, decorations, QStyle) and QML (org.aeroshell.style).

set(PINGWINSTYLE_VERSION 0.1.0)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2 DBus Widgets)
find_package(KF6 REQUIRED COMPONENTS Config CoreAddons I18n Service)

include(GenerateExportHeader)
include(ECMQmlModule)
include(CMakePackageConfigHelpers)

add_library(PingwinStyle SHARED src/style.cpp src/style.h src/tokens.cpp src/tokens.h src/colour.cpp src/colour.h)
add_library(Pingwin::Style ALIAS PingwinStyle)
generate_export_header(PingwinStyle BASE_NAME pingwinstyle)
target_include_directories(PingwinStyle
    PUBLIC
        $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/src>
        $<BUILD_INTERFACE:${CMAKE_CURRENT_BINARY_DIR}>
        $<INSTALL_INTERFACE:${KDE_INSTALL_INCLUDEDIR}>
        $<INSTALL_INTERFACE:${KDE_INSTALL_INCLUDEDIR}/PingwinStyle>
)
target_link_libraries(PingwinStyle
    PUBLIC Qt6::Core Qt6::Gui KF6::ConfigCore
    PRIVATE KF6::CoreAddons Qt6::DBus
)
set_target_properties(PingwinStyle PROPERTIES
    VERSION ${PINGWINSTYLE_VERSION}
    SOVERSION 0
    OUTPUT_NAME pingwinstyle
    EXPORT_NAME Style
)

install(TARGETS PingwinStyle EXPORT PingwinStyleTargets ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})
install(FILES src/style.h src/tokens.h src/colour.h ${CMAKE_CURRENT_BINARY_DIR}/pingwinstyle_export.h
        DESTINATION ${KDE_INSTALL_INCLUDEDIR}/PingwinStyle)

# CMake package for components built in other repositories (SMOD, KWin effects):
#   find_package(PingwinStyle) + target_link_libraries(... Pingwin::Style)
set(PINGWINSTYLE_CMAKECONFIG_DIR ${KDE_INSTALL_CMAKEPACKAGEDIR}/PingwinStyle)
configure_package_config_file(PingwinStyleConfig.cmake.in
    ${CMAKE_CURRENT_BINARY_DIR}/PingwinStyleConfig.cmake
    INSTALL_DESTINATION ${PINGWINSTYLE_CMAKECONFIG_DIR})
write_basic_package_version_file(${CMAKE_CURRENT_BINARY_DIR}/PingwinStyleConfigVersion.cmake
    VERSION ${PINGWINSTYLE_VERSION} COMPATIBILITY SameMinorVersion)
install(FILES ${CMAKE_CURRENT_BINARY_DIR}/PingwinStyleConfig.cmake
              ${CMAKE_CURRENT_BINARY_DIR}/PingwinStyleConfigVersion.cmake
        DESTINATION ${PINGWINSTYLE_CMAKECONFIG_DIR})
install(EXPORT PingwinStyleTargets NAMESPACE Pingwin:: FILE PingwinStyleTargets.cmake
        DESTINATION ${PINGWINSTYLE_CMAKECONFIG_DIR})

# QML module
ecm_add_qml_module(pingwinstyleqml URI org.aeroshell.style GENERATE_PLUGIN_SOURCE)
target_sources(pingwinstyleqml PRIVATE qml/stylesingleton.h)
target_include_directories(pingwinstyleqml PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/qml)
target_link_libraries(pingwinstyleqml PRIVATE Qt6::Qml PingwinStyle)
ecm_finalize_qml_module(pingwinstyleqml)

# pingwin-style: show, list and apply styles
add_library(pingwinstyleapplier STATIC applier/stylecatalog.cpp applier/applyplan.cpp
    applier/appentries.cpp applier/appentries.h)
target_include_directories(pingwinstyleapplier PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/applier)
target_link_libraries(pingwinstyleapplier PUBLIC PingwinStyle Qt6::Core Qt6::DBus Qt6::Xml KF6::ConfigCore)
set_target_properties(pingwinstyleapplier PROPERTIES POSITION_INDEPENDENT_CODE ON)

add_executable(pingwin-style applier/main.cpp)
target_link_libraries(pingwin-style PRIVATE pingwinstyleapplier)
install(TARGETS pingwin-style ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})

# The style choice of a new user (T26, STY-024): the object behind the four
# cards and the list of styles (chooser/chooser.cpp), shared by the window
# below and by the first page of the atpootb wizard - the first login is one
# window, and both show the same cards (chooser/StyleCards.qml).
add_library(pingwinstylechooser STATIC chooser/chooser.cpp chooser/chooser.h)
target_include_directories(pingwinstylechooser PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/chooser)
target_link_libraries(pingwinstylechooser PUBLIC pingwinstyleapplier Qt6::Core Qt6::Quick KF6::I18n)
set_target_properties(pingwinstylechooser PROPERTIES POSITION_INDEPENDENT_CODE ON)

# pingwin-style-welcome: the style choice shown once, at a new user's first
# login (T26, STY-024). It applies through pingwin-style, like the settings do.
add_executable(pingwin-style-welcome chooser/main.cpp)
target_link_libraries(pingwin-style-welcome PRIVATE pingwinstylechooser Qt6::QuickControls2)
install(TARGETS pingwin-style-welcome ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})
install(FILES chooser/StyleChooser.qml chooser/StyleCards.qml DESTINATION ${KDE_INSTALL_DATADIR}/pingwin/chooser)
install(FILES chooser/previews/xp.png chooser/previews/7.png chooser/previews/10.png chooser/previews/11.png
        DESTINATION ${KDE_INSTALL_DATADIR}/pingwin/chooser/previews)
install(FILES chooser/locale/ru/LC_MESSAGES/pingwin-style-welcome.mo
        DESTINATION ${KDE_INSTALL_LOCALEDIR}/ru/LC_MESSAGES)

# pingwin-colour: Windows' colour window in each style (T32, COL-007). It
# writes the person's colour choice through the same path as
# "pingwin-style colour" (ColourOverrides in libpingwinstyle).
add_executable(pingwin-colour colourwindow/main.cpp colourwindow/colourwindow.cpp colourwindow/colourwindow.h)
target_link_libraries(pingwin-colour PRIVATE PingwinStyle Qt6::Quick Qt6::QuickControls2 KF6::I18n)
install(TARGETS pingwin-colour ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})
install(FILES colourwindow/ColourWindow.qml colourwindow/ColourPageClassic.qml colourwindow/ColourPageTen.qml
        DESTINATION ${KDE_INSTALL_DATADIR}/pingwin/colourwindow)
install(FILES colourwindow/locale/ru/LC_MESSAGES/pingwin-colour.mo
        DESTINATION ${KDE_INSTALL_LOCALEDIR}/ru/LC_MESSAGES)

# pingwin-run and pingwin-shutdown: Windows' "Run" and shutdown windows
# (T15, KEY-007, DLG-RUN-001, DLG-SHUT-001). Qt Widgets, so our QStyle draws
# their controls; the text is in each program's own translation domain.
add_library(pingwindialogs STATIC dialogs/sessionactions.cpp dialogs/sessionactions.h
    dialogs/windowplacement.cpp dialogs/windowplacement.h)
target_link_libraries(pingwindialogs PUBLIC PingwinStyle Qt6::Core Qt6::Gui Qt6::DBus KF6::I18n)
set_target_properties(pingwindialogs PROPERTIES POSITION_INDEPENDENT_CODE ON)

add_executable(pingwin-run dialogs/runmain.cpp dialogs/rundialog.cpp dialogs/rundialog.h)
target_link_libraries(pingwin-run PRIVATE pingwindialogs Qt6::Widgets KF6::I18n KF6::Service)
install(TARGETS pingwin-run ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})
install(FILES dialogs/locale/ru/LC_MESSAGES/pingwin-run.mo
        DESTINATION ${KDE_INSTALL_LOCALEDIR}/ru/LC_MESSAGES)

# pingwin-confirm: the question before the Recycle Bin is emptied (T52
# round 2, MENU-TRASH), a Widgets program like the two above so our QStyle
# draws its Yes and No; one run asks once and its exit status is the answer.
add_executable(pingwin-confirm dialogs/confirmmain.cpp dialogs/confirmdialog.cpp dialogs/confirmdialog.h)
target_link_libraries(pingwin-confirm PRIVATE pingwindialogs Qt6::Widgets KF6::I18n)
install(TARGETS pingwin-confirm ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})
install(FILES dialogs/locale/ru/LC_MESSAGES/pingwin-confirm.mo
        DESTINATION ${KDE_INSTALL_LOCALEDIR}/ru/LC_MESSAGES)

# pingwin-about: "About Pingwin", Windows' winver.
add_executable(pingwin-about dialogs/aboutmain.cpp)
target_compile_definitions(pingwin-about PRIVATE PINGWIN_VERSION="${PINGWINSTYLE_VERSION}")
target_link_libraries(pingwin-about PRIVATE pingwindialogs Qt6::Widgets KF6::I18n)
install(TARGETS pingwin-about ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})
install(FILES dialogs/pingwin-about.desktop DESTINATION ${KDE_INSTALL_APPDIR})
install(FILES ../../assets/banner-dark.png ../../assets/banner-light.png
        DESTINATION ${KDE_INSTALL_DATADIR}/pingwin)
install(FILES ../../assets/logo-256.png DESTINATION ${KDE_INSTALL_DATADIR}/icons/hicolor/256x256/apps RENAME pingwin.png)
install(FILES dialogs/locale/ru/LC_MESSAGES/pingwin-about.mo
        DESTINATION ${KDE_INSTALL_LOCALEDIR}/ru/LC_MESSAGES)

add_executable(pingwin-shutdown dialogs/shutdownmain.cpp dialogs/shutdowndialog.cpp dialogs/shutdowndialog.h)
target_link_libraries(pingwin-shutdown PRIVATE pingwindialogs Qt6::Widgets KF6::I18n)
install(TARGETS pingwin-shutdown ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})
install(FILES dialogs/locale/ru/LC_MESSAGES/pingwin-shutdown.mo
        DESTINATION ${KDE_INSTALL_LOCALEDIR}/ru/LC_MESSAGES)

# Qt style plugin: XP push buttons and scroll bars from the style tokens,
# the rest from Fusion.  Select it with `-style pingwin`.
add_library(pingwinstyleplugin MODULE
    qstyle/pingwinplugin.cpp
    qstyle/pingwinproxystyle.cpp
    qstyle/pingwinproxystyle.h
    qstyle/mnemonics.cpp
    qstyle/mnemonics.h
    qstyle/pingwin.json
)
set_target_properties(pingwinstyleplugin PROPERTIES AUTOMOC ON)
target_link_libraries(pingwinstyleplugin PRIVATE PingwinStyle Qt6::Widgets)
install(TARGETS pingwinstyleplugin LIBRARY DESTINATION ${KDE_INSTALL_QTPLUGINDIR}/styles)

# Style descriptions, read by pingwin-style
install(DIRECTORY ${CMAKE_SOURCE_DIR}/styles/ DESTINATION ${KDE_INSTALL_DATADIR}/pingwin/styles
        FILES_MATCHING PATTERN "*.json")

# The names of programs every style shares (T68); a style adds only differences.
install(FILES ${CMAKE_SOURCE_DIR}/misc/apps.json DESTINATION ${KDE_INSTALL_DATADIR}/pingwin)

if(BUILD_TESTING)
    add_subdirectory(autotests)
endif()
