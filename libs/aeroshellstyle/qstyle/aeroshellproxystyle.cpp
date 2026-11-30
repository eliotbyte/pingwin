// SPDX-License-Identifier: LGPL-2.1-or-later

#include "aeroshellproxystyle.h"

#include <QFontMetrics>
#include <QLinearGradient>
#include <QPainter>
#include <QPainterPath>
#include <QPolygonF>
#include <QStyleOptionButton>
#include <QStyleOptionMenuItem>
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

void ProxyStyle::drawPrimitive(PrimitiveElement element, const QStyleOption *option, QPainter *painter, const QWidget *widget) const
{
    if (m_ours && (element == PE_IndicatorCheckBox || element == PE_IndicatorRadioButton)) {
        drawIndicator(option, element == PE_IndicatorRadioButton, painter);
        return;
    }
    if (m_ours && (element == PE_PanelLineEdit || element == PE_FrameLineEdit)) {
        const qreal dpr = painter->device()->devicePixelRatioF();
        drawField(snapped(option->rect, dpr), option->state & State_Enabled, option->state & State_HasFocus, painter);
        return;
    }
    if (m_ours && element == PE_PanelButtonTool) {
        drawToolButton(option, painter);
        return;
    }
    if (m_ours && (element == PE_PanelMenu || element == PE_PanelMenuBar)) {
        painter->fillRect(option->rect, QColor(QStringLiteral("#ece9d8")));
        if (element == PE_PanelMenu) {
            painter->setPen(QPen(QColor(QStringLiteral("#d5d2c5"))));
            painter->drawRect(option->rect.adjusted(0, 0, -1, -1));
        } else {
            painter->setPen(QPen(QColor(QStringLiteral("#d5d2c5"))));
            painter->drawLine(option->rect.bottomLeft(), option->rect.bottomRight());
        }
        return;
    }
    if (m_ours && element == PE_FrameGroupBox) {
        painter->setPen(QPen(QColor(QStringLiteral("#d0d0bf"))));
        painter->drawRect(option->rect.adjusted(0, 0, -1, -1));
        return;
    }
    if (m_ours && element == PE_FrameTabWidget) {
        painter->setPen(QPen(QColor(QStringLiteral("#919b9c"))));
        painter->setBrush(Qt::NoBrush);
        painter->drawRect(option->rect.adjusted(0, 0, -1, -1));
        return;
    }
    if (m_ours && element == PE_PanelTipLabel) {
        painter->fillRect(option->rect, QColor(QStringLiteral("#ffffe1")));
        painter->setPen(QPen(QColor(Qt::black)));
        painter->drawRect(option->rect.adjusted(0, 0, -1, -1));
        return;
    }
    if (m_ours && element == PE_PanelStatusBar) {
        painter->fillRect(option->rect, QColor(QStringLiteral("#ece9d8")));
        painter->setPen(QPen(QColor(QStringLiteral("#d5d2c5"))));
        painter->drawLine(option->rect.topLeft(), option->rect.topRight());
        return;
    }
    if (m_ours && element == PE_IndicatorHeaderArrow) {
        const qreal dpr = painter->device()->devicePixelRatioF();
        const QRectF r = snapped(option->rect, dpr);
        const qreal cx = r.center().x();
        const qreal cy = r.center().y();
        QPolygonF arrow;
        if (option->state & State_UpArrow) {
            arrow << QPointF(cx - 3, cy + 2) << QPointF(cx + 3, cy + 2) << QPointF(cx, cy - 2);
        } else {
            arrow << QPointF(cx - 3, cy - 2) << QPointF(cx + 3, cy - 2) << QPointF(cx, cy + 2);
        }
        painter->save();
        painter->setRenderHint(QPainter::Antialiasing, dpr > 1.0);
        painter->setPen(Qt::NoPen);
        painter->setBrush(QColor(QStringLiteral("#4d6185")));
        painter->drawPolygon(arrow);
        painter->restore();
        return;
    }
    if (m_ours && element == PE_IndicatorBranch) {
        if (!(option->state & State_Children)) {
            return;
        }
        const qreal dpr = painter->device()->devicePixelRatioF();
        const QRectF rect = snapped(option->rect, dpr);
        const qreal size = 9;
        QRectF box(0, 0, size, size);
        box.moveCenter(rect.center());
        painter->fillRect(box, Qt::white);
        painter->setPen(QPen(QColor(QStringLiteral("#7f9db9"))));
        painter->drawRect(box);
        painter->setPen(QPen(QColor(QStringLiteral("#4d6185")), thinLine(1, dpr)));
        painter->drawLine(box.left() + 2, box.center().y(), box.right() - 2, box.center().y());
        if (!(option->state & State_Open)) {
            painter->drawLine(box.center().x(), box.top() + 2, box.center().x(), box.bottom() - 2);
        }
        return;
    }
    QProxyStyle::drawPrimitive(element, option, painter, widget);
}

