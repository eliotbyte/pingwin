# Notes for AI agents

## Where things get built

- The checkout pins `PROJECT_VERSION 6.8.0` and asks Plasma for that version, so the full
  project configures only against Plasma 6.8 (KDE neon or a 6.8 dev setup). A host with Plasma
  6.6/6.7 fails at `find_package(Plasma)`. This is expected — do not chase dependencies for it.
- The version-independent parts (`libs/`, `plasma/look-and-feel/`) are built inside a test VM by
  `tools/vm/setup-atp.sh ours`: it writes a wrapper project in the VM that adds only those two
  directories, configures with `CMAKE_INSTALL_PREFIX=/usr`, runs ctest, installs. Use that wrapper
  rather than a hand-written one.
- If a standalone harness is needed anyway: `find_package(Qt6 REQUIRED COMPONENTS Core Qml)` must
  come **before** `include(ECMQmlModule)`. ECM picks its Qt5 or Qt6 QML implementation from
  `QT_MAJOR_VERSION` at include time; otherwise it silently takes the Qt5 path, no
  `qmltyperegistrar` runs, no plugin metadata is generated, and
  `aeroshellstyle-test::qmlSingleton` fails with "module org.aeroshell.style is not installed".
  `QT_QML_OUTPUT_DIRECTORY` then defaults to `${CMAKE_BINARY_DIR}/bin`, which is what
  `QML_IMPORT_DIR` in `autotests/CMakeLists.txt` expects. Tests: 13 (StyleTest) + 10 (apply). `StyleTest::stylePalette` loads the clock plasmoid's
  `StylePalette.qml` from `plasma/plasmoids/`, so the harness needs `plasma/` next to `libs/` and `styles/`.
- The clock plasmoid (`io.gitgud.wackyideas.digitalclocklite`) now imports `org.aeroshell.style`:
  without `libs/aeroshellstyle` installed it fails to load. Install that first.

## Repository

- `VISION.md`, `docs/experience/` and `research/` are deliberately gitignored (local notes and
  Windows source material); keep them out of commits.
- Research on real Windows lives in `~/VMs/*-files/` and `research/`; only measurements and
  behavioural descriptions may go into the repository.
