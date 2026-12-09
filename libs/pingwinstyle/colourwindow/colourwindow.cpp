// SPDX-License-Identifier: LGPL-2.1-or-later

#include "colourwindow.h"

#include <QDir>
#include <QImage>
#include <QStandardPaths>

#include <KConfig>
#include <KConfigGroup>

using namespace Qt::StringLiterals;
using Pingwin::Style;

namespace
{
// Windows 7's "Window Color" shows sixteen samples in two rows of eight. The
// numbers are the colours of the reference Windows 7 window, measured there
// (research/win7, see the report of T32): the Aero palette around its blue.
const char *const sevenSamples[] = {
    "#a4c2e8", "#9bc4e2", "#8fc0eb", "#7ba7d6", "#8d8ce0", "#a98bd9", "#c48bd0", "#d98bb5",
    "#e2a48b", "#e0b46b", "#c9c26a", "#a8c97b", "#7cc47f", "#6ac2a4", "#8f8f8f", "#6d6d6d",
};

// Windows 10's and 11's "Windows colors": 48 samples in six rows of eight,
// sampled from the reference Windows 10 at 1024x768 (the tick of the selected
// blue covers its middle, so the first sample of the third row is the accent
// Windows 10 starts with).
const char *const tenSamples[] = {
    "#ffb900", "#ff8c00", "#f7630c", "#ca5010", "#da3b01", "#ef6950", "#d13438", "#ff4343",
    "#e74856", "#e81123", "#ea005e", "#c30052", "#e3008c", "#bf0077", "#c239b3", "#9a0089",
    "#0078d7", "#0063b1", "#8e8cd8", "#6b69d6", "#8764b8", "#744da9", "#b146c2", "#881798",
    "#0099bc", "#2d7d9a", "#00b7c3", "#038387", "#00b294", "#018574", "#00cc6a", "#10893e",
    "#7a7574", "#5d5a58", "#68768a", "#515c6b", "#567c73", "#486860", "#498205", "#107c10",
    "#767676", "#4c4a48", "#69797e", "#4a5459", "#647c64", "#525e54", "#847545", "#7e735f",
};

QVariantList list(const char *const *colours, int count)
{
    QVariantList out;
    out.reserve(count);
    for (int i = 0; i < count; ++i) {
        out.append(QString::fromLatin1(colours[i]));
    }
    return out;
}

/// The average colour of the current wallpaper's saturated part: Windows'
/// "Automatically pick an accent colour from my background". The wallpaper is
/// the desktop containment's Image plugin's URL, with Plasma's "#light"/"#dark"
/// fragment after a '#'; that fragment is not part of the file.
QColor accentFromWallpaper()
{
    const auto rc = KSharedConfig::openConfig(u"plasma-org.kde.plasma.desktop-appletsrc"_s, KConfig::SimpleConfig);
    QString image;
    for (const QString &group : rc->groupList()) {
        KConfigGroup wallpaper(rc, group);
        if (!group.endsWith(u"Wallpaper][org.kde.image][General]"_s)) {
            continue;
        }
        const QString value = wallpaper.readEntry("Image", QString());
        if (!value.isEmpty()) {
            image = value;
            break;
        }
    }
    const int fragment = image.indexOf(u'#');
    if (fragment >= 0) {
        image.truncate(fragment);
    }
    QImage picture;
    if (image.startsWith(u"file://"_s)) {
        picture.load(QUrl(image).toLocalFile());
    } else if (!image.isEmpty()) {
        picture.load(image);
    }
    if (picture.isNull()) {
        // Plasma's wallpaper packages name a folder; take the variant's file.
        const QString path = QStandardPaths::locate(QStandardPaths::GenericDataLocation, u"wallpapers/%1/contents/images/1920x1080.png"_s.arg(image));
        if (!path.isEmpty()) {
            picture.load(path);
        }
    }
    if (picture.isNull()) {
        return {};
    }
    picture = picture.scaled(32, 32, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
    qint64 red = 0;
    qint64 green = 0;
    qint64 blue = 0;
    int counted = 0;
    for (int y = 0; y < picture.height(); ++y) {
        for (int x = 0; x < picture.width(); ++x) {
            const QColor pixel = picture.pixelColor(x, y);
            const qreal saturation = pixel.hsvSaturationF();
            const qreal value = pixel.valueF();
            if (saturation < 0.15 || value < 0.2 || value > 0.95) {
                continue;
            }
            red += pixel.red();
            green += pixel.green();
            blue += pixel.blue();
            ++counted;
        }
    }
    if (counted == 0) {
        return {};
    }
    return QColor(int(red / counted), int(green / counted), int(blue / counted));
}
} // namespace

ColourWindow::ColourWindow(QObject *parent)
    : QObject(parent)
{
    m_opened = Pingwin::readColourChoice();
    sync();
}

void ColourWindow::sync()
{
    Style *style = Style::self();
    m_accent = style->accent().name(QColor::HexRgb);
    m_intensity = style->intensity();
    m_transparency = style->transparency();
    m_accentOnStart = style->accentOnStart();
    m_accentChosen = Pingwin::readColourChoice().accent.has_value();
    m_error = style->colourError();
    Q_EMIT changed();
}

QString ColourWindow::family() const
{
    return Style::self()->family();
}

bool ColourWindow::dark() const
{
    return Style::self()->dark();
}

bool ColourWindow::classic() const
{
    const QString f = family();
    return f == u"xp"_s || f == u"7"_s;
}

QString ColourWindow::accent() const
{
    return m_accent;
}

qreal ColourWindow::intensity() const
{
    return m_intensity;
}

bool ColourWindow::transparency() const
{
    return m_transparency;
}

bool ColourWindow::accentOnStart() const
{
    return m_accentOnStart;
}

bool ColourWindow::accentChosen() const
{
    return m_accentChosen;
}

bool ColourWindow::hasError() const
{
    return !m_error.isEmpty();
}

QString ColourWindow::errorText() const
{
    return m_error;
}

QVariantList ColourWindow::samplesSeven() const
{
    return list(sevenSamples, int(std::size(sevenSamples)));
}

QVariantList ColourWindow::samplesTen() const
{
    return list(tenSamples, int(std::size(tenSamples)));
}

void ColourWindow::setAccent(const QString &accent)
{
    const QColor colour(accent);
    if (!colour.isValid() || colour.name(QColor::HexRgb) == m_accent) {
        return;
    }
    m_accent = colour.name(QColor::HexRgb);
    write();
}

void ColourWindow::setAccentColour(const QString &accent)
{
    setAccent(accent);
}

void ColourWindow::setIntensity(qreal intensity)
{
    intensity = qBound(0.0, intensity, 1.0);
    if (qFuzzyCompare(intensity + 1.0, m_intensity + 1.0)) {
        return;
    }
    m_intensity = intensity;
    write();
}

void ColourWindow::setTransparency(bool transparency)
{
    if (transparency == m_transparency) {
        return;
    }
    m_transparency = transparency;
    write();
}

void ColourWindow::setAccentOnStart(bool on)
{
    if (on == m_accentOnStart) {
        return;
    }
    m_accentOnStart = on;
    write();
}

void ColourWindow::setAccentFromHsv(int hue, int saturation, int brightness)
{
    // Windows 7's three sliders are 0..100 each; hue is a circle.
    const QColor colour = QColor::fromHsv((hue * 360 / 100) % 360, saturation * 255 / 100, brightness * 255 / 100);
    setAccent(colour.name(QColor::HexRgb));
}

void ColourWindow::setAccentFromWallpaper()
{
    const QColor colour = accentFromWallpaper();
    if (colour.isValid()) {
        setAccent(colour.name(QColor::HexRgb));
    }
}

void ColourWindow::write()
{
    Pingwin::ColourOverrides choice;
    choice.accent = QColor(m_accent);
    choice.intensity = m_intensity;
    choice.transparency = m_transparency;
    choice.accentOnStart = m_accentOnStart;
    choice.accentOnTaskbar = m_accentOnStart;
    // Titlebars follow the accent only once the frames do (T12); the input is
    // left as it was rather than written to a surface that does not show it.
    choice.accentOnTitlebars = Style::self()->accentOnTitlebars();
    Pingwin::writeColourChoice(choice);
    m_choice = choice;
    m_accentChosen = true;
    Style::self()->reload();
    Pingwin::syncGlassColour();
    m_error = Style::self()->colourError();
    Q_EMIT changed();
}

void ColourWindow::keep()
{
    m_opened = m_choice;
}

void ColourWindow::revert()
{
    Pingwin::resetColourChoice();
    if (!m_opened.isEmpty()) {
        Pingwin::writeColourChoice(m_opened);
    }
    Style::self()->reload();
    Pingwin::syncGlassColour();
    m_choice = {};
    sync();
}

void ColourWindow::resetToStyle()
{
    Pingwin::resetColourChoice();
    m_opened = {};
    m_choice = {};
    m_accentChosen = false;
    Style::self()->reload();
    Pingwin::syncGlassColour();
    sync();
}