void ProxyStyle::drawIndicator(const QStyleOption *option, bool radio, QPainter *painter) const
{
    const IndicatorTokens &t = m_tokens.indicator;
    const qreal dpr = painter->device()->devicePixelRatioF();
    const QRectF rect = snapped(option->rect, dpr);
    const bool enabled = option->state & State_Enabled;
    const bool on = option->state & State_On;
    const bool mixed = option->state & State_NoChange;
    const bool down = option->state & State_Sunken;
    const bool hot = enabled && (option->state & State_MouseOver);
    const qreal border = thinLine(1, dpr);

    QColor borderColor = enabled ? t.border : t.borderDisabled;
    QColor top = enabled ? t.faceTop : t.faceDisabled;
    QColor bottom = enabled ? t.faceBottom : t.faceDisabled;
    if (enabled && down) {
        top = bottom = t.pressedFace;
    }

    painter->save();
    painter->setRenderHint(QPainter::Antialiasing, true);

    QPainterPath shape;
    if (radio) {
        shape.addEllipse(rect.adjusted(border / 2, border / 2, -border / 2, -border / 2));
    } else {
        shape.addRect(rect.adjusted(border / 2, border / 2, -border / 2, -border / 2));
    }
    painter->setPen(QPen(borderColor, border));
    painter->setBrush(Qt::NoBrush);
    painter->drawPath(shape);

    const QRectF inner = rect.adjusted(border, border, -border, -border);
    QLinearGradient fill(inner.topLeft(), inner.bottomRight());
    fill.setColorAt(0, top);
    fill.setColorAt(1, bottom);
    if (radio) {
        QPainterPath circle;
        circle.addEllipse(inner);
        painter->fillPath(circle, fill);
    } else {
        painter->fillRect(inner, fill);
    }

    // Inner bevel: light top/left, shadow bottom/right.
    painter->setPen(QPen(QColor(QStringLiteral("#ffffff")), border));
    if (radio) {
        QPainterPath highlight;
        highlight.addEllipse(inner.adjusted(border, border, -border, -border));
        painter->drawPath(highlight);
    } else {
        painter->drawLine(inner.topLeft() + QPointF(border / 2, border / 2),
                          inner.topRight() + QPointF(-border / 2, border / 2));
        painter->drawLine(inner.topLeft() + QPointF(border / 2, border / 2),
                          inner.bottomLeft() + QPointF(border / 2, -border / 2));
    }

    if (hot) {
        painter->setPen(QPen(t.hotInner, border));
        painter->setBrush(Qt::NoBrush);
        if (radio) {
            QPainterPath ring;
            ring.addEllipse(inner.adjusted(border, border, -border, -border));
            painter->drawPath(ring);
        } else {
            painter->drawRect(inner.adjusted(border / 2, border / 2, -border / 2, -border / 2));
        }
    }

    if (on || mixed) {
        const QColor mark = enabled ? t.mark : t.markDisabled;
        if (radio) {
            const qreal dot = qMax<qreal>(3, rect.width() * 0.38);
            QRectF dotRect(0, 0, dot, dot);
            dotRect.moveCenter(rect.center());
            painter->setPen(Qt::NoPen);
            painter->setBrush(mark);
            painter->drawEllipse(dotRect);
        } else if (mixed) {
            const qreal side = qMax<qreal>(3, rect.width() * 0.54);
            QRectF box(0, 0, side, side);
            box.moveCenter(rect.center());
            painter->fillRect(box, mark);
        } else {
            QPainterPath check;
            check.moveTo(rect.left() + rect.width() * 0.22, rect.top() + rect.height() * 0.52);
            check.lineTo(rect.left() + rect.width() * 0.42, rect.top() + rect.height() * 0.72);
            check.lineTo(rect.left() + rect.width() * 0.80, rect.top() + rect.height() * 0.30);
            painter->setRenderHint(QPainter::Antialiasing, dpr > 1.0);
            painter->setPen(QPen(mark, thinLine(2, dpr), Qt::SolidLine, Qt::SquareCap, Qt::MiterJoin));
            painter->setBrush(Qt::NoBrush);
            painter->drawPath(check);
        }
    }

    painter->restore();
}

void ProxyStyle::drawField(const QRectF &rect, bool enabled, bool focus, QPainter *painter) const
{
    const FieldTokens &t = m_tokens.field;
    const qreal dpr = painter->device()->devicePixelRatioF();
    const qreal border = thinLine(1, dpr);
    painter->save();
    painter->fillRect(rect, enabled ? t.background : t.backgroundDisabled);
    painter->setPen(QPen(!enabled ? t.borderDisabled : (focus ? m_tokens.button.borderColor : t.border), border));
    painter->setBrush(Qt::NoBrush);
    painter->drawRect(rect.adjusted(border / 2, border / 2, -border / 2, -border / 2));
    painter->setPen(QPen(t.innerShadow, border));
    painter->drawLine(rect.topLeft() + QPointF(border, border),
                      rect.topRight() + QPointF(-border, border));
    painter->drawLine(rect.topLeft() + QPointF(border, border),
                      rect.bottomLeft() + QPointF(border, -border));
    painter->restore();
}

