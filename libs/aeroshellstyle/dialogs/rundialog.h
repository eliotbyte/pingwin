// SPDX-License-Identifier: LGPL-2.1-or-later

// SPDX-License-Identifier: LGPL-2.1-or-later

#pragma once

#include <QDBusAbstractAdaptor>
#include <QDialog>

class QComboBox;
class QLabel;

class RunDialog : public QDialog
{
    Q_OBJECT

public:
    explicit RunDialog(QWidget *parent = nullptr);

    /// Shows (or raises) the one window of the program.
    void showDialog();

private:
    void runCommand();
    void browse();
    void reportNotFound(const QString &text);
    void remember(const QString &text);

    QComboBox *m_command = nullptr;
};

class RunAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.aeroshell.Run")

public:
    explicit RunAdaptor(RunDialog *dialog);

public Q_SLOTS:
    /// A second Win+R asks the running window to come up rather than opening
    /// a second one.
    void show();

private:
    RunDialog *m_dialog;
};
