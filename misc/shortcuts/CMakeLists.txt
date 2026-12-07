# The process behind Win+E and Ctrl+Shift+Esc (see AGENTS.md, "Keyboard
# shortcuts"): KGlobalAccel only reads the [services] entries of
# kglobalshortcutsrc at its start, so a running session needs a client that
# holds those two shortcuts.

add_executable(aerothemeplasma-shortcuts aerothemeplasma-shortcuts.cpp)
target_link_libraries(aerothemeplasma-shortcuts Qt6::Core Qt6::Gui KF6::GlobalAccel KF6::KIOGui)
install(TARGETS aerothemeplasma-shortcuts ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})

install(FILES aerothemeplasma-shortcuts.desktop DESTINATION ${KDE_INSTALL_DATADIR}/applications)
install(FILES autostart/aerothemeplasma-shortcuts.desktop DESTINATION ${KDE_INSTALL_SYSCONFDIR}/xdg/autostart/)