void ProxyStyle::drawToolButton(const QStyleOption *option, QPainter *painter) const
{
    const bool enabled = option->state & State_Enabled;
    const bool hover = enabled && (option->state & State_MouseOver);
    const bool down = option->state & State_Sunken;
    const bool checked = option->state & State_On;
    if (!enabled || (!hover && !down && !checked)) {
        return;
    }

    const qreal dpr = painter->device()->devicePixelRatioF();
    const QRectF rect = snapped(option->rect, dpr).adjusted(1, 1, -1, -1);
    const qreal border = thinLine(1, dpr);
    const ButtonTokens &t = m_tokens.button;

    QColor top = t.top;
    QColor bottom = t.middle;
    QColor borderColor(QStringLiteral("#b6c9f7"));
    if (down) {
        top = t.pressedTop;
        bottom = t.pressedMiddle;
    } else if (checked) {
        top = t.top;
        bottom = t.middle;
        borderColor = QColor(QStringLiteral("#316ac5"));
    }

    painter->save();
    painter->setRenderHint(QPainter::Antialiasing, true);
    QLinearGradient gradient(rect.topLeft(), rect.bottomLeft());
    gradient.setColorAt(0, top);
    gradient.setColorAt(1, bottom);
    painter->setPen(QPen(borderColor, border));
    painter->setBrush(gradient);
    painter->drawRoundedRect(rect.adjusted(border / 2, border / 2, -border / 2, -border / 2), 2, 2);
    painter->restore();
}

void ProxyStyle::drawChevron(QPainter *painter, const QPointF &center, Qt::Orientation orientation, bool forward, const QColor &color, qreal dpr, qreal scale) const
{
    const qreal halfWidth = 3.5 * scale;
    const qreal halfHeight = 3.0 * scale;
    const qreal direction = forward ? 1 : -1;

    if (scale >= 1.2) {
        // The scroll-bar arrow is a filled, tapered chevron: wide at the
        // bottom, pointed at the apex, with a triangular hole between the
        // two wings.  A plain stroke looks like a thin "A" at 100 %.
        const qreal w = 4.6 * scale;
        const qreal h = 3.6 * scale;
        const qreal band = 2.4 * scale;
        QPolygonF left;
        QPolygonF right;
        if (orientation == Qt::Vertical) {
            const qreal d = forward ? 1 : -1;
            left << QPointF(center.x(), center.y() + d * h)
                 << QPointF(center.x() - w, center.y() - d * h)
                 << QPointF(center.x() - w + band, center.y() - d * h)
                 << QPointF(center.x() - 0.8, center.y() + d * (h - band));
            right << QPointF(center.x(), center.y() + d * h)
                  << QPointF(center.x() + w, center.y() - d * h)
                  << QPointF(center.x() + w - band, center.y() - d * h)
                  << QPointF(center.x() + 0.8, center.y() + d * (h - band));
        } else {
            const qreal d = forward ? 1 : -1;
            left << QPointF(center.x() + d * h, center.y())
                 << QPointF(center.x() - d * h, center.y() - w)
                 << QPointF(center.x() - d * h, center.y() - w + band)
                 << QPointF(center.x() + d * (h - band), center.y() - 0.8);
            right << QPointF(center.x() + d * h, center.y())
                  << QPointF(center.x() - d * h, center.y() + w)
                  << QPointF(center.x() - d * h, center.y() + w - band)
                  << QPointF(center.x() + d * (h - band), center.y() + 0.8);
        }
        painter->save();
        painter->setRenderHint(QPainter::Antialiasing, dpr > 1.0);
        painter->setPen(Qt::NoPen);
        painter->setBrush(color);
        painter->drawPolygon(left);
        painter->drawPolygon(right);
        painter->restore();
        return;
    }

    QPainterPath path;
    if (orientation == Qt::Vertical) {
        path.moveTo(center.x() - halfWidth, center.y() - direction * halfHeight);
        path.lineTo(center.x(), center.y() + direction * halfHeight);
        path.lineTo(center.x() + halfWidth, center.y() - direction * halfHeight);
    } else {
        path.moveTo(center.x() - direction * halfHeight, center.y() - halfWidth);
        path.lineTo(center.x() + direction * halfHeight, center.y());
        path.lineTo(center.x() - direction * halfHeight, center.y() + halfWidth);
    }
    painter->save();
    painter->setRenderHint(QPainter::Antialiasing, dpr > 1.0);
    painter->setPen(QPen(color, thinLine(scale < 0.9 ? 1 : 2, dpr), Qt::SolidLine, Qt::SquareCap, Qt::MiterJoin));
    painter->setBrush(Qt::NoBrush);
    painter->drawPath(path);
    painter->restore();
}

