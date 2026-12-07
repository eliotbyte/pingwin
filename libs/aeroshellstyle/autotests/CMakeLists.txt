find_package(Qt6 REQUIRED COMPONENTS Test Qml)
include(ECMAddTests)

ecm_add_test(styletest.cpp
    TEST_NAME aeroshellstyle-test
    LINK_LIBRARIES Qt6::Test Qt6::Qml KF6::ConfigCore AeroshellStyle
)
# Where the org.aeroshell.style module lands in the build tree.
target_compile_definitions(aeroshellstyle-test PRIVATE
    QML_IMPORT_DIR="${CMAKE_BINARY_DIR}/bin"
    STYLES_DIR="${CMAKE_SOURCE_DIR}/styles"
    STYLE_PALETTE_QML="${CMAKE_SOURCE_DIR}/plasma/plasmoids/io.gitgud.wackyideas.digitalclocklite/contents/ui/StylePalette.qml")

# The colour inputs and formulas (T31, COL-002): the functions, the condition,
# cycles and unknown names, and every styles/<family>.json.
ecm_add_test(colourtest.cpp
    TEST_NAME aeroshellstyle-colourtest
    LINK_LIBRARIES Qt6::Test KF6::ConfigCore AeroshellStyle
)
target_compile_definitions(aeroshellstyle-colourtest PRIVATE STYLES_DIR="${CMAKE_SOURCE_DIR}/styles")

ecm_add_test(applytest.cpp
    TEST_NAME aeroshellstyle-applytest
    LINK_LIBRARIES Qt6::Test Qt6::Xml aeroshellstyleapplier
)
target_compile_definitions(aeroshellstyle-applytest PRIVATE STYLES_DIR="${CMAKE_SOURCE_DIR}/styles")

# The QStyle's own behaviour (SH_UnderlineShortcut needs windows and a
# QApplication): the plugin's sources are compiled into the test.
ecm_add_test(mnemonictest.cpp
    ../qstyle/aeroshellproxystyle.cpp ../qstyle/aeroshellproxystyle.h
    ../qstyle/mnemonics.cpp ../qstyle/mnemonics.h
    TEST_NAME aeroshellstyle-mnemonictest
    LINK_LIBRARIES Qt6::Test Qt6::Widgets AeroshellStyle
)
set_target_properties(aeroshellstyle-mnemonictest PROPERTIES AUTOMOC ON)
target_include_directories(aeroshellstyle-mnemonictest PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/../qstyle)
target_compile_definitions(aeroshellstyle-mnemonictest PRIVATE STYLES_DIR="${CMAKE_SOURCE_DIR}/styles")
set_tests_properties(aeroshellstyle-mnemonictest PROPERTIES
    ENVIRONMENT "QT_QPA_PLATFORM=offscreen;AEROSHELL_STYLE=xp/blue/light;AEROSHELL_STYLES_DIR=${CMAKE_SOURCE_DIR}/styles")

# Manual visual check of the Qt style at several scale factors; not a ctest.
add_executable(aeroshellstyle-gallery qstylegallery.cpp)
target_link_libraries(aeroshellstyle-gallery PRIVATE AeroshellStyle Qt6::Widgets)
