// SPDX-License-Identifier: LGPL-2.1-or-later

#include "shutdowndialog.h"
#include "windowplacement.h"

#include <QComboBox>
#include <QDir>
#include <QHBoxLayout>
#include <QLabel>
#include <QLinearGradient>
#include <QMessageBox>
#include <QMouseEvent>
#include <QPainter>
#include <QProcess>
#include <QPushButton>
#include <QUrl>
#include <QVBoxLayout>

#include <KLocalizedString>

#include "style.h"

using namespace Qt::StringLiterals;

namespace
{

constexpr int kXpWidth = 430;
constexpr int kXpHeight = 250;
constexpr int kTileWidth = 124;
constexpr int kTileHeight = 140;
constexpr int kTileTop = 36;
constexpr int kTileSpacing = 16;

QColor styleColour(const QString &name, const QColor &fallback)
{
    const QColor colour = Aeroshell::Style::self()->colour(name);
    return colour.isValid() ? colour : fallback;
}

} // namespace

ShutdownDialog::ShutdownDialog(QWidget *parent)
    : QDialog(parent)
{
    setObjectName(u"aeroshell-shutdown-dialog"_s);
    setWindowIcon(QIcon::fromTheme(u"system-shutdown"_s));
    setWindowFlag(Qt::WindowContextHelpButtonHint, false);
    m_family = Aeroshell::Style::self()->family();

    if (xpLook()) {
        buildXp();
    } else {
        buildModern();
    }
}

bool ShutdownDialog::xpLook() const
{
    return m_family == u"xp"_s;
}

void ShutdownDialog::buildModern()
{
    setWindowTitle(i18nc("Window title of the shutdown window", "Shut Down Windows"));
    setFixedWidth(430);

    auto *icon = new QLabel(this);
    icon->setPixmap(QIcon::fromTheme(u"system-shutdown"_s).pixmap(32, 32));
    icon->setFixedSize(32, 32);

    auto *question = new QLabel(i18n("What do you want the computer to do?"), this);
    question->setTextFormat(Qt::PlainText);

    auto *top = new QHBoxLayout;
    top->addWidget(icon, 0, Qt::AlignTop);
    top->addSpacing(10);
    top->addWidget(question, 1);

    m_actions = new QComboBox(this);
    m_actions->setSizePolicy(QSizePolicy::Expanding, QSizePolicy::Fixed);
    const QVector<QPair<Aeroshell::PowerAction, QString>> items = {
        {Aeroshell::PowerAction::SwitchUser, i18n("Switch user")},
        {Aeroshell::PowerAction::Logout, i18n("Log off")},
        {Aeroshell::PowerAction::Suspend, i18n("Sleep")},
        {Aeroshell::PowerAction::Shutdown, i18n("Shut down")},
        {Aeroshell::PowerAction::Reboot, i18n("Restart")},
    };
    for (const auto &[action, text] : items) {
        if (!Aeroshell::powerActionAvailable(action)) {
            continue;
        }
        m_actions->addItem(text, int(action));
        if (action == Aeroshell::PowerAction::Shutdown) {
            m_actions->setCurrentIndex(m_actions->count() - 1);
        } else if (m_actions->currentIndex() < 0) {
            m_actions->setCurrentIndex(0);
        }
    }

    // Windows 10 and 11 explain the chosen action under the list; 7 does not.
    m_description = new QLabel(this);
    m_description->setWordWrap(true);
    m_description->setTextFormat(Qt::PlainText);
    m_description->setVisible(m_family == u"10"_s || m_family == u"11"_s);

    auto *ok = new QPushButton(i18n("OK"), this);
    ok->setDefault(true);
    auto *cancel = new QPushButton(i18n("Cancel"), this);
    cancel->setAutoDefault(false);
    auto *help = new QPushButton(i18n("Help"), this);
    help->setAutoDefault(false);

    // Windows puts them at the right end: OK, Cancel, Help.
    auto *buttons = new QHBoxLayout;
    buttons->addStretch(1);
    buttons->addWidget(ok);
    buttons->addWidget(cancel);
    buttons->addWidget(help);

    auto *layout = new QVBoxLayout(this);
    layout->setContentsMargins(14, 14, 14, 12);
    layout->addLayout(top);
    layout->addSpacing(14);
    layout->addWidget(m_actions);
    layout->addWidget(m_description);
    layout->addSpacing(18);
    layout->addLayout(buttons);

    connect(m_actions, &QComboBox::currentIndexChanged, this, &ShutdownDialog::updateDescription);
    updateDescription();
    connect(ok, &QPushButton::clicked, this, &ShutdownDialog::confirm);
    connect(cancel, &QPushButton::clicked, this, &QDialog::reject);
    // Windows' Help opens its help; on this system that is KHelpCenter.
    connect(help, &QPushButton::clicked, this, [] {
        QProcess::startDetached(u"khelpcenter"_s, {}, QDir::homePath());
    });
}