void ProxyStyle::drawCombo(const QStyleOptionComboBox *combo, QPainter *painter) const
{
    const qreal dpr = painter->device()->devicePixelRatioF();
    const QRectF rect = snapped(combo->rect, dpr);
    const qreal border = thinLine(1, dpr);
    const qreal arrowWidth = 15;
    const bool enabled = combo->state & State_Enabled;

    if (combo->frame) {
        drawField(rect, enabled, combo->state & State_HasFocus, painter);
    }

    const QRectF arrow(rect.right() - arrowWidth + 1, rect.top(), arrowWidth, rect.height());
    painter->save();
    painter->fillRect(arrow, m_tokens.scrollbar.thumbBorder);
    QLinearGradient gradient(arrow.topLeft(), arrow.bottomLeft());
    gradient.setColorAt(0, enabled ? m_tokens.scrollbar.thumbNear : m_tokens.scrollbar.thumbDisabledNear);
    gradient.setColorAt(1, enabled ? m_tokens.scrollbar.thumbFar : m_tokens.scrollbar.thumbDisabledFar);
    painter->fillRect(arrow.adjusted(border, border, -border, -border), gradient);
    painter->restore();

    // The Luna combo arrow is a thick V: two 7-pixel wings meeting at the
    // bottom, with a gap at the top centre.
    const QPointF c = arrow.center();
    QPainterPath shape;
    shape.moveTo(c + QPointF(-3.5, -2.5));
    shape.lineTo(c + QPointF(0, 1.5));
    shape.lineTo(c + QPointF(3.5, -2.5));
    painter->save();
    painter->setRenderHint(QPainter::Antialiasing, dpr > 1.0);
    painter->setPen(QPen(enabled ? m_tokens.scrollbar.arrowGlyph : m_tokens.scrollbar.arrowGlyphDisabled,
                        2.2, Qt::SolidLine, Qt::SquareCap, Qt::MiterJoin));
    painter->setBrush(Qt::NoBrush);
    painter->drawPath(shape);
    painter->restore();
}

void ProxyStyle::drawSpin(const QStyleOptionSpinBox *spin, QPainter *painter) const
{
    const qreal dpr = painter->device()->devicePixelRatioF();
    const QRectF rect = snapped(spin->rect, dpr);
    const qreal border = thinLine(1, dpr);
    const qreal buttonWidth = 15;
    const bool enabled = spin->state & State_Enabled;

    if (spin->frame) {
        drawField(rect, enabled, spin->state & State_HasFocus, painter);
    }

    const QRectF buttons(rect.right() - buttonWidth + 1, rect.top(), buttonWidth, rect.height());
    const QRectF up(buttons.left(), buttons.top(), buttons.width(), buttons.height() / 2);
    const QRectF down(buttons.left(), up.bottom(), buttons.width(), up.height());

    for (const QRectF &button : {up, down}) {
        painter->save();
        painter->fillRect(button, m_tokens.scrollbar.thumbBorder);
        QLinearGradient gradient(button.topLeft(), button.bottomLeft());
        gradient.setColorAt(0, enabled ? m_tokens.scrollbar.thumbNear : m_tokens.scrollbar.thumbDisabledNear);
        gradient.setColorAt(1, enabled ? m_tokens.scrollbar.thumbFar : m_tokens.scrollbar.thumbDisabledFar);
        painter->fillRect(button.adjusted(border, border, -border, -border), gradient);
        painter->restore();
    }
    drawChevron(painter, up.center(), Qt::Vertical, false,
                enabled ? m_tokens.scrollbar.arrowGlyph : m_tokens.scrollbar.arrowGlyphDisabled, dpr, 0.86);
    drawChevron(painter, down.center(), Qt::Vertical, true,
                enabled ? m_tokens.scrollbar.arrowGlyph : m_tokens.scrollbar.arrowGlyphDisabled, dpr, 0.86);
}

void ProxyStyle::drawTab(const QStyleOptionTab *tab, QPainter *painter) const
{
    const qreal dpr = painter->device()->devicePixelRatioF();
    const QRectF rect = snapped(tab->rect, dpr);
    const bool selected = tab->state & State_Selected;
    const bool enabled = tab->state & State_Enabled;
    const qreal border = thinLine(1, dpr);
    const qreal radius = 3;

    QPainterPath shape;
    shape.moveTo(rect.left(), rect.bottom());
    shape.lineTo(rect.left(), rect.top() + radius);
    shape.quadTo(rect.left(), rect.top(), rect.left() + radius, rect.top());
    shape.lineTo(rect.right() - radius, rect.top());
    shape.quadTo(rect.right(), rect.top(), rect.right(), rect.top() + radius);
    shape.lineTo(rect.right(), rect.bottom());

    painter->save();
    painter->setRenderHint(QPainter::Antialiasing, true);
    QLinearGradient gradient(rect.topLeft(), rect.bottomLeft());
    if (selected) {
        gradient.setColorAt(0, QColor(QStringLiteral("#ffffff")));
        gradient.setColorAt(1, QColor(QStringLiteral("#ffffff")));
    } else {
        gradient.setColorAt(0, QColor(QStringLiteral("#fbfbf8")));
        gradient.setColorAt(1, QColor(QStringLiteral("#ecebe4")));
    }
    painter->fillPath(shape, gradient);
    painter->setPen(QPen(selected ? QColor(QStringLiteral("#919b9c")) : QColor(QStringLiteral("#91a7b4")), border));
    painter->setBrush(Qt::NoBrush);
    painter->drawPath(shape);
    painter->setPen(QPen(enabled ? QColor(QStringLiteral("#fdd889")) : m_tokens.button.borderDisabled, thinLine(2, dpr)));
    painter->drawLine(rect.left() + 2, rect.top() + border, rect.right() - 2, rect.top() + border);
    if (selected) {
        painter->setPen(QPen(QColor(QStringLiteral("#ffffff")), border));
        painter->drawLine(rect.left() + border, rect.bottom() - border / 2, rect.right() - border, rect.bottom() - border / 2);
    }
    painter->restore();
}

