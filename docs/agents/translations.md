# Translations

## Translations

- `tools/i18n/plasmoid-po.sh PACKAGE_DIR` collects every `i18n()` string of the
  package into `translate/template.pot`, merges `translate/ru.po` and compiles
  `contents/locale/ru/LC_MESSAGES/plasma_applet_<Id>.mo`, which is where Plasma
  looks for a **QML-only** package's translations (the panel, the clock).
- A package whose C++ side calls `i18n()` - SevenStart, the tray - asks Qt's
  translation paths instead (`/usr/share/locale/ru/LC_MESSAGES/`), and the `.mo`
  inside the package is not read at all: the menu stays English with the `.mo`
  sitting right next to the QML. `plasma/plasmoids/CMakeLists.txt` and
  `systemtray_src/systemtray/CMakeLists.txt` therefore install every package's
  `.mo` into `${KDE_INSTALL_LOCALEDIR}` too.
- `i18nd("plasma_lookandfeel_org.kde.lookandfeel", …)` is translated only if
  that domain's Russian `.mo` is installed - a minimal KDE (the stand) has
  none, so the 7 Start menu showed "Shut down" in English. Use the package's
  own `i18n()` for our strings.
- `msgattrib` counts the po header as an entry: the script subtracts it, so
  `0 untranslated` means every visible string has a translation.
