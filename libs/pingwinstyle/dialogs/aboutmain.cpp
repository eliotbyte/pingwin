// SPDX-License-Identifier: LGPL-2.1-or-later

// pingwin-about: "About Pingwin", in the place of Windows' winver ("winver" in
// the Run window starts it).

#include <QApplication>
#include <QDialog>
#include <QIcon>
#include <QLabel>
#include <QPixmap>
#include <QPushButton>
#include <QStandardPaths>
#include <QVBoxLayout>

#include <KLocalizedString>

#include "style.h"
#include "windowplacement.h"

using namespace Qt::StringLiterals;

namespace
{
QString styleName(const QString &family)
{
    return family == u"xp"_s ? u"Windows XP"_s : u"Windows %1"_s.arg(family);
}
}

int main(int argc, char **argv)
{
    QApplication app(argc, argv);
    QCoreApplication::setApplicationName(u"pingwin-about"_s);
    QGuiApplication::setDesktopFileName(u"pingwin-about"_s);
    KLocalizedString::setApplicationDomain("pingwin-about");

    const auto *style = Pingwin::Style::self();

    QDialog dialog;
    dialog.setWindowTitle(i18nc("@title:window", "About Pingwin"));
    dialog.setWindowIcon(QIcon::fromTheme(u"pingwin"_s));
    dialog.setWindowFlag(Qt::WindowMinimizeButtonHint, false);
    dialog.setWindowFlag(Qt::WindowMaximizeButtonHint, false);

    // The banner's tagline is white in one picture and navy in the other.
    const bool dark = dialog.palette().color(QPalette::Window).lightness() < 128;
    const QString file = QStandardPaths::locate(QStandardPaths::GenericDataLocation,
                                                dark ? u"pingwin/banner-dark.png"_s : u"pingwin/banner-light.png"_s);
    auto *banner = new QLabel(&dialog);
    QPixmap picture(file);
    if (!picture.isNull()) {
        const qreal dpr = dialog.devicePixelRatioF();
        picture = picture.scaledToWidth(qRound(380 * dpr), Qt::SmoothTransformation);
        picture.setDevicePixelRatio(dpr);
        banner->setPixmap(picture);
    }
    banner->setAlignment(Qt::AlignCenter);

    auto *line = new QFrame(&dialog);
    line->setFrameShape(QFrame::HLine);
    line->setFrameShadow(QFrame::Sunken);

    auto label = [&dialog](const QString &text) {
        auto *l = new QLabel(text, &dialog);
        l->setWordWrap(true);
        l->setFixedWidth(400);
        return l;
    };
    auto *version = label(i18nc("@info version, name of the current style", "Version %1, style: %2", QStringLiteral(PINGWIN_VERSION),
                                styleName(style->family())));
    auto *based = label(i18nc("@info", "Based on AeroThemePlasma by wackyideas and contributors. Free software under the GNU AGPL."));
    auto *notMicrosoft = label(i18nc("@info", "Pingwin is not affiliated with Microsoft. Windows is a trademark of Microsoft Corporation."));
    auto *link = label(u"<a href=\"https://github.com/eliotbyte/pingwin\">github.com/eliotbyte/pingwin</a>"_s);
    link->setOpenExternalLinks(true);

    auto *ok = new QPushButton(i18nc("@action:button", "OK"), &dialog);
    ok->setDefault(true);
    QObject::connect(ok, &QPushButton::clicked, &dialog, &QDialog::accept);

    auto *layout = new QVBoxLayout(&dialog);
    layout->setSizeConstraint(QLayout::SetFixedSize);
    layout->setContentsMargins(18, 16, 18, 14);
    layout->setSpacing(10);
    layout->addWidget(banner);
    layout->addWidget(line);
    layout->addWidget(version);
    layout->addWidget(based);
    layout->addWidget(notMicrosoft);
    layout->addWidget(link);
    layout->addWidget(ok, 0, Qt::AlignRight);

    dialog.adjustSize();
    Pingwin::placeWindow(u"pingwin-about-dialog"_s, u"pingwin-about"_s, Pingwin::centredPlacement(dialog.size()));
    dialog.show();
    ok->setFocus();
    return app.exec();
}
