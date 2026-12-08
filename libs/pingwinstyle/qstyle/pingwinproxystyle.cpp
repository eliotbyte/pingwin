#include <QApplication>
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "pingwinproxystyle.h"

#include "mnemonics.h"

#include <QFontMetrics>
#include <QIcon>
#include <QLinearGradient>
#include <QPainter>
#include <QPainterPath>
#include <QPolygonF>
#include <QStyleOptionButton>
#include <QStyleOptionMenuItem>
#include <QStyleOptionSlider>

#include <cmath>

using namespace Qt::StringLiterals;

namespace Pingwin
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

// a blended towards b by amount (0 = a, 1 = b).
QColor mix(const QColor &a, const QColor &b, qreal amount)
{
    return QColor::fromRgbF(a.redF() + (b.redF() - a.redF()) * amount,
                            a.greenF() + (b.greenF() - a.greenF()) * amount,
                            a.blueF() + (b.blueF() - a.blueF()) * amount);
}

StyleInfo currentInfo()
{
    const QString forced = qEnvironmentVariable("PINGWIN_STYLE");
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
    , m_ours(m_tokens.loaded)
    , m_mnemonics(new Mnemonics(this))
{
}

namespace
{
bool needsOwnPalette(const StyleInfo &info)
{
    return info.isDark() || info.family == u"10"_s || info.family == u"11"_s;
}

// 10's and 11's dark application palette comes from their dark tokens, as
// their light one comes from the light tokens. XP's and 7's dark colours are
// values measured by hand in T18/T19 and stay as they are.
void setTokenDarkPalette(QPalette &palette, const StyleTokens &tokens)
{
    palette.setColor(QPalette::Window, tokens.chrome.statusBackground);
    palette.setColor(QPalette::WindowText, tokens.chrome.menuText);
    palette.setColor(QPalette::Base, tokens.field.background);
    palette.setColor(QPalette::AlternateBase, tokens.field.backgroundDisabled);
    palette.setColor(QPalette::Text, tokens.field.text);
    palette.setColor(QPalette::Button, tokens.button.face);
    palette.setColor(QPalette::ButtonText, tokens.button.text);
    palette.setColor(QPalette::Highlight, tokens.button.defaultAccent);
    palette.setColor(QPalette::HighlightedText, QColor(Qt::white));
    palette.setColor(QPalette::ToolTipBase, tokens.chrome.menuBackground);
    palette.setColor(QPalette::ToolTipText, tokens.chrome.menuText);
    palette.setColor(QPalette::Disabled, QPalette::WindowText, tokens.button.textDisabled);
    palette.setColor(QPalette::Disabled, QPalette::Text, tokens.field.textDisabled);
    palette.setColor(QPalette::Disabled, QPalette::ButtonText, tokens.button.textDisabled);
}
} // namespace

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
        const bool dark = m_info.isDark();
        const ChromeTokens &c = m_tokens.chrome;
        painter->fillRect(option->rect, dark ? QColor(QStringLiteral("#2b2b30")) : c.menuBackground);
        if (element == PE_PanelMenu) {
            painter->setPen(QPen(dark ? QColor(QStringLiteral("#4a4a50")) : c.menuBorder));
            painter->drawRect(option->rect.adjusted(0, 0, -1, -1));
        } else {
            painter->setPen(QPen(dark ? QColor(QStringLiteral("#4a4a50")) : c.menuBorder));
            painter->drawLine(option->rect.bottomLeft(), option->rect.bottomRight());
        }
        return;
    }
    if (m_ours && element == PE_FrameGroupBox) {
        painter->setPen(QPen(m_info.isDark() ? QColor(QStringLiteral("#4a4a50")) : QColor(QStringLiteral("#d0d0bf"))));
        painter->drawRect(option->rect.adjusted(0, 0, -1, -1));
        return;
    }
    if (m_ours && element == PE_FrameTabWidget) {
        painter->setPen(QPen(m_info.isDark() ? QColor(QStringLiteral("#6f8fbc")) : QColor(QStringLiteral("#919b9c"))));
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
        const bool dark = m_info.isDark();
        const ChromeTokens &c = m_tokens.chrome;
        painter->fillRect(option->rect, dark ? QColor(QStringLiteral("#2b2b30")) : c.statusBackground);
        painter->setPen(QPen(dark ? QColor(QStringLiteral("#4a4a50")) : c.statusBorder));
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
    const ChromeTokens &c = m_tokens.chrome;

    QColor top = m_info.isDark() ? t.top : c.toolHotTop;
    QColor bottom = m_info.isDark() ? t.middle : c.toolHotBottom;
    QColor borderColor = c.toolBorder;
    if (down) {
        top = m_info.isDark() ? t.pressedTop : c.toolPressedTop;
        bottom = m_info.isDark() ? t.pressedMiddle : c.toolPressedBottom;
    } else if (checked) {
        top = m_info.isDark() ? t.top : c.tabSelected;
        bottom = m_info.isDark() ? t.middle : c.tabSelected;
        borderColor = c.toolCheckedBorder;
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

void ProxyStyle::drawChevron(QPainter *painter, const QPointF &center, Qt::Orientation orientation, bool forward, const QColor &color, bool small) const
{
    // Luna arrow glyphs, drawn cell by cell in logical pixels so they are
    // exact at 100 % and scale as whole cells.  Each mask points up; it is
    // flipped or transposed for the other directions.
    //
    // Scroll bar (SCROLLARROWGLYPHS): a 9x6 chevron of uniform thickness in a
    // 9x9 frame centred on the button, set off-centre in it: up at row 1,
    // down at row 2, left at column 0, right at column 2.
    static const char *const large[] = {
        "....#....",
        "...###...",
        "..#####..",
        ".###.###.",
        "###...###",
        ".#.....#.",
    };
    // Spin box (SPINUPGLYPH / SPINDOWNGLYPH): a 7x4 arrow in a 7x6 frame,
    // up at row 2 and down at row 1.
    static const char *const compact[] = {
        "...#...",
        "..###..",
        ".#####.",
        "###.###",
    };
    const char *const *mask = small ? compact : large;
    const int maskWidth = small ? 7 : 9;
    const int maskHeight = small ? 4 : 6;
    const int frameLength = small ? 6 : 9;
    const bool vertical = orientation == Qt::Vertical;
    const int frameWidth = vertical ? maskWidth : frameLength;
    const int frameHeight = vertical ? frameLength : maskWidth;
    const qreal left = std::floor(center.x() - frameWidth / 2.0);
    const qreal top = std::floor(center.y() - frameHeight / 2.0);
    const int frameShift = small ? (forward ? 1 : 2)
                                 : (vertical ? (forward ? 2 : 1) : (forward ? 2 : 0));

    QPainterPath glyph;
    glyph.setFillRule(Qt::WindingFill);
    for (int y = 0; y < maskHeight; ++y) {
        for (int x = 0; x < maskWidth; ++x) {
            if (mask[y][x] != '#') {
                continue;
            }
            const int along = (forward ? maskHeight - 1 - y : y) + frameShift;
            const int cx = vertical ? x : along;
            const int cy = vertical ? along : x;
            glyph.addRect(QRectF(left + cx, top + cy, 1, 1));
        }
    }
    painter->save();
    painter->setRenderHint(QPainter::Antialiasing, false);
    painter->setPen(Qt::NoPen);
    painter->setBrush(color);
    painter->drawPath(glyph.simplified());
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
    const qreal buttonWidth = 15;
    const bool enabled = spin->state & State_Enabled;

    if (spin->frame) {
        drawField(rect, enabled, spin->state & State_HasFocus, painter);
    }

    // The buttons sit inside the field border, as the up-down control does in XP.
    const QRectF inner = spin->frame ? rect.adjusted(1, 1, -1, -1) : rect;
    const QRectF buttons(inner.right() - buttonWidth, inner.top(), buttonWidth, inner.height());
    const qreal half = std::floor(buttons.height() / 2);
    const QRectF up(buttons.left(), buttons.top(), buttons.width(), half);
    const QRectF down(buttons.left(), up.bottom(), buttons.width(), buttons.height() - half);

    // Luna draws the two spin buttons as one face: a white frame round a
    // bevelled gradient across the button, rounded only at the outer ends,
    // with no line between up and down.  Each half takes its own state.
    const ScrollBarTokens &t = m_tokens.scrollbar;
    const bool sunken = spin->state & State_Sunken;
    const bool hover = spin->state & State_MouseOver;
    const auto faceColors = [&](SubControl control, QColor *near, QColor *far) {
        const bool active = spin->activeSubControls & control;
        if (!enabled) {
            *near = t.thumbDisabledNear;
            *far = t.thumbDisabledFar;
        } else if (active && sunken) {
            *near = t.thumbPressedNear;
            *far = t.thumbPressedFar;
        } else if (active && hover) {
            *near = t.thumbHotNear;
            *far = t.thumbHotFar;
        } else {
            *near = t.thumbNear;
            *far = t.thumbFar;
        }
    };

    painter->save();
    painter->setRenderHint(QPainter::Antialiasing, false);
    painter->fillRect(buttons, t.thumbBorder);
    const QColor edge = enabled ? t.edgeSide : t.edgeSideDisabled;
    for (const auto &[part, control] : {std::pair{up, SC_SpinBoxUp}, std::pair{down, SC_SpinBoxDown}}) {
        const QRectF face(part.left() + 1, part.top() + (control == SC_SpinBoxUp ? 1 : 0),
                          part.width() - 2, part.height() - 1);
        QColor near;
        QColor far;
        faceColors(control, &near, &far);
        QLinearGradient gradient(face.left(), 0, face.right(), 0);
        gradient.setColorAt(0, near);
        gradient.setColorAt(1, far);
        painter->fillRect(face, gradient);
    }
    // Bevel: the outer ring of the face, the left and top more than the
    // right and bottom; the four corners lean to white, which rounds them.
    const QRectF face = buttons.adjusted(1, 1, -1, -1);
    QColor strong = edge;
    strong.setAlphaF(0.25);
    QColor weak = edge;
    weak.setAlphaF(0.12);
    painter->fillRect(QRectF(face.left(), face.top(), face.width(), 1), strong);
    painter->fillRect(QRectF(face.left(), face.top() + 1, 1, face.height() - 1), strong);
    painter->fillRect(QRectF(face.left() + 1, face.bottom() - 1, face.width() - 1, 1), weak);
    painter->fillRect(QRectF(face.right() - 1, face.top() + 1, 1, face.height() - 2), weak);
    QColor soft = t.thumbBorder;
    soft.setAlphaF(0.5);
    for (const QPointF &corner : {face.topLeft(), QPointF(face.right() - 1, face.top()),
                                  QPointF(face.left(), face.bottom() - 1), QPointF(face.right() - 1, face.bottom() - 1)}) {
        painter->fillRect(QRectF(corner, QSizeF(1, 1)), soft);
    }
    painter->restore();

    const QColor glyph = enabled ? t.arrowGlyph : t.arrowGlyphDisabled;
    drawChevron(painter, up.center(), Qt::Vertical, false, glyph, true);
    drawChevron(painter, down.center(), Qt::Vertical, true, glyph, true);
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
    const bool dark = m_info.isDark();
    const ChromeTokens &c = m_tokens.chrome;
    if (selected) {
        gradient.setColorAt(0, dark ? QColor(QStringLiteral("#3a3d45")) : c.tabSelected);
        gradient.setColorAt(1, dark ? QColor(QStringLiteral("#3a3d45")) : c.tabSelected);
    } else {
        gradient.setColorAt(0, dark ? QColor(QStringLiteral("#4a4d55")) : c.tabTop);
        gradient.setColorAt(1, dark ? QColor(QStringLiteral("#33363d")) : c.tabBottom);
    }
    painter->fillPath(shape, gradient);
    painter->setPen(QPen(selected ? (dark ? QColor(QStringLiteral("#6f8fbc")) : c.tabSelectedBorder)
                                  : (dark ? QColor(QStringLiteral("#5a5a60")) : c.tabBorder), border));
    painter->setBrush(Qt::NoBrush);
    painter->drawPath(shape);
    painter->setPen(QPen(enabled ? c.tabTopLine : m_tokens.button.borderDisabled, thinLine(2, dpr)));
    painter->drawLine(rect.left() + 2, rect.top() + border, rect.right() - 2, rect.top() + border);
    if (selected) {
        painter->setPen(QPen(dark ? QColor(QStringLiteral("#3a3d45")) : QColor(QStringLiteral("#ffffff")), border));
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

    const bool dark = m_info.isDark();
    const ChromeTokens &c = m_tokens.chrome;
    QColor top(dark ? QStringLiteral("#4a4d55") : c.headerTop);
    QColor bottom(dark ? QStringLiteral("#33363d") : c.headerBottom);
    if (down) {
        top = bottom = QColor(dark ? QStringLiteral("#2b2e34") : c.headerPressed);
    } else if (hot) {
        top = bottom = QColor(dark ? QStringLiteral("#555a64") : c.headerHot);
    }
    if (!enabled) {
        top = bottom = QColor(dark ? QStringLiteral("#2b2b30") : QColor(QStringLiteral("#f5f4ea")));
    }

    painter->save();
    QLinearGradient gradient(rect.topLeft(), rect.bottomLeft());
    gradient.setColorAt(0, top);
    gradient.setColorAt(1, bottom);
    painter->fillRect(rect, gradient);
    painter->setPen(QPen(dark ? QColor(QStringLiteral("#4a4a50")) : c.headerBorder, border));
    painter->drawLine(rect.bottomLeft(), rect.bottomRight());
    painter->drawLine(rect.topRight(), rect.bottomRight());
    if (hot) {
        painter->setPen(QPen(c.headerTopLine, thinLine(2, dpr)));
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

    // A tab's label in the tab's own text colour, not the application palette:
    // plasma-integration syncs that palette to the Plasma theme, and style 7's
    // panel theme (Seven-Black) is dark — its white text on the tab's light
    // face made the title invisible (T13).
    if (m_ours && element == CE_TabBarTabLabel) {
        if (const auto *tab = qstyleoption_cast<const QStyleOptionTab *>(option)) {
            QStyleOptionTab copy(*tab);
            const bool enabled = tab->state & State_Enabled;
            const QColor text = enabled ? (m_info.isDark() ? QColor(QStringLiteral("#f0efe8")) : QColor(Qt::black))
                                        : QColor(m_info.isDark() ? QStringLiteral("#8d8b82") : QStringLiteral("#6d6d6d"));
            copy.palette.setColor(QPalette::WindowText, text);
            copy.palette.setColor(QPalette::ButtonText, text);
            copy.palette.setColor(QPalette::Text, text);
            QProxyStyle::drawControl(element, &copy, painter, widget);
            return;
        }
    }

    if (m_ours && element == CE_MenuItem) {
        if (const auto *item = qstyleoption_cast<const QStyleOptionMenuItem *>(option)) {
            if (item->menuItemType == QStyleOptionMenuItem::Separator) {
                painter->setPen(QPen(m_info.isDark() ? QColor(QStringLiteral("#4a4a50")) : m_tokens.chrome.menuSeparator));
                painter->drawLine(item->rect.left() + 4, item->rect.center().y(),
                                  item->rect.right() - 4, item->rect.center().y());
                return;
            }
            const bool selected = item->state & State_Selected;
            const bool enabled = item->state & State_Enabled;
            if (selected) {
                painter->fillRect(item->rect, m_info.isDark() ? QColor(QStringLiteral("#316ac5")) : m_tokens.chrome.menuSelected);
            }
            // Windows greys a menu item it cannot use now (a maximized window
            // has no Restore and no Move): the label, the check mark and the
            // submenu arrow all take the disabled colour, the highlight under
            // the cursor stays.  Dark XP names its own grey in the style.
            const QColor textColor = !enabled ? m_tokens.chrome.menuDisabledText
                                              : selected ? (m_info.isDark() ? QColor(Qt::white) : m_tokens.chrome.menuSelectedText)
                                                         : (m_info.isDark() ? QColor(QStringLiteral("#f0efe8")) : m_tokens.chrome.menuText);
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
            // "Text\tShortcut": the label with its mnemonic (the & is not
            // drawn, its letter is underlined only when the style says so),
            // the shortcut right-aligned before the submenu arrow.
            const int mnemonic = proxy()->styleHint(SH_UnderlineShortcut, item, widget) ? Qt::TextShowMnemonic : Qt::TextHideMnemonic;
            const qsizetype tab = item->text.indexOf(u'\t');
            const QString label = tab >= 0 ? item->text.left(tab) : item->text;
            const QRect textRect(x, item->rect.top(), item->rect.right() - x - 4, item->rect.height());
            painter->drawText(textRect, Qt::AlignVCenter | Qt::AlignLeft | mnemonic, label);
            if (tab >= 0) {
                painter->drawText(textRect.adjusted(0, 0, -14, 0), Qt::AlignVCenter | Qt::AlignRight, item->text.mid(tab + 1));
            }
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
                painter->fillRect(item->rect, m_info.isDark() ? QColor(QStringLiteral("#316ac5")) : m_tokens.chrome.menuSelected);
            }
            painter->setPen(selected ? (m_info.isDark() ? QColor(Qt::white) : m_tokens.chrome.menuSelectedText)
                                     : (m_info.isDark() ? QColor(QStringLiteral("#f0efe8")) : m_tokens.chrome.menuText));
            const int mnemonic = proxy()->styleHint(SH_UnderlineShortcut, item, widget) ? Qt::TextShowMnemonic : Qt::TextHideMnemonic;
            painter->drawText(item->rect, Qt::AlignCenter | mnemonic, item->text);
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
        const bool dark = m_info.isDark();
        painter->fillRect(rect, dark ? QColor(QStringLiteral("#101014")) : QColor(QStringLiteral("#686868")));
        const QRectF grey = rect.adjusted(border, border, -border, -border);
        painter->fillRect(grey, dark ? QColor(QStringLiteral("#3a3d45")) : QColor(QStringLiteral("#bebebe")));
        const QRectF light = grey.adjusted(border, border, -border, -border);
        painter->fillRect(light, dark ? QColor(QStringLiteral("#555a64")) : QColor(QStringLiteral("#efefef")));
        painter->fillRect(light.adjusted(border, border, -border, -border), dark ? QColor(QStringLiteral("#202226")) : QColor(Qt::white));
        return;
    }

    if (m_ours && element == CE_ProgressBarLabel) {
        if (const auto *progress = qstyleoption_cast<const QStyleOptionProgressBar *>(option)) {
            painter->setPen(m_info.isDark() ? QColor(QStringLiteral("#f0efe8")) : QColor(Qt::black));
            painter->drawText(progress->rect, progress->textAlignment, progress->text);
            return;
        }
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
    painter->setRenderHint(QPainter::Antialiasing, false);

    // Luna shaft: a light gradient across the bar with a 1 px edge on both
    // long sides.  It also shows through the gaps of the buttons.
    QLinearGradient track;
    if (vertical) {
        track = QLinearGradient(groove.left(), 0, groove.right(), 0);
    } else {
        track = QLinearGradient(0, groove.top(), 0, groove.bottom());
    }
    track.setColorAt(0, t.trackNear);
    track.setColorAt(1, t.trackFar);
    const QRectF bar = snapped(slider->rect, dpr);
    painter->fillRect(bar, track);
    if (vertical) {
        painter->fillRect(QRectF(bar.left(), bar.top(), 1, bar.height()), t.trackEdge);
        painter->fillRect(QRectF(bar.right() - 1, bar.top(), 1, bar.height()), t.trackEdge);
    } else {
        painter->fillRect(QRectF(bar.left(), bar.top(), bar.width(), 1), t.trackEdge);
        painter->fillRect(QRectF(bar.left(), bar.bottom() - 1, bar.width(), 1), t.trackEdge);
    }

    const bool subActive = slider->activeSubControls & SC_ScrollBarSubLine;
    const bool addActive = slider->activeSubControls & SC_ScrollBarAddLine;
    const bool hover = slider->state & State_MouseOver;
    const bool down = slider->state & State_Sunken;
    drawArrowButton(subLine, slider->orientation, false, enabled, hover && subActive, down && subActive, painter);
    drawArrowButton(addLine, slider->orientation, true, enabled, hover && addActive, down && addActive, painter);

    QColor near = t.thumbNear;
    QColor far = t.thumbFar;
    const bool sliderActive = slider->activeSubControls & SC_ScrollBarSlider;
    if (!enabled) {
        near = t.thumbDisabledNear;
        far = t.thumbDisabledFar;
    } else if (down && sliderActive) {
        near = t.thumbPressedNear;
        far = t.thumbPressedFar;
    } else if (hover && sliderActive) {
        near = t.thumbHotNear;
        far = t.thumbHotFar;
    }
    const QColor side = enabled ? t.edgeSide : t.edgeSideDisabled;
    const QColor end = enabled ? t.edgeEnd : t.edgeEndDisabled;
    // The lighter shadow runs along the thumb, the darker one across its end.
    drawLunaBubble(painter, thumb, slider->orientation, near, far, false,
                   vertical ? side : end, vertical ? end : side);

    // The Luna gripper: an 8x8 cell of four light lines, each with a dark
    // line one pixel below and to the right of it.
    const qreal length = vertical ? thumb.height() : thumb.width();
    if (enabled && length >= t.minThumb) {
        const qreal gx = thumb.left() + std::floor((thumb.width() - 8) / 2);
        const qreal gy = thumb.top() + std::floor((thumb.height() - 8) / 2);
        for (int i = 0; i < 8; i += 2) {
            if (vertical) {
                painter->fillRect(QRectF(gx + 1, gy + i, 6, 1), t.gripperLight);
                painter->fillRect(QRectF(gx + 2, gy + i + 1, 6, 1), t.gripperDark);
            } else {
                painter->fillRect(QRectF(gx + i, gy + 1, 1, 6), t.gripperLight);
                painter->fillRect(QRectF(gx + i + 1, gy + 2, 1, 6), t.gripperDark);
            }
        }
    }

    painter->restore();
}

void ProxyStyle::drawLunaBubble(QPainter *painter, const QRectF &rect, Qt::Orientation orientation,
                                const QColor &near, const QColor &far, bool diagonal,
                                const QColor &rightEdge, const QColor &bottomEdge) const
{
    // The shape shared by the Luna arrow buttons and thumb, in logical
    // pixels: a 1 px gap of shaft colour on the left (vertical bar) or top
    // (horizontal), then a white frame round a bevelled gradient face, and a
    // shadow on the right and bottom that fades out at the rounded corners.
    const ScrollBarTokens &t = m_tokens.scrollbar;
    const QRectF b = orientation == Qt::Vertical ? rect.adjusted(1, 0, 0, 0) : rect.adjusted(0, 1, 0, 0);
    const qreal w = b.width();
    const qreal h = b.height();
    if (w < 6 || h < 6) {
        return;
    }
    const QColor track = t.trackEdge;
    const QColor frame = t.thumbBorder;
    const auto px = [&](qreal x, qreal y, qreal pw, qreal ph, const QColor &c) {
        painter->fillRect(QRectF(b.left() + x, b.top() + y, pw, ph), c);
    };

    painter->save();
    painter->setRenderHint(QPainter::Antialiasing, false);
    painter->fillRect(rect, track);

    // Face: a diagonal gradient on the square buttons, across the bar on the thumb.
    const QRectF face(b.left() + 1, b.top() + 1, w - 3, h - 3);
    QLinearGradient gradient;
    if (diagonal) {
        gradient = QLinearGradient(face.topLeft(), face.bottomRight());
    } else if (orientation == Qt::Vertical) {
        gradient = QLinearGradient(face.left(), 0, face.right(), 0);
    } else {
        gradient = QLinearGradient(0, face.top(), 0, face.bottom());
    }
    gradient.setColorAt(0, near);
    gradient.setColorAt(1, far);
    painter->fillRect(face, gradient);

    // Bevel: the outer ring of the face is tinted towards the shadow, the
    // top-left side more than the bottom-right one.
    QColor strong = rightEdge;
    strong.setAlphaF(0.25);
    QColor weak = rightEdge;
    weak.setAlphaF(0.12);
    px(1, 1, w - 3, 1, strong);
    px(1, 2, 1, h - 4, strong);
    px(1, h - 3, w - 3, 1, weak);
    px(w - 3, 2, 1, h - 5, weak);
    // The face corners lean towards the frame, which rounds them.
    QColor soft = frame;
    soft.setAlphaF(0.5);
    px(1, 1, 1, 1, soft);
    px(w - 3, 1, 1, 1, soft);
    px(1, h - 3, 1, 1, soft);
    px(w - 3, h - 3, 1, 1, soft);
    if (!diagonal) {
        // The thumb face brightens into its top-left corner as well.
        QColor glow = frame;
        glow.setAlphaF(0.35);
        px(2, 2, 1, 1, glow);
    }

    // White frame, with the bottom corners blended into the shadow.
    px(0, 0, w - 1, 1, frame);
    px(0, 1, 1, h - 3, frame);
    px(w - 2, 1, 1, h - 3, frame);
    px(1, h - 2, w - 3, 1, frame);
    px(0, h - 2, 1, 1, mix(frame, bottomEdge, 0.55));
    px(w - 2, h - 2, 1, 1, mix(frame, bottomEdge, 0.6));

    // Right shadow, fading in below the top corner and out above the bottom one.
    px(w - 1, 1, 1, h - 3, rightEdge);
    px(w - 1, 1, 1, 1, mix(track, rightEdge, 0.25));
    px(w - 1, 2, 1, 1, mix(track, rightEdge, 0.55));
    px(w - 1, 3, 1, 1, mix(track, rightEdge, 0.8));
    px(w - 1, h - 3, 1, 1, mix(track, rightEdge, 0.75));

    // Bottom shadow, the same at both of its ends.
    px(0, h - 1, w - 1, 1, bottomEdge);
    px(0, h - 1, 1, 1, mix(track, bottomEdge, 0.1));
    px(1, h - 1, 1, 1, mix(track, bottomEdge, 0.5));
    px(2, h - 1, 1, 1, mix(track, bottomEdge, 0.75));
    px(3, h - 1, 1, 1, mix(track, bottomEdge, 0.9));
    px(w - 4, h - 1, 1, 1, mix(track, bottomEdge, 0.9));
    px(w - 3, h - 1, 1, 1, mix(track, bottomEdge, 0.75));
    px(w - 2, h - 1, 1, 1, mix(track, bottomEdge, 0.1));
    painter->restore();
}

void ProxyStyle::drawArrowButton(const QRectF &rect, Qt::Orientation orientation, bool forward, bool enabled, bool hot, bool pressed, QPainter *painter) const
{
    const ScrollBarTokens &t = m_tokens.scrollbar;

    QColor near = t.arrowNear;
    QColor far = t.arrowFar;
    if (!enabled) {
        near = t.arrowDisabledNear;
        far = t.arrowDisabledFar;
    } else if (pressed) {
        near = t.arrowPressedNear;
        far = t.arrowPressedFar;
    } else if (hot) {
        near = t.arrowHotNear;
        far = t.arrowHotFar;
    }
    drawLunaBubble(painter, rect, orientation, near, far, true,
                   enabled ? t.edgeSide : t.edgeSideDisabled,
                   enabled ? t.edgeEnd : t.edgeEndDisabled);

    // Luna places the glyph relative to the whole cell, gap included.
    drawChevron(painter, rect.center(), orientation, forward,
                enabled ? t.arrowGlyph : t.arrowGlyphDisabled, false);
}

void ProxyStyle::polish(QApplication *app)
{
    QProxyStyle::polish(app);
    if (needsOwnPalette(m_info)) {
        QPalette palette = standardPalette();
        // Fusion leaves Accent black; Breeze's folder icons are painted in it (T79).
        palette.setColor(QPalette::Accent, palette.color(QPalette::Highlight));
        app->setPalette(palette);
    }
}

// Fusion's "more" arrows at the end of a tool bar are a black picture: in a
// dark mode they take the text's colour.
QIcon ProxyStyle::standardIcon(StandardPixmap pixmap, const QStyleOption *option, const QWidget *widget) const
{
    const QIcon icon = QProxyStyle::standardIcon(pixmap, option, widget);
    if (!m_info.isDark() || (pixmap != SP_ToolBarHorizontalExtensionButton && pixmap != SP_ToolBarVerticalExtensionButton)) {
        return icon;
    }
    const qreal dpr = widget ? widget->devicePixelRatioF() : qApp->devicePixelRatio();
    QPixmap tinted = icon.pixmap(QSize(16, 16), dpr);
    if (tinted.isNull()) {
        return icon;
    }
    QPainter painter(&tinted);
    painter.setCompositionMode(QPainter::CompositionMode_SourceIn);
    painter.fillRect(tinted.rect(), standardPalette().color(QPalette::WindowText));
    painter.end();
    return QIcon(tinted);
}

void ProxyStyle::polish(QWidget *widget)
{
    QProxyStyle::polish(widget);
    if (needsOwnPalette(m_info)) {
        QPalette palette = widget->palette();
        if (m_info.isDark()) {
            if (m_info.family == u"10"_s || m_info.family == u"11"_s) {
                setTokenDarkPalette(palette, m_tokens);
            } else {
                palette.setColor(QPalette::Window, QColor(QStringLiteral("#2b2b30")));
                palette.setColor(QPalette::WindowText, QColor(QStringLiteral("#f0efe8")));
                palette.setColor(QPalette::Base, QColor(QStringLiteral("#202226")));
                palette.setColor(QPalette::AlternateBase, QColor(QStringLiteral("#26282d")));
                palette.setColor(QPalette::Text, QColor(QStringLiteral("#f0efe8")));
                palette.setColor(QPalette::Button, QColor(QStringLiteral("#3a3d45")));
                palette.setColor(QPalette::ButtonText, QColor(QStringLiteral("#f0efe8")));
                palette.setColor(QPalette::Disabled, QPalette::WindowText, QColor(QStringLiteral("#8d8b82")));
                palette.setColor(QPalette::Disabled, QPalette::Text, QColor(QStringLiteral("#8d8b82")));
                palette.setColor(QPalette::Disabled, QPalette::ButtonText, QColor(QStringLiteral("#8d8b82")));
            }
        } else {
            palette.setColor(QPalette::Window, m_tokens.chrome.statusBackground);
            palette.setColor(QPalette::WindowText, QColor(Qt::black));
            palette.setColor(QPalette::Base, m_tokens.field.background);
            palette.setColor(QPalette::AlternateBase, QColor(QStringLiteral("#f7f7f7")));
            palette.setColor(QPalette::Text, QColor(Qt::black));
            palette.setColor(QPalette::Button, m_tokens.button.face);
            palette.setColor(QPalette::ButtonText, QColor(Qt::black));
        }
        widget->setPalette(palette);
    }
}

QPalette ProxyStyle::standardPalette() const
{
    QPalette palette = QProxyStyle::standardPalette();
    if (!m_info.isDark()) {
        if (m_info.family == u"10"_s || m_info.family == u"11"_s) {
            palette.setColor(QPalette::Window, m_tokens.chrome.statusBackground);
            palette.setColor(QPalette::WindowText, QColor(Qt::black));
            palette.setColor(QPalette::Base, m_tokens.field.background);
            palette.setColor(QPalette::AlternateBase, QColor(QStringLiteral("#f7f7f7")));
            palette.setColor(QPalette::Text, QColor(Qt::black));
            palette.setColor(QPalette::Button, m_tokens.button.face);
            palette.setColor(QPalette::ButtonText, QColor(Qt::black));
            palette.setColor(QPalette::Highlight, m_tokens.button.defaultAccent);
            palette.setColor(QPalette::HighlightedText, QColor(Qt::white));
        }
        return palette;
    }
    if (m_info.family == u"10"_s || m_info.family == u"11"_s) {
        setTokenDarkPalette(palette, m_tokens);
        return palette;
    }
    palette.setColor(QPalette::Window, QColor(QStringLiteral("#2b2b30")));
    palette.setColor(QPalette::WindowText, QColor(QStringLiteral("#f0efe8")));
    palette.setColor(QPalette::Base, QColor(QStringLiteral("#202226")));
    palette.setColor(QPalette::AlternateBase, QColor(QStringLiteral("#26282d")));
    palette.setColor(QPalette::Text, QColor(QStringLiteral("#f0efe8")));
    palette.setColor(QPalette::Button, QColor(QStringLiteral("#3a3d45")));
    palette.setColor(QPalette::ButtonText, QColor(QStringLiteral("#f0efe8")));
    palette.setColor(QPalette::Highlight, QColor(QStringLiteral("#316ac5")));
    palette.setColor(QPalette::HighlightedText, QColor(Qt::white));
    palette.setColor(QPalette::ToolTipBase, QColor(QStringLiteral("#ffffe1")));
    palette.setColor(QPalette::ToolTipText, QColor(Qt::black));
    palette.setColor(QPalette::Disabled, QPalette::WindowText, QColor(QStringLiteral("#8d8b82")));
    palette.setColor(QPalette::Disabled, QPalette::Text, QColor(QStringLiteral("#8d8b82")));
    palette.setColor(QPalette::Disabled, QPalette::ButtonText, QColor(QStringLiteral("#8d8b82")));
    return palette;
}

// Windows hides the mnemonic underlines until the keyboard is in use: a menu
// opened with the mouse shows "_Вид" as "Вид", Alt (or a menu opened from the
// keyboard) shows the letter underlined in the whole window.  QMenu's items,
// QMenuBar, QPushButton's label, check and radio boxes and tabs all ask this
// hint, so one answer covers the window.
int ProxyStyle::styleHint(StyleHint hint, const QStyleOption *option, const QWidget *widget, QStyleHintReturn *returnData) const
{
    if (hint == SH_UnderlineShortcut) {
        return m_mnemonics && m_mnemonics->enabled(widget) ? 1 : 0;
    }
    return QProxyStyle::styleHint(hint, option, widget, returnData);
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

} // namespace Pingwin