void ShutdownDialog::buildXp()
{
    setWindowTitle(i18nc("Window title of the XP turn off window", "Turn Off Computer"));
    setFixedSize(kXpWidth, kXpHeight);

    // XP's log-off screen: Stand By, Turn Off, Restart as three large tiles
    // on the blue background (XpTurnOff.qml draws the same screen in QML).
    const QVector<QPair<Aeroshell::PowerAction, QString>> tiles = {
        {Aeroshell::PowerAction::Suspend, i18n("Stand By")},
        {Aeroshell::PowerAction::Shutdown, i18n("Turn Off")},
        {Aeroshell::PowerAction::Reboot, i18n("Restart")},
    };
    for (const auto &[action, text] : tiles) {
        if (Aeroshell::powerActionAvailable(action)) {
            m_tileActions << action;
        }
    }

    m_cancel = new QPushButton(i18n("Cancel"), this);
    m_cancel->setAutoDefault(false);
    connect(m_cancel, &QPushButton::clicked, this, &QDialog::reject);
    setMouseTracking(true);
}

QRect ShutdownDialog::tileRect(int index) const
{
    const int count = m_tileActions.size();
    const int rowWidth = count * kTileWidth + qMax(0, count - 1) * kTileSpacing;
    const int left = (width() - rowWidth) / 2;
    return QRect(left + index * (kTileWidth + kTileSpacing), kTileTop, kTileWidth, kTileHeight);
}

void ShutdownDialog::paintEvent(QPaintEvent *event)
{
    if (!xpLook()) {
        QDialog::paintEvent(event);
        return;
    }

    QPainter painter(this);
    painter.setRenderHint(QPainter::Antialiasing);
    QLinearGradient background(0, 0, 0, height());
    background.setColorAt(0.0, styleColour(u"start.xp.header2"_s, QColor(0x00, 0x58, 0xe6)));
    background.setColorAt(1.0, styleColour(u"start.xp.footer2"_s, QColor(0x00, 0x41, 0xc1)));
    painter.fillRect(rect(), background);

    const QColor text = styleColour(u"start.xp.footerText"_s, Qt::white);
    QFont label(u"Tahoma"_s);
    label.setPixelSize(12);
    label.setBold(true);
    painter.setFont(label);

    for (int i = 0; i < m_tileActions.size(); ++i) {
        const QRect tile = tileRect(i);
        const bool hovered = i == m_hovered;
        painter.setPen(QPen(QColor(255, 255, 255, hovered ? 190 : 115), 1));
        painter.setBrush(QColor(255, 255, 255, hovered ? 72 : 31));
        painter.drawRoundedRect(tile, 5, 5);

        QString icon;
        QString name;
        switch (m_tileActions[i]) {
        case Aeroshell::PowerAction::Suspend:
            icon = u"system-suspend"_s;
            name = i18n("Stand By");
            break;
        case Aeroshell::PowerAction::Reboot:
            icon = u"system-reboot"_s;
            name = i18n("Restart");
            break;
        default:
            icon = u"system-shutdown"_s;
            name = i18n("Turn Off");
            break;
        }
        const QPixmap pixmap = QIcon::fromTheme(icon).pixmap(48, 48);
        painter.drawPixmap(tile.center().x() - 24, tile.top() + 10, pixmap);
        painter.setPen(text);
        const QRect line(tile.left() + 2, tile.top() + 66, tile.width() - 4, 40);
        painter.drawText(line, Qt::AlignHCenter | Qt::AlignTop | Qt::TextWordWrap, name);
    }

    if (m_cancel) {
        const QSize hint = m_cancel->sizeHint();
        m_cancel->setGeometry(width() - 12 - hint.width(), height() - 12 - hint.height(),
                              hint.width(), hint.height());
    }
}

