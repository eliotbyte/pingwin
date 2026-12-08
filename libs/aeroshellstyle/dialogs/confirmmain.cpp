// SPDX-License-Identifier: LGPL-2.1-or-later

// aeroshell-confirm: Windows' question before the Recycle Bin is emptied
// (T52 round 2, MENU-TRASH). The desktop's icon runs it and empties the bin
// only when the answer was "Yes": the exit status is 0 for Yes, 1 for No.
//
//   aeroshell-confirm --empty-trash 3

#include <QApplication>
#include <QCommandLineParser>

#include <KLocalizedString>

using namespace Qt::StringLiterals;

#include "confirmdialog.h"

int main(int argc, char **argv)
{
    QApplication app(argc, argv);
    QCoreApplication::setApplicationName(u"aeroshell-confirm"_s);
    QGuiApplication::setDesktopFileName(u"aeroshell-confirm"_s);
    KLocalizedString::setApplicationDomain("aeroshell-confirm");

    QCommandLineParser parser;
    parser.setApplicationDescription(u"Confirm emptying the Recycle Bin"_s);
    parser.addHelpOption();
    // The number Windows puts in its question ("... these items (3)?").
    QCommandLineOption emptyTrash(u"empty-trash"_s,
                                  u"Ask before the Recycle Bin holding this many items is emptied."_s,
                                  u"items"_s);
    parser.addOption(emptyTrash);
    parser.process(app);

    if (!parser.isSet(emptyTrash)) {
        parser.showHelp(2);
    }
    bool ok = false;
    const int count = parser.value(emptyTrash).toInt(&ok);

    ConfirmDialog dialog(ConfirmDialog::Kind::EmptyTrash, ok ? count : 0);
    dialog.showDialog();
    return dialog.exec() == QDialog::Accepted ? 0 : 1;
}
