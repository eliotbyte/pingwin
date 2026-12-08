// SPDX-License-Identifier: LGPL-2.1-or-later

#include "confirmdialog.h"
#include "windowplacement.h"

#include <QHBoxLayout>
#include <QLabel>
#include <QPushButton>
#include <QVBoxLayout>

#include <KLocalizedString>

#include "style.h"

using namespace Qt::StringLiterals;

ConfirmDialog::ConfirmDialog(Kind kind, int count, QWidget *parent)
    : QDialog(parent)
    , m_kind(kind)
    , m_count(count)
{
    m_family = Aeroshell::Style::self()->family();
    setObjectName(u"aeroshell-confirm-dialog"_s);
    setWindowIcon(QIcon::fromTheme(u"user-trash"_s));
    setWindowFlag(Qt::WindowContextHelpButtonHint, false);
    // Windows' question window carries only its close button: no "Свернуть",
    // no "Развернуть" (the flags a QDialog gets by default).
    setWindowFlag(Qt::WindowMinimizeButtonHint, false);
    setWindowFlag(Qt::WindowMaximizeButtonHint, false);
    build();
}

void ConfirmDialog::build()
{
    // Windows' title and question (glossary.md): XP's shell says it in a
    // message box of its own ("Confirm Multiple File Delete"), 7 greys the
    // same question into its task dialog "Delete Multiple Items", and 10/11
    // add the number of items to it.
    QString title;
    QString question;
    if (m_family == u"xp"_s) {
        title = i18nc("Window title of XP's confirmation of emptying the Recycle Bin", "Confirm Multiple File Delete");
    } else {
        title = i18nc("Window title of the confirmation of emptying the Recycle Bin", "Delete Multiple Items");
    }
    if (m_family == u"10"_s || m_family == u"11"_s) {
        question = i18nc("@info Question before the Recycle Bin is emptied, with the number of items",
                         "Are you sure you want to permanently delete these items (%1)?", m_count);
    } else {
        question = i18nc("@info Question before the Recycle Bin is emptied",
                         "Are you sure you want to delete all the items in the Recycle Bin?");
    }
    setWindowTitle(title);

    // XP's message box carries the information sign; the later dialogs show
    // the bin itself, as Windows does.
    auto *icon = new QLabel(this);
    const QString iconName = m_family == u"xp"_s ? u"dialog-information"_s : u"user-trash"_s;
    icon->setPixmap(QIcon::fromTheme(iconName).pixmap(32, 32));
    icon->setFixedSize(32, 32);

    auto *text = new QLabel(question, this);
    text->setTextFormat(Qt::PlainText);
    text->setWordWrap(true);
    text->setMinimumWidth(300);

    auto *top = new QHBoxLayout;
    top->addWidget(icon, 0, Qt::AlignTop);
    top->addSpacing(12);
    top->addWidget(text, 1);

    m_yes = new QPushButton(i18nc("@action:button Agree to emptying the Recycle Bin", "Yes"), this);
    m_yes->setDefault(true);
    m_no = new QPushButton(i18nc("@action:button Refuse to empty the Recycle Bin", "No"), this);
    m_no->setAutoDefault(false);

    auto *buttons = new QHBoxLayout;
    buttons->addStretch(1);
    buttons->addWidget(m_yes);
    buttons->addWidget(m_no);

    auto *layout = new QVBoxLayout(this);
    layout->setSizeConstraint(QLayout::SetFixedSize);
    layout->setContentsMargins(14, 14, 14, 12);
    layout->addLayout(top);
    layout->addSpacing(18);
    layout->addLayout(buttons);

    connect(m_yes, &QPushButton::clicked, this, &QDialog::accept);
    connect(m_no, &QPushButton::clicked, this, &QDialog::reject);
}

void ConfirmDialog::showDialog()
{
    if (!isVisible()) {
        adjustSize();
        Aeroshell::placeWindow(u"aeroshell-confirm-dialog"_s, u"aeroshell-confirm"_s,
                               Aeroshell::centredPlacement(size()));
    }
    show();
    raise();
    activateWindow();
    // Windows puts the question first: the answer it expects is the button
    // that has the focus, so Enter answers "Yes" and Escape answers "No".
    m_yes->setFocus();
}
