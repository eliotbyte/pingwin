// SPDX-License-Identifier: LGPL-2.1-or-later

#include "rundialog.h"
#include "windowplacement.h"

#include <QComboBox>
#include <QDir>
#include <QFileDialog>
#include <QFileInfo>
#include <QHash>
#include <QHBoxLayout>
#include <QLabel>
#include <QLineEdit>
#include <QMessageBox>
#include <QProcess>
#include <QPushButton>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QUrl>
#include <QVBoxLayout>

#include <KConfigGroup>
#include <KLocalizedString>
#include <KSharedConfig>
#include <KService>

using namespace Qt::StringLiterals;

namespace
{

// Windows names people type that are not Linux programs (DLG-RUN-001): the
// table the task asks for, one program each, easy to extend. A name is
// replaced by its program; anything typed after it stays as arguments.
QString aliasFor(const QString &name)
{
    static const QHash<QString, QString> aliases = {
        {u"notepad"_s, u"kate"_s}, // text editor
        {u"cmd"_s, u"konsole"_s}, // terminal
        {u"control"_s, u"systemsettings"_s}, // Control Panel
        {u"explorer"_s, u"dolphin"_s}, // File Explorer
        {u"calc"_s, u"kcalc"_s}, // Calculator
        {u"winver"_s, u"pingwin-about"_s}, // About
        {u"taskmgr"_s, u"plasma-systemmonitor"_s}, // Task Manager
    };
    QString key = name.toLower();
    if (key.endsWith(u".exe"_s)) {
        key.chop(4);
    }
    return aliases.value(key);
}

bool startProgram(const QString &program, const QStringList &arguments)
{
    return QProcess::startDetached(program, arguments, QDir::homePath());
}

// What Windows' Run hands to the shell: a path or an address goes to the
// program registered for it. Qt's QDesktopServices looked like it did this
// but /tmp opened nothing (it reported success and no folder came up), so the
// shell's own opener is called - the same one a click in a file manager uses.
bool shellOpen(const QString &what)
{
    return startProgram(QStandardPaths::findExecutable(u"xdg-open"_s), {what});
}

// A .desktop file, by its id or the name typed without the suffix.
bool startDesktopFile(const QString &text)
{
    KService::Ptr service = KService::serviceByStorageId(text);
    if (!service) {
        service = KService::serviceByStorageId(text + u".desktop"_s);
    }
    if (!service) {
        return false;
    }
    // The Exec line with its field codes taken out (Windows has no %U).
    QString exec = service->exec();
    static const QRegularExpression fieldCodes(u"%[fFuUdDnNickvm]"_s);
    exec.remove(fieldCodes);
    QStringList parts = QProcess::splitCommand(exec);
    if (parts.isEmpty()) {
        return false;
    }
    return startProgram(parts.takeFirst(), parts);
}

} // namespace

RunDialog::RunDialog(QWidget *parent)
    : QDialog(parent)
{
    setObjectName(u"pingwin-run-dialog"_s);
    setWindowTitle(i18nc("Window title of the Run window", "Run"));
    setWindowIcon(QIcon::fromTheme(u"system-run"_s));
    setWindowFlag(Qt::WindowContextHelpButtonHint, false);
    setFixedWidth(430);

    auto *icon = new QLabel(this);
    icon->setPixmap(QIcon::fromTheme(u"system-run"_s).pixmap(32, 32));
    icon->setFixedSize(32, 32);

    auto *text = new QLabel(i18n("Type the name of a program, folder, document, or Internet resource that you want to open."), this);
    text->setWordWrap(true);
    // Windows' window is about 420 px wide: the text takes two lines beside
    // the icon rather than three.
    text->setMinimumWidth(330);
    text->setTextFormat(Qt::PlainText);

    auto *top = new QHBoxLayout;
    top->addWidget(icon, 0, Qt::AlignTop);
    top->addSpacing(10);
    top->addWidget(text, 1);

    auto *openLabel = new QLabel(i18n("&Open:"), this);
    m_command = new QComboBox(this);
    m_command->setEditable(true);
    m_command->setInsertPolicy(QComboBox::NoInsert);
    m_command->setSizePolicy(QSizePolicy::Expanding, QSizePolicy::Fixed);
    openLabel->setBuddy(m_command);

    // The recently typed lines, the newest first, as Windows' drop-down has.
    const KConfigGroup history(KSharedConfig::openConfig(u"pingwinrunrc"_s), u"History"_s);
    const QStringList entries = history.readEntry(u"Entries"_s, QStringList());
    for (const QString &entry : entries) {
        m_command->addItem(entry);
    }
    m_command->setCurrentText(QString());

    auto *form = new QHBoxLayout;
    form->addWidget(openLabel);
    form->addSpacing(6);
    form->addWidget(m_command, 1);

    auto *ok = new QPushButton(i18n("OK"), this);
    ok->setDefault(true);
    auto *cancel = new QPushButton(i18n("Cancel"), this);
    auto *browse = new QPushButton(i18n("Browse…"), this);
    cancel->setAutoDefault(false);
    browse->setAutoDefault(false);

    auto *buttons = new QHBoxLayout;
    buttons->addStretch(1);
    buttons->addWidget(ok);
    buttons->addWidget(cancel);
    buttons->addWidget(browse);

    auto *layout = new QVBoxLayout(this);
    // Windows' Run window always has the same size; a fixed layout keeps the
    // height the placement below works out before the window maps.
    layout->setSizeConstraint(QLayout::SetFixedSize);
    layout->setContentsMargins(12, 12, 12, 12);
    layout->addLayout(top);
    layout->addSpacing(12);
    layout->addLayout(form);
    layout->addSpacing(14);
    layout->addLayout(buttons);

    connect(ok, &QPushButton::clicked, this, &RunDialog::runCommand);
    connect(cancel, &QPushButton::clicked, this, &QDialog::reject);
    connect(browse, &QPushButton::clicked, this, &RunDialog::browse);
    connect(m_command, &QComboBox::activated, this, &RunDialog::runCommand);
    connect(m_command->lineEdit(), &QLineEdit::returnPressed, this, &RunDialog::runCommand);
    // Alt+O and the like work as in any Windows dialog (the style has the
    // mnemonic underlines, T08).

}

