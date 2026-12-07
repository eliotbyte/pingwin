// SPDX-License-Identifier: LGPL-2.1-or-later

// Windows' shutdown window (T15, DLG-SHUT-001): "Завершение работы" in the
// look of 7/10/11, XP's "Выключить компьютер" with its three large buttons in
// the XP style. A Qt Widgets program, so our QStyle draws its controls; Alt+F4
// on the empty desktop opens it (a KWin script asks over D-Bus).

#pragma once

#include <QDBusAbstractAdaptor>
#include <QDialog>
#include <QVector>

#include "sessionactions.h"

class QComboBox;
class QLabel;
class QPushButton;

class ShutdownDialog : public QDialog
{
    Q_OBJECT

public:
    explicit ShutdownDialog(QWidget *parent = nullptr);

    /// Shows (or raises) the one window of the program.
    void showDialog();

protected:
    void paintEvent(QPaintEvent *event) override;
    void mouseMoveEvent(QMouseEvent *event) override;
    void mousePressEvent(QMouseEvent *event) override;
    void leaveEvent(QEvent *event) override;

private:
    bool xpLook() const;
    void buildModern();
    void buildXp();
    void confirm();
    void updateDescription();
    QRect tileRect(int index) const;
    void runTile(int index);

    QComboBox *m_actions = nullptr;
    QLabel *m_description = nullptr;
    QPushButton *m_cancel = nullptr;
    QVector<Aeroshell::PowerAction> m_tileActions;
    int m_hovered = -1;
    QString m_family;
};

class ShutdownAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.aeroshell.Shutdown")

public:
    explicit ShutdownAdaptor(ShutdownDialog *dialog);

public Q_SLOTS:
    /// What the KWin script asks for on Alt+F4 with no window: the window
    /// comes up (the D-Bus service also starts the program when it is not
    /// running yet).
    void show();

private:
    ShutdownDialog *m_dialog;
};