void ProxyStyle::drawHeader(const QStyleOptionHeader *header, QPainter *painter) const
{
    const qreal dpr = painter->device()->devicePixelRatioF();
    const QRectF rect = snapped(header->rect, dpr);
    const bool enabled = header->state & State_Enabled;
    const bool down = header->state & State_Sunken;
    const bool hot = enabled && (header->state & State_MouseOver);
    const qreal border = thinLine(1, dpr);

    QColor top(QStringLiteral("#faf8f3"));
    QColor bottom(QStringLiteral("#ece9d8"));
    if (down) {
        top = bottom = QColor(QStringLiteral("#e5e5de"));
    } else if (hot) {
        top = QColor(QStringLiteral("#ffffff"));
        bottom = QColor(QStringLiteral("#ffffff"));
    }
    if (!enabled) {
        top = bottom = QColor(QStringLiteral("#f5f4ea"));
    }

    painter->save();
    QLinearGradient gradient(rect.topLeft(), rect.bottomLeft());
    gradient.setColorAt(0, top);
    gradient.setColorAt(1, bottom);
    painter->fillRect(rect, gradient);
    painter->setPen(QPen(QColor(QStringLiteral("#d5d2c5")), border));
    painter->drawLine(rect.bottomLeft(), rect.bottomRight());
    painter->drawLine(rect.topRight(), rect.bottomRight());
    if (hot) {
        painter->setPen(QPen(QColor(QStringLiteral("#fdd889")), thinLine(2, dpr)));
        painter->drawLine(rect.bottomLeft() + QPointF(0, -border), rect.bottomRight() + QPointF(0, -border));
    }
    painter->restore();
}

void ProxyStyle::sliderRects(const QStyleOptionSlider *slider, QRect *groove, QRect *handle) const
{
    const QRect r = slider->rect;
    const bool horizontal = slider->orientation == Qt::Horizontal;
    const int handleLength = 11;
    const int handleThickness = 21;
    const int span = slider->maximum - slider->minimum;
    const qreal fraction = span > 0 ? qBound<qreal>(0, qreal(slider->sliderPosition - slider->minimum) / span, 1) : 0;

    if (horizontal) {
        *groove = QRect(r.left() + handleLength / 2, r.center().y() - 2, r.width() - handleLength, 4);
        const int x = groove->left() + qRound((groove->width() - handleLength) * fraction);
        *handle = QRect(x, r.center().y() - handleThickness / 2, handleLength, handleThickness);
    } else {
        *groove = QRect(r.center().x() - 2, r.top() + handleLength / 2, 4, r.height() - handleLength);
        const qreal position = slider->upsideDown ? fraction : 1 - fraction;
        const int y = groove->top() + qRound((groove->height() - handleLength) * position);
        *handle = QRect(r.center().x() - handleThickness / 2, y, handleThickness, handleLength);
    }
}

