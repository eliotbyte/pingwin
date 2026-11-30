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

ecm_add_test(applytest.cpp
    TEST_NAME aeroshellstyle-applytest
    LINK_LIBRARIES Qt6::Test aeroshellstyleapplier
)
target_compile_definitions(aeroshellstyle-applytest PRIVATE STYLES_DIR="${CMAKE_SOURCE_DIR}/styles")

# Manual visual check of the Qt style at several scale factors; not a ctest.
add_executable(aeroshellstyle-gallery qstylegallery.cpp)
target_link_libraries(aeroshellstyle-gallery PRIVATE AeroshellStyle Qt6::Widgets)
