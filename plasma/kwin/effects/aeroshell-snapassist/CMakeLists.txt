# Snap Assist (T57): a C++ KWin effect, because it paints and takes the mouse
# and the keyboard - none of which a KWin script can do, and a scripted QML
# effect would replace the whole scene instead of drawing over it.
#
# Like aeroshell-xp-outline it is only a plugin in kwin/effects/plugins: its
# metadata.json is compiled into the library and KWin lists and loads it from
# there (see that effect's CMakeLists for why a KPackage copy is wrong).
kcoreaddons_add_plugin(aeroshell-snapassist
    SOURCES
        main.cpp
        snapassist.cpp
        snapassist.h
    INSTALL_NAMESPACE "kwin/effects/plugins"
)

target_link_libraries(aeroshell-snapassist PRIVATE
    KF6::CoreAddons
    KWin::kwin
)
