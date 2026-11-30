// SPDX-License-Identifier: LGPL-2.1-or-later

#include "aeroshellproxystyle.h"

#include <QFontMetrics>
#include <QLinearGradient>
#include <QPainter>
#include <QPainterPath>
#include <QPolygonF>
#include <QStyleOptionButton>
#include <QStyleOptionSlider>

#include <cmath>

using namespace Qt::StringLiterals;

namespace Aeroshell
{

namespace
{

qreal snap(qreal value, qreal dpr)
{
    return std::round(value * dpr) / dpr;
}

QRectF snapped(const QRect &rect, qreal dpr)
{
    const QRectF r(rect);
    return QRectF(snap(r.left(), dpr), snap(r.top(), dpr), snap(r.width(), dpr), snap(r.height(), dpr));
}

qreal thinLine(int logical, qreal dpr)
{
    const int pixels = qMax(1, qRound(logical * dpr));
    return pixels / dpr;
}

StyleInfo currentInfo()
{
    const QString forced = qEnvironmentVariable("AEROSHELL_STYLE");
    if (!forced.isEmpty()) {
        const QStringList parts = forced.split(u'/');
        StyleInfo info;
        if (!parts.isEmpty()) {
            info.family = parts.at(0);
        }
        if (parts.size() > 1) {
            info.variant = parts.at(1);
        }
        if (parts.size() > 2) {
            info.mode = parts.at(2);
        }
        return info;
    }
    return Style::self()->info();
}

} // namespace

ProxyStyle::ProxyStyle()
    : QProxyStyle(QStringLiteral("Fusion"))
    , m_info(currentInfo())
    , m_tokens(StyleTokens::load(m_info))
    , m_ours(m_info.family == u"xp"_s && m_tokens.loaded)
{
}

void ProxyStyle::drawControl(ControlElement element, const QStyleOption *option, QPainter *painter, const QWidget *widget) const
{
    if (m_ours && element == CE_PushButtonBevel) {
        if (const auto *button = qstyleoption_cast<const QStyleOptionButton *>(option)) {
            drawButtonBevel(button, painter);
            return;
        }
    }

    if (m_ours && element == CE_PushButtonLabel) {
        if (const auto *button = qstyleoption_cast<const QStyleOptionButton *>(option)) {
            QStyleOptionButton copy(*button);
            const bool enabled = button->state & State_Enabled;
            copy.palette.setColor(QPalette::ButtonText, enabled ? m_tokens.button.text : m_tokens.button.textDisabled);
            QProxyStyle::drawControl(element, &copy, painter, widget);
            return;
        }
    }

    QProxyStyle::drawControl(element, option, painter, widget);
}

void ProxyStyle::drawButtonBevel(const QStyleOptionButton *button, QPainter *painter) const
{
    const ButtonTokens &t = m_tokens.button;
    const qreal dpr = painter->device()->devicePixelRatioF();
    const QRectF rect = snapped(button->rect, dpr);

    const bool enabled = button->state & State_Enabled;
    const bool down = button->state & State_Sunken;
    const bool hover = enabled && (button->state & State_MouseOver);
    const bool isDefault = button->features & QStyleOptionButton::DefaultButton;
    const qreal border = thinLine(t.border, dpr);
    const qreal radius = t.radius;

    QColor top;
    QColor middle;
    QColor bottom;
    QColor borderColor;
    if (!enabled) {
        top = middle = bottom = t.disabledFace;
        borderColor = t.borderDisabled;
    } else if (down) {
        top = t.pressedTop;
        middle = t.pressedMiddle;
        bottom = t.pressedBottom;
        borderColor = t.borderColor;
    } else {
        top = t.top;
        middle = t.middle;
        bottom = t.bottom;
        borderColor = t.borderColor;
    }

    painter->save();
    painter->setRenderHint(QPainter::Antialiasing, true);

    QPainterPath outer;
    outer.addRoundedRect(rect, radius, radius);
    painter->fillPath(outer, borderColor);

    const QRectF inner = rect.adjusted(border, border, -border, -border);
    const qreal innerRadius = qMax<qreal>(0, radius - border);
    QPainterPath innerPath;
    innerPath.addRoundedRect(inner, innerRadius, innerRadius);

    QLinearGradient fill(inner.topLeft(), inner.bottomLeft());
    fill.setColorAt(0, top);
    fill.setColorAt(down ? t.pressedMiddleAt : t.middleAt, middle);
    fill.setColorAt(1, bottom);
    painter->fillPath(innerPath, fill);

    if (enabled && !down && (hover || isDefault)) {
        const QColor accent = hover ? t.hoverInner : t.defaultAccent;
        const qreal inset = border * 1.5;
        const QRectF accentRect = inner.adjusted(inset, inset, -inset, -inset);
        const qreal accentRadius = qMax<qreal>(0, innerRadius - inset);
        painter->setBrush(Qt::NoBrush);
        painter->setPen(QPen(accent, border));
        painter->drawRoundedRect(accentRect, accentRadius, accentRadius);
        if (hover) {
            painter->setPen(QPen(t.hoverBottom, border));
            painter->drawLine(QPointF(accentRect.left() + 2, accentRect.bottom()),
                              QPointF(accentRect.right() - 2, accentRect.bottom()));
        }
    }

    painter->restore();
}

void ProxyStyle::drawComplexControl(ComplexControl control, const QStyleOptionComplex *option, QPainter *painter, const QWidget *widget) const
{
    if (m_ours && control == CC_ScrollBar) {
        if (const auto *slider = qstyleoption_cast<const QStyleOptionSlider *>(option)) {
            drawScrollBar(slider, painter);
            return;
        }
    }
    QProxyStyle::drawComplexControl(control, option, painter, widget);
}

QRect ProxyStyle::subControlRect(ComplexControl control, const QStyleOptionComplex *option, SubControl subControl, const QWidget *widget) const
{
    if (m_ours && control == CC_ScrollBar) {
        if (const auto *slider = qstyleoption_cast<const QStyleOptionSlider *>(option)) {
            QRect subLine;
            QRect addLine;
            QRect groove;
            QRect thumb;
            scrollBarRects(slider, &subLine, &addLine, &groove, &thumb);
            switch (subControl) {
            case SC_ScrollBarSubLine:
                return subLine;
            case SC_ScrollBarAddLine:
                return addLine;
            case SC_ScrollBarGroove:
                return groove;
            case SC_ScrollBarSlider:
                return thumb;
            case SC_All:
                return slider->rect;
            default:
                break;
            }
        }
    }
    return QProxyStyle::subControlRect(control, option, subControl, widget);
}

void ProxyStyle::scrollBarRects(const QStyleOptionSlider *slider, QRect *subLine, QRect *addLine, QRect *groove, QRect *thumb) const
{
    const ScrollBarTokens &t = m_tokens.scrollbar;
    const QRect r = slider->rect;
    const bool vertical = slider->orientation == Qt::Vertical;
    const int end = t.arrow;

    if (vertical) {
        *subLine = QRect(r.left(), r.top(), r.width(), end);
        *addLine = QRect(r.left(), r.bottom() - end + 1, r.width(), end);
        *groove = QRect(r.left(), subLine->bottom() + 1, r.width(), r.height() - 2 * end);
    } else {
        *subLine = QRect(r.left(), r.top(), end, r.height());
        *addLine = QRect(r.right() - end + 1, r.top(), end, r.height());
        *groove = QRect(subLine->right() + 1, r.top(), r.width() - 2 * end, r.height());
    }

    const int span = slider->maximum - slider->minimum;
    const int grooveLength = vertical ? groove->height() : groove->width();
    int length = grooveLength;
    int position = 0;
    if (span > 0) {
        length = qMax(t.minThumb, qRound(qreal(grooveLength) * slider->pageStep / (span + slider->pageStep)));
        length = qMin(length, grooveLength);
        position = qRound(qreal(grooveLength - length) * (slider->sliderPosition - slider->minimum) / span);
        position = qBound(0, position, grooveLength - length);
        if (slider->upsideDown) {
            position = grooveLength - length - position;
        }
    }

    *thumb = vertical ? QRect(groove->left(), groove->top() + position, groove->width(), length)
                      : QRect(groove->left() + position, groove->top(), length, groove->height());
}

void ProxyStyle::drawScrollBar(const QStyleOptionSlider *slider, QPainter *painter) const
{
    const ScrollBarTokens &t = m_tokens.scrollbar;
    const qreal dpr = painter->device()->devicePixelRatioF();
    const bool enabled = slider->state & State_Enabled;
    const bool vertical = slider->orientation == Qt::Vertical;

    QRect subLineRect;
    QRect addLineRect;
    QRect grooveRect;
    QRect thumbRect;
    scrollBarRects(slider, &subLineRect, &addLineRect, &grooveRect, &thumbRect);

    const QRectF groove = snapped(grooveRect, dpr);
    const QRectF thumb = snapped(thumbRect, dpr);
    const QRectF subLine = snapped(subLineRect, dpr);
    const QRectF addLine = snapped(addLineRect, dpr);

    painter->save();

    QLinearGradient track;
    if (vertical) {
        track = QLinearGradient(groove.left(), 0, groove.right(), 0);
    } else {
        track = QLinearGradient(0, groove.top(), 0, groove.bottom());
    }
    track.setColorAt(0, t.trackNear);
    track.setColorAt(1, t.trackFar);
    painter->fillRect(groove, track);
    painter->fillRect(subLine, track);
    painter->fillRect(addLine, track);

    drawArrow(subLine, slider->orientation, false, enabled, painter);
    drawArrow(addLine, slider->orientation, true, enabled, painter);

    QColor near = t.thumbNear;
    QColor far = t.thumbFar;
    QColor edge = t.thumbEdge;
    QColor border = t.thumbBorder;
    if (!enabled) {
        near = t.thumbDisabledNear;
        far = t.thumbDisabledFar;
        edge = m_tokens.button.borderDisabled;
        border = m_tokens.button.disabledFace;
    } else if ((slider->state & State_Sunken) && (slider->activeSubControls & SC_ScrollBarSlider)) {
        near = t.thumbPressedNear;
        far = t.thumbPressedFar;
    } else if ((slider->state & State_MouseOver) && (slider->activeSubControls & SC_ScrollBarSlider)) {
        near = t.thumbHotNear;
        far = t.thumbHotFar;
    }

    const qreal inset = t.thumbInset;
    const qreal borderWidth = thinLine(1, dpr);
    const QRectF outer = thumb.adjusted(inset, inset, -inset, -inset);
    painter->fillRect(outer, edge);
    const QRectF white = outer.adjusted(borderWidth, borderWidth, -borderWidth, -borderWidth);
    painter->fillRect(white, border);
    const QRectF fill = white.adjusted(borderWidth, borderWidth, -borderWidth, -borderWidth);

    QLinearGradient thumbGradient;
    if (vertical) {
        thumbGradient = QLinearGradient(fill.left(), 0, fill.right(), 0);
    } else {
        thumbGradient = QLinearGradient(0, fill.top(), 0, fill.bottom());
    }
    thumbGradient.setColorAt(0, near);
    thumbGradient.setColorAt(1, far);
    painter->fillRect(fill, thumbGradient);

    painter->restore();
}

void ProxyStyle::drawArrow(const QRectF &rect, Qt::Orientation orientation, bool forward, bool enabled, QPainter *painter) const
{
    const ScrollBarTokens &t = m_tokens.scrollbar;
    const qreal dpr = painter->device()->devicePixelRatioF();
    const qreal halfWidth = qMax<qreal>(2.0, snap(rect.width() * 0.15, dpr));
    const qreal halfHeight = qMax<qreal>(1.5, snap(rect.height() * 0.09, dpr));
    const QPointF center = rect.center();

    QPolygonF arrow;
    if (orientation == Qt::Vertical) {
        const qreal direction = forward ? 1 : -1;
        arrow << QPointF(center.x() - halfWidth, center.y() - direction * halfHeight)
              << QPointF(center.x() + halfWidth, center.y() - direction * halfHeight)
              << QPointF(center.x(), center.y() + direction * halfHeight);
    } else {
        const qreal direction = forward ? 1 : -1;
        arrow << QPointF(center.x() - direction * halfWidth, center.y() - halfHeight)
              << QPointF(center.x() - direction * halfWidth, center.y() + halfHeight)
              << QPointF(center.x() + direction * halfWidth, center.y());
    }

    painter->save();
    painter->setRenderHint(QPainter::Antialiasing, true);
    if (!enabled) {
        painter->setPen(Qt::NoPen);
        painter->setBrush(t.arrowDisabled);
    } else {
        QLinearGradient gradient(rect.topLeft(), rect.bottomLeft());
        gradient.setColorAt(0, t.arrowNear);
        gradient.setColorAt(1, t.arrowFar);
        painter->setPen(Qt::NoPen);
        painter->setBrush(gradient);
    }
    painter->drawPolygon(arrow);
    painter->restore();
}

int ProxyStyle::pixelMetric(PixelMetric metric, const QStyleOption *option, const QWidget *widget) const
{
    if (m_ours) {
        switch (metric) {
        case PM_ScrollBarExtent:
            return m_tokens.scrollbar.extent;
        case PM_ScrollBarSliderMin:
            return m_tokens.scrollbar.minThumb;
        case PM_ButtonMargin:
            return m_tokens.button.padding;
        case PM_DefaultFrameWidth:
            return m_tokens.button.border;
        default:
            break;
        }
    }
    return QProxyStyle::pixelMetric(metric, option, widget);
}

QSize ProxyStyle::sizeFromContents(ContentsType type, const QStyleOption *option, const QSize &size, const QWidget *widget) const
{
    if (m_ours && type == CT_PushButton) {
        if (const auto *button = qstyleoption_cast<const QStyleOptionButton *>(option)) {
            const ButtonTokens &t = m_tokens.button;
            int width = button->fontMetrics.horizontalAdvance(button->text) + 2 * (t.padding + t.border);
            if (!button->icon.isNull()) {
                width += button->iconSize.width() + 4;
            }
            return QSize(qMax(t.minWidth, width), t.height);
        }
    }
    return QProxyStyle::sizeFromContents(type, option, size, widget);
}

} // namespace Aeroshell