void RunDialog::showDialog()
{
    if (!isVisible()) {
        // The rule has to be in place before the window maps.
        Pingwin::placeWindow(u"pingwin-run-dialog"_s, u"pingwin-run"_s,
                               Pingwin::bottomLeftPlacement(sizeHint()));
    }
    show();
    raise();
    activateWindow();
    m_command->lineEdit()->setFocus();
    m_command->lineEdit()->selectAll();
}

void RunDialog::browse()
{
    const QString file = QFileDialog::getOpenFileName(this, i18n("Browse"), QDir::homePath());
    if (!file.isEmpty()) {
        m_command->setCurrentText(file);
    }
}

void RunDialog::remember(const QString &text)
{
    KConfigGroup history(KSharedConfig::openConfig(u"pingwinrunrc"_s), u"History"_s);
    QStringList entries = history.readEntry(u"Entries"_s, QStringList());
    entries.removeAll(text);
    entries.prepend(text);
    while (entries.size() > 10) {
        entries.removeLast();
    }
    history.writeEntry(u"Entries"_s, entries);
    history.config()->sync();
}

void RunDialog::reportNotFound(const QString &text)
{
    QMessageBox box(this);
    box.setIcon(QMessageBox::Warning);
    box.setWindowTitle(i18nc("Window title of the Run window", "Run"));
    box.setText(i18n("Cannot find the file \"%1\". Make sure the file name is typed correctly and try again.", text));
    box.addButton(QMessageBox::Ok);
    box.exec();
    m_command->lineEdit()->setFocus();
    m_command->lineEdit()->selectAll();
}

void RunDialog::runCommand()
{
    const QString typed = m_command->currentText().trimmed();
    if (typed.isEmpty()) {
        return;
    }

    // An address goes to the browser, a folder or document to the program
    // that opens it - as Windows hands both to the shell.
    if (typed.contains(u"://"_s)) {
        if (shellOpen(typed)) {
            remember(typed);
            accept();
        }
        return;
    }

    QString path = typed;
    if (path == u"~"_s || path.startsWith(u"~/"_s)) {
        path.replace(0, 1, QDir::homePath());
    }
    if (QFileInfo::exists(path)) {
        if (shellOpen(path)) {
            remember(typed);
            accept();
        }
        return;
    }

    QStringList parts = QProcess::splitCommand(typed);
    QString program = parts.takeFirst();
    const QString alias = aliasFor(program);
    if (!alias.isEmpty()) {
        program = alias;
    }
    const QString executable = QStandardPaths::findExecutable(program);
    if (!executable.isEmpty()) {
        if (startProgram(executable, parts)) {
            remember(typed);
            accept();
        }
        return;
    }
    if (parts.isEmpty() && startDesktopFile(program)) {
        remember(typed);
        accept();
        return;
    }
    reportNotFound(typed);
}

RunAdaptor::RunAdaptor(RunDialog *dialog)
    : QDBusAbstractAdaptor(dialog)
    , m_dialog(dialog)
{
}

void RunAdaptor::show()
{
    m_dialog->showDialog();
}