void ShutdownDialog::mouseMoveEvent(QMouseEvent *event)
{
    if (!xpLook()) {
        QDialog::mouseMoveEvent(event);
        return;
    }
    int hovered = -1;
    for (int i = 0; i < m_tileActions.size(); ++i) {
        if (tileRect(i).contains(event->position().toPoint())) {
            hovered = i;
            break;
        }
    }
    if (hovered != m_hovered) {
        m_hovered = hovered;
        update();
    }
}

void ShutdownDialog::mousePressEvent(QMouseEvent *event)
{
    if (!xpLook()) {
        QDialog::mousePressEvent(event);
        return;
    }
    for (int i = 0; i < m_tileActions.size(); ++i) {
        if (tileRect(i).contains(event->position().toPoint())) {
            runTile(i);
            return;
        }
    }
    QDialog::mousePressEvent(event);
}

void ShutdownDialog::leaveEvent(QEvent *event)
{
    if (m_hovered != -1) {
        m_hovered = -1;
        update();
    }
    QDialog::leaveEvent(event);
}

void ShutdownDialog::runTile(int index)
{
    if (Aeroshell::requestPowerAction(m_tileActions[index])) {
        accept();
    } else {
        QMessageBox::warning(this, windowTitle(), i18n("The computer could not be shut down."));
    }
}

void ShutdownDialog::updateDescription()
{
    if (!m_description || !m_actions) {
        return;
    }
    // isVisible() is false while the dialog is still being built (its parent
    // is not shown yet), so the style decides, not the widget's state.
    if (m_family != u"10"_s && m_family != u"11"_s) {
        m_description->clear();
        return;
    }
    const auto action = Aeroshell::PowerAction(m_actions->currentData().toInt());
    switch (action) {
    case Aeroshell::PowerAction::SwitchUser:
        m_description->setText(i18n("Switches to another user account."));
        break;
    case Aeroshell::PowerAction::Logout:
        m_description->setText(i18n("Closes all apps and signs you out."));
        break;
    case Aeroshell::PowerAction::Suspend:
        m_description->setText(i18n("Puts the computer to sleep."));
        break;
    case Aeroshell::PowerAction::Reboot:
        m_description->setText(i18n("Closes all apps and restarts the computer."));
        break;
    default:
        m_description->setText(i18n("Closes all apps and turns off the computer."));
        break;
    }
}

void ShutdownDialog::confirm()
{
    if (!m_actions) {
        return;
    }
    const auto action = Aeroshell::PowerAction(m_actions->currentData().toInt());
    if (Aeroshell::requestPowerAction(action)) {
        accept();
    } else {
        QMessageBox::warning(this, windowTitle(), i18n("The computer could not be shut down."));
    }
}

void ShutdownDialog::showDialog()
{
    if (!isVisible()) {
        adjustSize();
        if (xpLook()) {
            setFixedSize(kXpWidth, kXpHeight);
        }
        Aeroshell::placeWindow(u"aeroshell-shutdown-dialog"_s, u"aeroshell-shutdown"_s,
                               Aeroshell::centredPlacement(size()));
    }
    show();
    raise();
    activateWindow();
    updateDescription();
}

ShutdownAdaptor::ShutdownAdaptor(ShutdownDialog *dialog)
    : QDBusAbstractAdaptor(dialog)
    , m_dialog(dialog)
{
}

void ShutdownAdaptor::show()
{
    m_dialog->showDialog();
}
