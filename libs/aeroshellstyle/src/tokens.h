// SPDX-License-Identifier: LGPL-2.1-or-later

#pragma once

#include <QColor>
#include <QJsonObject>
#include <QString>

#include "aeroshellstyle_export.h"
#include "style.h"

namespace Aeroshell
{

/**
 * Metrics and colours of one widget, in 96-DPI ("logical") pixels.
 *
 * The values describe what the original Windows theme draws at 100 %; a
 * renderer multiplies them by the scale factor and keeps thin lines on
 * physical pixels (docs/experience/scaling.md).
 */
struct AEROSHELLSTYLE_EXPORT ButtonTokens {
    int height = 23;
    int minWidth = 75;
    int radius = 3;
    int border = 1;
    int padding = 3;

    QColor text = QColor(QStringLiteral("#000000"));
    QColor textDisabled = QColor(QStringLiteral("#a1a192"));
    QColor borderColor = QColor(QStringLiteral("#003c74"));
    QColor borderDisabled = QColor(QStringLiteral("#c9c7ba"));

    QColor face = QColor(QStringLiteral("#f3f3ef"));
    QColor disabledFace = QColor(QStringLiteral("#f5f4ea"));

    QColor top = QColor(QStringLiteral("#ffffff"));
    QColor middle = QColor(QStringLiteral("#ecebe5"));
    QColor bottom = QColor(QStringLiteral("#d8d0c4"));
    qreal middleAt = 0.86;

    QColor pressedTop = QColor(QStringLiteral("#cdcac3"));
    QColor pressedMiddle = QColor(QStringLiteral("#e5e5de"));
    QColor pressedBottom = QColor(QStringLiteral("#f2f2f1"));
    qreal pressedMiddleAt = 0.94;

    QColor hoverOuter = QColor(QStringLiteral("#fff0cf"));
    QColor hoverInner = QColor(QStringLiteral("#fdd889"));
    QColor hoverBottom = QColor(QStringLiteral("#e5a01a"));
    QColor defaultAccent = QColor(QStringLiteral("#9dbbeb"));

    static ButtonTokens fromJson(const QJsonObject &json);
};

/// Text fields, combo boxes and spin boxes.
struct AEROSHELLSTYLE_EXPORT FieldTokens {
    int height = 21;
    int padding = 2;
    QColor border = QColor(QStringLiteral("#7f9db9"));
    QColor borderDisabled = QColor(QStringLiteral("#c9c7ba"));
    QColor background = QColor(QStringLiteral("#ffffff"));
    QColor backgroundDisabled = QColor(QStringLiteral("#f5f4ea"));
    QColor text = QColor(QStringLiteral("#000000"));
    QColor textDisabled = QColor(QStringLiteral("#a1a192"));
    QColor innerShadow = QColor(QStringLiteral("#d6d2c2"));

    static FieldTokens fromJson(const QJsonObject &json);
};

/// Check box and radio button indicator.
struct AEROSHELLSTYLE_EXPORT IndicatorTokens {
    int size = 13;
    int spacing = 4;
    QColor border = QColor(QStringLiteral("#003c74"));
    QColor borderDisabled = QColor(QStringLiteral("#c9c7ba"));
    QColor faceTop = QColor(QStringLiteral("#ffffff"));
    QColor faceBottom = QColor(QStringLiteral("#f1efe6"));
    QColor faceDisabled = QColor(QStringLiteral("#f5f4ea"));
    QColor pressedFace = QColor(QStringLiteral("#e5e5de"));
    QColor hotOuter = QColor(QStringLiteral("#fff0cf"));
    QColor hotInner = QColor(QStringLiteral("#fdd889"));
    QColor mark = QColor(QStringLiteral("#21a121"));
    QColor markDisabled = QColor(QStringLiteral("#c9c9c2"));

    static IndicatorTokens fromJson(const QJsonObject &json);
};

/// Scroll bar: the extent, thumb and arrow colours of the Luna theme.
struct AEROSHELLSTYLE_EXPORT ScrollBarTokens {
    int extent = 17;
    int minThumb = 20;
    int arrow = 17;
    int thumbInset = 1;

    QColor trackNear = QColor(QStringLiteral("#e9e6da"));
    QColor trackFar = QColor(QStringLiteral("#fbfaf4"));
    QColor trackEdge = QColor(QStringLiteral("#d5d2c5"));

    QColor thumbNear = QColor(QStringLiteral("#a9c2f3"));
    QColor thumbFar = QColor(QStringLiteral("#c5d5fc"));
    QColor thumbBorder = QColor(QStringLiteral("#ffffff"));
    QColor thumbEdge = QColor(QStringLiteral("#7f9db9"));

    QColor thumbHotNear = QColor(QStringLiteral("#a9cbff"));
    QColor thumbHotFar = QColor(QStringLiteral("#d6e7ff"));
    QColor thumbPressedNear = QColor(QStringLiteral("#8199d4"));
    QColor thumbPressedFar = QColor(QStringLiteral("#a6bffb"));
    QColor thumbDisabledNear = QColor(QStringLiteral("#e7e7de"));
    QColor thumbDisabledFar = QColor(QStringLiteral("#eeeee7"));

    QColor arrowNear = QColor(QStringLiteral("#a8c2f0"));
    QColor arrowFar = QColor(QStringLiteral("#6f8fd8"));
    QColor arrowGlyph = QColor(QStringLiteral("#4d6185"));
    QColor arrowGlyphDisabled = QColor(QStringLiteral("#c9c9c2"));
    QColor arrowButtonEdge = QColor(QStringLiteral("#aec4e5"));

    QColor gripperLight = QColor(QStringLiteral("#eef4fe"));
    QColor gripperDark = QColor(QStringLiteral("#8cb0f8"));

    static ScrollBarTokens fromJson(const QJsonObject &json);
};

/**
 * The token set of the current style: the "tokens" object from
 * styles/<family>.json, merged top level -> variant -> mode.
 */
struct AEROSHELLSTYLE_EXPORT StyleTokens {
    ButtonTokens button;
    ScrollBarTokens scrollbar;
    FieldTokens field;
    IndicatorTokens indicator;
    bool loaded = false;

    static StyleTokens fromJson(const QJsonObject &tokens);
    static StyleTokens resolve(const QJsonObject &style, const QString &variant, const QString &mode);

    /// Reads the installed style description of `info` (or AEROSHELL_STYLES_DIR).
    static StyleTokens load(const StyleInfo &info);
};

} // namespace Aeroshell
