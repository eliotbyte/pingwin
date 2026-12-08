// SPDX-License-Identifier: LGPL-2.1-or-later

#pragma once

#include <QProxyStyle>
#include <QStyleOptionButton>
#include <QStyleOptionComboBox>
#include <QStyleOptionHeader>
#include <QStyleOptionProgressBar>
#include <QStyleOptionSlider>
#include <QStyleOptionSpinBox>
#include <QStyleOptionTab>

#include "tokens.h"

namespace Pingwin
{

class Mnemonics;

/**
 * The first slice of our Qt style: XP Luna push buttons and scroll bars,
 * everything else from Fusion.  Metrics are 96-DPI pixels from the style
 * tokens; thin lines are rounded to whole physical pixels.
 */
class ProxyStyle : public QProxyStyle
{
    Q_OBJECT

public:
    ProxyStyle();

    void drawPrimitive(PrimitiveElement element, const QStyleOption *option, QPainter *painter, const QWidget *widget = nullptr) const override;
    void drawControl(ControlElement element, const QStyleOption *option, QPainter *painter, const QWidget *widget = nullptr) const override;
    void drawComplexControl(ComplexControl control, const QStyleOptionComplex *option, QPainter *painter, const QWidget *widget = nullptr) const override;
    QRect subControlRect(ComplexControl control, const QStyleOptionComplex *option, SubControl subControl, const QWidget *widget = nullptr) const override;
    int pixelMetric(PixelMetric metric, const QStyleOption *option = nullptr, const QWidget *widget = nullptr) const override;
    int styleHint(StyleHint hint, const QStyleOption *option = nullptr, const QWidget *widget = nullptr, QStyleHintReturn *returnData = nullptr) const override;
    QPalette standardPalette() const override;
    QIcon standardIcon(StandardPixmap pixmap, const QStyleOption *option = nullptr, const QWidget *widget = nullptr) const override;
    void polish(QApplication *app) override;
    void polish(QWidget *widget) override;
    QSize sizeFromContents(ContentsType type, const QStyleOption *option, const QSize &size, const QWidget *widget = nullptr) const override;

private:
    void drawButtonBevel(const QStyleOptionButton *button, QPainter *painter) const;
    void drawIndicator(const QStyleOption *option, bool radio, QPainter *painter) const;
    void drawField(const QRectF &rect, bool enabled, bool focus, QPainter *painter) const;
    void drawToolButton(const QStyleOption *option, QPainter *painter) const;
    void drawCombo(const QStyleOptionComboBox *combo, QPainter *painter) const;
    void drawSpin(const QStyleOptionSpinBox *spin, QPainter *painter) const;
    void drawTab(const QStyleOptionTab *tab, QPainter *painter) const;
    void drawHeader(const QStyleOptionHeader *header, QPainter *painter) const;
    void drawSlider(const QStyleOptionSlider *slider, QPainter *painter) const;
    void sliderRects(const QStyleOptionSlider *slider, QRect *groove, QRect *handle) const;
    void drawChevron(QPainter *painter, const QPointF &center, Qt::Orientation orientation, bool forward, const QColor &color, bool small) const;
    void scrollBarRects(const QStyleOptionSlider *slider, QRect *subLine, QRect *addLine, QRect *groove, QRect *thumb) const;
    void drawScrollBar(const QStyleOptionSlider *slider, QPainter *painter) const;
    void drawLunaBubble(QPainter *painter, const QRectF &rect, Qt::Orientation orientation,
                        const QColor &near, const QColor &far, bool diagonal,
                        const QColor &rightEdge, const QColor &bottomEdge) const;
    void drawArrowButton(const QRectF &rect, Qt::Orientation orientation, bool forward, bool enabled, bool hot, bool pressed, QPainter *painter) const;

    StyleInfo m_info;
    StyleTokens m_tokens;
    bool m_ours = false;
    Mnemonics *m_mnemonics = nullptr;
};

} // namespace Pingwin
