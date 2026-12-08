// SPDX-License-Identifier: LGPL-2.1-or-later

// Windows' confirmation of "Empty Recycle Bin" (T52 round 2, MENU-TRASH): the
// question Windows asks before it throws the bin's contents away. A Qt Widgets
// program, so our QStyle draws its Yes and No, as it draws the Run and shutdown
// windows; the wording follows the style (XP's message box says it in XP's
// words, 7 and 10/11 in their own task dialog's).
//
// One run asks once and answers with its exit status: 0 for Yes, 1 for No, so
// the desktop can carry out the emptying only if the person agreed.

#pragma once

#include <QDialog>

class QLabel;
class QPushButton;

class ConfirmDialog : public QDialog
{
    Q_OBJECT

public:
    /// What is being deleted: only the whole Recycle Bin so far.
    enum class Kind {
        EmptyTrash,
    };

    ConfirmDialog(Kind kind, int count, QWidget *parent = nullptr);

    /// Places the window in the middle of the screen and shows it.
    void showDialog();

private:
    void build();

    Kind m_kind;
    int m_count;
    QString m_family;
    QPushButton *m_yes = nullptr;
    QPushButton *m_no = nullptr;
};
