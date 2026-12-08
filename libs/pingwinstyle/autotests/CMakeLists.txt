find_package(Qt6 REQUIRED COMPONENTS Test Qml)
include(ECMAddTests)

ecm_add_test(styletest.cpp
    TEST_NAME pingwinstyle-test
    LINK_LIBRARIES Qt6::Test Qt6::Qml KF6::ConfigCore PingwinStyle
)
# Where the org.aeroshell.style module lands in the build tree.
target_compile_definitions(pingwinstyle-test PRIVATE
    QML_IMPORT_DIR="${CMAKE_BINARY_DIR}/bin"
    STYLES_DIR="${CMAKE_SOURCE_DIR}/styles"
    STYLE_PALETTE_QML="${CMAKE_SOURCE_DIR}/plasma/plasmoids/io.gitgud.wackyideas.digitalclocklite/contents/ui/StylePalette.qml")

# The colour inputs and formulas (T31, COL-002): the functions, the condition,
# cycles and unknown names, and every styles/<family>.json.
ecm_add_test(colourtest.cpp
    TEST_NAME pingwinstyle-colourtest
    LINK_LIBRARIES Qt6::Test KF6::ConfigCore PingwinStyle
)
target_compile_definitions(pingwinstyle-colourtest PRIVATE STYLES_DIR="${CMAKE_SOURCE_DIR}/styles")

ecm_add_test(applytest.cpp
    TEST_NAME pingwinstyle-applytest
    LINK_LIBRARIES Qt6::Test Qt6::Xml pingwinstyleapplier
)
target_compile_definitions(pingwinstyle-applytest PRIVATE STYLES_DIR="${CMAKE_SOURCE_DIR}/styles")

# The QStyle's own behaviour (SH_UnderlineShortcut needs windows and a
# QApplication): the plugin's sources are compiled into the test.
ecm_add_test(mnemonictest.cpp
    ../qstyle/pingwinproxystyle.cpp ../qstyle/pingwinproxystyle.h
    ../qstyle/mnemonics.cpp ../qstyle/mnemonics.h
    TEST_NAME pingwinstyle-mnemonictest
    LINK_LIBRARIES Qt6::Test Qt6::Widgets PingwinStyle
)
set_target_properties(pingwinstyle-mnemonictest PROPERTIES AUTOMOC ON)
target_include_directories(pingwinstyle-mnemonictest PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/../qstyle)
target_compile_definitions(pingwinstyle-mnemonictest PRIVATE STYLES_DIR="${CMAKE_SOURCE_DIR}/styles")
set_tests_properties(pingwinstyle-mnemonictest PROPERTIES
    ENVIRONMENT "QT_QPA_PLATFORM=offscreen;PINGWIN_STYLE=xp/blue/light;PINGWIN_STYLES_DIR=${CMAKE_SOURCE_DIR}/styles")

# Manual visual check of the Qt style at several scale factors; not a ctest.
add_executable(pingwinstyle-gallery qstylegallery.cpp)
target_link_libraries(pingwinstyle-gallery PRIVATE PingwinStyle Qt6::Widgets)