void ProxyStyle::drawSlider(const QStyleOptionSlider *slider, QPainter *painter) const
{
    const qreal dpr = painter->device()->devicePixelRatioF();
    QRect grooveRect;
    QRect handleRect;
    sliderRects(slider, &grooveRect, &handleRect);
    const QRectF groove = snapped(grooveRect, dpr);
    const QRectF handle = snapped(handleRect, dpr);
    const bool enabled = slider->state & State_Enabled;
    const bool pressed = slider->state & State_Sunken;
    const bool hot = enabled && (slider->state & State_MouseOver);
    const qreal border = thinLine(1, dpr);

    painter->save();
    painter->fillRect(groove, QColor(QStringLiteral("#f2f1e9")));
    painter->setPen(QPen(QColor(QStringLiteral("#9d9c99")), border));
    painter->drawRect(groove.adjusted(border / 2, border / 2, -border / 2, -border / 2));

    painter->setRenderHint(QPainter::Antialiasing, true);
    QLinearGradient gradient(handle.topLeft(), handle.bottomLeft());
    gradient.setColorAt(0, enabled ? QColor(QStringLiteral("#ffffff")) : QColor(QStringLiteral("#f5f4ea")));
    gradient.setColorAt(1, enabled ? QColor(QStringLiteral("#ecebe5")) : QColor(QStringLiteral("#f5f4ea")));
    painter->setPen(QPen(enabled ? QColor(QStringLiteral("#b5c4cd")) : QColor(QStringLiteral("#c9c7ba")), border));
    painter->setBrush(gradient);
    painter->drawRoundedRect(handle.adjusted(border / 2, border / 2, -border / 2, -border / 2), 2, 2);

    const QColor accent = !enabled ? QColor(QStringLiteral("#c9c7ba"))
        : pressed               ? QColor(QStringLiteral("#2a8f2a"))
        : hot                   ? QColor(QStringLiteral("#f5a623"))
                                : QColor(QStringLiteral("#47c446"));
    painter->setPen(Qt::NoPen);
    painter->setBrush(accent);
    painter->fillRect(QRectF(handle.left() + 2, handle.top() + 2, handle.width() - 4, 2), accent);
    painter->fillRect(QRectF(handle.left() + 2, handle.bottom() - 4, handle.width() - 4, 2), accent);
    painter->restore();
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

    if (m_ours && element == CE_MenuItem) {
        if (const auto *item = qstyleoption_cast<const QStyleOptionMenuItem *>(option)) {
            if (item->menuItemType == QStyleOptionMenuItem::Separator) {
                painter->setPen(QPen(QColor(QStringLiteral("#d5d2c5"))));
                painter->drawLine(item->rect.left() + 4, item->rect.center().y(),
                                  item->rect.right() - 4, item->rect.center().y());
                return;
            }
            const bool selected = item->state & State_Selected;
            if (selected) {
                painter->fillRect(item->rect, QColor(QStringLiteral("#316ac5")));
            }
            const QColor textColor = selected ? QColor(Qt::white) : QColor(Qt::black);
            painter->setPen(textColor);
            painter->setFont(item->font);
            int x = item->rect.left() + 4;
            if (item->menuHasCheckableItems) {
                const int checkWidth = 14;
                if (item->checked) {
                    QPainterPath check;
                    const QPointF c(x + 2, item->rect.center().y());
                    check.moveTo(c + QPointF(0, 0));
                    check.lineTo(c + QPointF(2, 2));
                    check.lineTo(c + QPointF(6, -3));
                    painter->setPen(QPen(textColor, thinLine(1.5, painter->device()->devicePixelRatioF())));
                    painter->drawPath(check);
                    painter->setPen(textColor);
                }
                x += checkWidth;
            }
            if (!item->icon.isNull()) {
                const QRect iconRect(x, item->rect.center().y() - 7, 14, 14);
                item->icon.paint(painter, iconRect);
                x += qMax(14, item->maxIconWidth) + 4;
            }
            const QRect textRect(x, item->rect.top(), item->rect.right() - x - 4, item->rect.height());
            painter->drawText(textRect, Qt::AlignVCenter | Qt::AlignLeft, item->text);
            if (item->menuItemType == QStyleOptionMenuItem::SubMenu) {
                painter->setPen(textColor);
                painter->drawText(item->rect.adjusted(0, 0, -6, 0), Qt::AlignVCenter | Qt::AlignRight, u"▶"_s);
            }
            return;
        }
    }

    if (m_ours && element == CE_MenuBarItem) {
        if (const auto *item = qstyleoption_cast<const QStyleOptionMenuItem *>(option)) {
            const bool selected = item->state & (State_Selected | State_Sunken);
            if (selected) {
                painter->fillRect(item->rect, QColor(QStringLiteral("#316ac5")));
            }
            painter->setPen(selected ? QColor(Qt::white) : QColor(Qt::black));
            painter->drawText(item->rect, Qt::AlignCenter, item->text);
            return;
        }
    }

    if (m_ours && element == CE_HeaderSection) {
        if (const auto *header = qstyleoption_cast<const QStyleOptionHeader *>(option)) {
            drawHeader(header, painter);
            return;
        }
    }

    if (m_ours && element == CE_TabBarTabShape) {
        if (const auto *tab = qstyleoption_cast<const QStyleOptionTab *>(option)) {
            drawTab(tab, painter);
            return;
        }
    }

    if (m_ours && element == CE_ProgressBarGroove) {
        const qreal dpr = painter->device()->devicePixelRatioF();
        const QRectF rect = snapped(option->rect, dpr);
        const qreal border = thinLine(1, dpr);
        // The Luna track is a 9x19 nine-slice: dark edge, grey bevel,
        // light ring and a white centre.
        painter->fillRect(rect, QColor(QStringLiteral("#686868")));
        const QRectF grey = rect.adjusted(border, border, -border, -border);
        painter->fillRect(grey, QColor(QStringLiteral("#bebebe")));
        const QRectF light = grey.adjusted(border, border, -border, -border);
        painter->fillRect(light, QColor(QStringLiteral("#efefef")));
        painter->fillRect(light.adjusted(border, border, -border, -border), Qt::white);
        return;
    }

    if (m_ours && element == CE_ProgressBarContents) {
        if (const auto *progress = qstyleoption_cast<const QStyleOptionProgressBar *>(option)) {
            const qreal dpr = painter->device()->devicePixelRatioF();
            const QRectF rect = snapped(progress->rect, dpr);
            const int span = progress->maximum - progress->minimum;
            if (span > 0 && progress->progress >= progress->minimum) {
                const qreal fraction = qBound<qreal>(0, qreal(progress->progress - progress->minimum) / span, 1);
                painter->save();
                painter->setClipRect(rect);
                const qreal inset = 3;
                const QRectF area = rect.adjusted(inset, inset, -inset, -inset);
                const qreal chunk = 10;
                const qreal green = 8;
                if (progress->state & State_Horizontal) {
                    const qreal end = area.left() + area.width() * fraction;
                    for (qreal x = area.left(); x < end; x += chunk) {
                        const qreal piece = qMin(green, end - x);
                        if (piece <= 0) {
                            break;
                        }
                        const QRectF block(x, area.top(), piece, area.height());
                        QLinearGradient gradient(block.topLeft(), block.bottomLeft());
                        gradient.setColorAt(0, QColor(QStringLiteral("#abedac")));
                        gradient.setColorAt(0.5, QColor(QStringLiteral("#28d22c")));
                        gradient.setColorAt(1, QColor(QStringLiteral("#8fe890")));
                        painter->fillRect(block, gradient);
                        const qreal separator = qMin(chunk - green, end - x - green);
                        if (separator > 0) {
                            painter->fillRect(QRectF(x + green, area.top(), separator, area.height()),
                                              QColor(QStringLiteral("#fcfcfc")));
                        }
                    }
                } else {
                    const qreal end = area.bottom() - area.height() * fraction;
                    for (qreal y = area.bottom(); y > end; y -= chunk) {
                        const qreal piece = qMin(green, y - end);
                        if (piece <= 0) {
                            break;
                        }
                        const QRectF block(area.left(), y - piece, area.width(), piece);
                        QLinearGradient gradient(block.topLeft(), block.topRight());
                        gradient.setColorAt(0, QColor(QStringLiteral("#abedac")));
                        gradient.setColorAt(0.5, QColor(QStringLiteral("#28d22c")));
                        gradient.setColorAt(1, QColor(QStringLiteral("#8fe890")));
                        painter->fillRect(block, gradient);
                        const qreal separator = qMin(chunk - green, y - end - green);
                        if (separator > 0) {
                            painter->fillRect(QRectF(area.left(), y - green - separator, area.width(), separator),
                                              QColor(QStringLiteral("#fcfcfc")));
                        }
                    }
                }
                painter->restore();
            }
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

    // The one-pixel bevel inside the blue frame: light on the top and left,
    // shadow on the bottom and right.
    if (enabled) {
        painter->setPen(QPen(QColor(QStringLiteral("#ffffff")), border));
        painter->drawLine(inner.topLeft() + QPointF(border / 2, border / 2),
                          inner.topRight() + QPointF(-border / 2, border / 2));
        painter->drawLine(inner.topLeft() + QPointF(border / 2, border / 2),
                          inner.bottomLeft() + QPointF(border / 2, -border / 2));
        painter->setPen(QPen(QColor(QStringLiteral("#cfc7ba")), border));
        painter->drawLine(inner.bottomLeft() + QPointF(border / 2, -border / 2),
                          inner.bottomRight() + QPointF(-border / 2, -border / 2));
        painter->drawLine(inner.topRight() + QPointF(-border / 2, border / 2),
                          inner.bottomRight() + QPointF(-border / 2, -border / 2));
    }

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
    if (m_ours && control == CC_ComboBox) {
        if (const auto *combo = qstyleoption_cast<const QStyleOptionComboBox *>(option)) {
            drawCombo(combo, painter);
            return;
        }
    }
    if (m_ours && control == CC_SpinBox) {
        if (const auto *spin = qstyleoption_cast<const QStyleOptionSpinBox *>(option)) {
            drawSpin(spin, painter);
            return;
        }
    }
    if (m_ours && control == CC_Slider) {
        if (const auto *slider = qstyleoption_cast<const QStyleOptionSlider *>(option)) {
            drawSlider(slider, painter);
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
    if (m_ours && control == CC_Slider) {
        if (const auto *slider = qstyleoption_cast<const QStyleOptionSlider *>(option)) {
            QRect groove;
            QRect handle;
            sliderRects(slider, &groove, &handle);
            switch (subControl) {
            case SC_SliderGroove:
                return groove;
            case SC_SliderHandle:
                return handle;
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
    painter->setPen(QPen(t.trackEdge, thinLine(1, dpr)));
    if (vertical) {
        painter->drawLine(groove.topLeft(), groove.bottomLeft());
        painter->drawLine(groove.topRight(), groove.bottomRight());
    } else {
        painter->drawLine(groove.topLeft(), groove.topRight());
        painter->drawLine(groove.bottomLeft(), groove.bottomRight());
    }

    const bool subActive = slider->activeSubControls & SC_ScrollBarSubLine;
    const bool addActive = slider->activeSubControls & SC_ScrollBarAddLine;
    const bool hover = slider->state & State_MouseOver;
    const bool down = slider->state & State_Sunken;
    drawArrowButton(subLine, slider->orientation, false, enabled, hover && subActive, down && subActive, painter);
    drawArrowButton(addLine, slider->orientation, true, enabled, hover && addActive, down && addActive, painter);

    QColor near = t.thumbNear;
    QColor far = t.thumbFar;
    QColor edge = t.thumbEdge;
    QColor border = t.thumbBorder;
    const bool sliderActive = slider->activeSubControls & SC_ScrollBarSlider;
    if (!enabled) {
        near = t.thumbDisabledNear;
        far = t.thumbDisabledFar;
        edge = m_tokens.button.borderDisabled;
        border = m_tokens.button.disabledFace;
    } else if (down && sliderActive) {
        near = t.thumbPressedNear;
        far = t.thumbPressedFar;
    } else if (hover && sliderActive) {
        near = t.thumbHotNear;
        far = t.thumbHotFar;
    }

    const qreal inset = t.thumbInset;
    const qreal borderWidth = thinLine(1, dpr);
    const QRectF outer = thumb.adjusted(inset, inset, -inset, -inset);
    painter->fillRect(outer, border);
    painter->fillRect(QRectF(outer.right() - borderWidth, outer.top(), borderWidth, outer.height()), edge);
    painter->fillRect(QRectF(outer.left(), outer.bottom() - borderWidth, outer.width(), borderWidth), edge);
    const QRectF fill = outer.adjusted(borderWidth, borderWidth, -borderWidth, -borderWidth);

    QLinearGradient thumbGradient;
    if (vertical) {
        thumbGradient = QLinearGradient(fill.left(), 0, fill.right(), 0);
    } else {
        thumbGradient = QLinearGradient(0, fill.top(), 0, fill.bottom());
    }
    thumbGradient.setColorAt(0, near);
    thumbGradient.setColorAt(1, far);
    painter->fillRect(fill, thumbGradient);

    // The Luna gripper: three short lines in the middle of the thumb.
    const qreal length = vertical ? fill.height() : fill.width();
    if (enabled && length >= t.minThumb) {
        const QPointF center = fill.center();
        const qreal line = thinLine(1, dpr);
        painter->setPen(QPen(t.gripperLight, line));
        for (int i = -3; i <= 3; i += 2) {
            if (vertical) {
                painter->drawLine(QPointF(center.x() - 2.5, center.y() + i),
                                  QPointF(center.x() + 2.5, center.y() + i));
            } else {
                painter->drawLine(QPointF(center.x() + i, center.y() - 2.5),
                                  QPointF(center.x() + i, center.y() + 2.5));
            }
        }
        painter->setPen(QPen(t.gripperDark, line));
        for (int i = -2; i <= 2; i += 2) {
            if (vertical) {
                painter->drawLine(QPointF(center.x() - 2.5, center.y() + i),
                                  QPointF(center.x() + 2.5, center.y() + i));
            } else {
                painter->drawLine(QPointF(center.x() + i, center.y() - 2.5),
                                  QPointF(center.x() + i, center.y() + 2.5));
            }
        }
    }

    painter->restore();
}

void ProxyStyle::drawArrowButton(const QRectF &rect, Qt::Orientation orientation, bool forward, bool enabled, bool hot, bool pressed, QPainter *painter) const
{
    const ScrollBarTokens &t = m_tokens.scrollbar;
    const qreal dpr = painter->device()->devicePixelRatioF();
    const qreal border = thinLine(1, dpr);
    const QRectF button = rect;
    if (button.width() <= 2 || button.height() <= 2) {
        return;
    }

    QColor near = t.thumbNear;
    QColor far = t.thumbFar;
    if (!enabled) {
        near = t.thumbDisabledNear;
        far = t.thumbDisabledFar;
    } else if (pressed) {
        near = t.thumbPressedNear;
        far = t.thumbPressedFar;
    } else if (hot) {
        near = t.thumbHotNear;
        far = t.thumbHotFar;
    }

    painter->save();
    painter->setRenderHint(QPainter::Antialiasing, true);
    painter->fillRect(button, t.thumbBorder);
    painter->setPen(QPen(enabled ? t.arrowButtonEdge : m_tokens.button.borderDisabled, border));
    painter->drawLine(button.bottomLeft() + QPointF(0, -border / 2), button.bottomRight() + QPointF(0, -border / 2));
    painter->drawLine(button.topRight() + QPointF(-border / 2, 0), button.bottomRight() + QPointF(-border / 2, 0));

    const QRectF fill = button.adjusted(border, border, -border, -border);
    QLinearGradient gradient(fill.topLeft(), fill.bottomLeft());
    gradient.setColorAt(0, near);
    gradient.setColorAt(1, far);
    painter->fillRect(fill, gradient);

    const QPointF center = button.center();
    const QColor glyph = enabled ? t.arrowGlyph : t.arrowGlyphDisabled;
    painter->restore();
    drawChevron(painter, center, orientation, forward, glyph, dpr, 1.25);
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
        case PM_ButtonShiftHorizontal:
        case PM_ButtonShiftVertical:
            return 1;
        case PM_IndicatorWidth:
        case PM_IndicatorHeight:
        case PM_ExclusiveIndicatorWidth:
        case PM_ExclusiveIndicatorHeight:
            return m_tokens.indicator.size;
        case PM_CheckBoxLabelSpacing:
        case PM_RadioButtonLabelSpacing:
            return m_tokens.indicator.spacing;
        case PM_SliderThickness:
        case PM_SliderControlThickness:
            return 21;
        case PM_SliderLength:
            return 11;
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
    if (m_ours && type == CT_Slider) {
        QSize s = QProxyStyle::sizeFromContents(type, option, size, widget);
        if (const auto *slider = qstyleoption_cast<const QStyleOptionSlider *>(option)) {
            if (slider->orientation == Qt::Horizontal) {
                s.setHeight(21);
            } else {
                s.setWidth(21);
            }
        }
        return s;
    }
    return QProxyStyle::sizeFromContents(type, option, size, widget);
}

} // namespace Aeroshell
