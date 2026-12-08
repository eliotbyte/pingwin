# The process behind Win+E, Ctrl+Shift+Esc, Win+R and Alt+F4 (see AGENTS.md,
# "Keyboard shortcuts"): KGlobalAccel only reads the [services] entries of
# kglobalshortcutsrc at its start, so a running session needs a client that
# holds those shortcuts - and one that hands Alt+F4 to our KWin script.

add_executable(aerothemeplasma-shortcuts aerothemeplasma-shortcuts.cpp)
target_link_libraries(aerothemeplasma-shortcuts Qt6::Core Qt6::Gui Qt6::DBus KF6::GlobalAccel KF6::KIOGui)
install(TARGETS aerothemeplasma-shortcuts ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})

install(FILES aerothemeplasma-shortcuts.desktop DESTINATION ${KDE_INSTALL_DATADIR}/applications)
install(FILES aeroshell-run.desktop DESTINATION ${KDE_INSTALL_DATADIR}/applications)
install(FILES autostart/aerothemeplasma-shortcuts.desktop DESTINATION ${KDE_INSTALL_SYSCONFDIR}/xdg/autostart/)

# Alt+F4 on the empty desktop (T15): the KWin script the client loads, and the
# D-Bus service file that starts the shutdown window when it is not running.
install(FILES ${CMAKE_SOURCE_DIR}/misc/kwin/aeroshell-alt-f4.js
        DESTINATION ${KDE_INSTALL_DATADIR}/aeroshell/kwin)
# Windows' window keys (T53): Win+M / Win+Shift+M, Win+Home, Win+Up / Win+Down,
# Win+Ctrl+D / Win+Ctrl+F4. The client loads this one at every start as well.
install(FILES ${CMAKE_SOURCE_DIR}/misc/kwin/aeroshell-windows-keys.js
        DESTINATION ${KDE_INSTALL_DATADIR}/aeroshell/kwin)
install(FILES org.aeroshell.Shutdown.service DESTINATION ${KDE_INSTALL_DATADIR}/dbus-1/services)
