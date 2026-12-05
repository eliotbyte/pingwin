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


/// Chrome around controls: tabs, headers, menus, tool buttons, status bar.
struct AEROSHELLSTYLE_EXPORT ChromeTokens {
    QColor tabTop = QColor(QStringLiteral("#fbfbf8"));
    QColor tabBottom = QColor(QStringLiteral("#ecebe4"));
    QColor tabSelected = QColor(QStringLiteral("#ffffff"));
    QColor tabBorder = QColor(QStringLiteral("#91a7b4"));
    QColor tabSelectedBorder = QColor(QStringLiteral("#919b9c"));
    QColor tabTopLine = QColor(QStringLiteral("#fdd889"));

    QColor headerTop = QColor(QStringLiteral("#faf8f3"));
    QColor headerBottom = QColor(QStringLiteral("#ece9d8"));
    QColor headerHot = QColor(QStringLiteral("#ffffff"));
    QColor headerPressed = QColor(QStringLiteral("#e5e5de"));
    QColor headerBorder = QColor(QStringLiteral("#d5d2c5"));
    QColor headerTopLine = QColor(QStringLiteral("#fdd889"));

    QColor menuBackground = QColor(QStringLiteral("#ece9d8"));
    QColor menuBorder = QColor(QStringLiteral("#d5d2c5"));
    QColor menuSelected = QColor(QStringLiteral("#316ac5"));
    QColor menuText = QColor(QStringLiteral("#000000"));
    QColor menuDisabledText = QColor(QStringLiteral("#6d6d6d"));
    QColor menuSelectedText = QColor(QStringLiteral("#ffffff"));
    QColor menuSeparator = QColor(QStringLiteral("#d5d2c5"));

    QColor toolHotTop = QColor(QStringLiteral("#ffffff"));
    QColor toolHotBottom = QColor(QStringLiteral("#ecebe5"));
    QColor toolBorder = QColor(QStringLiteral("#b6c9f7"));
    QColor toolCheckedBorder = QColor(QStringLiteral("#316ac5"));
    QColor toolPressedTop = QColor(QStringLiteral("#cdcac3"));
    QColor toolPressedBottom = QColor(QStringLiteral("#e5e5de"));

    QColor statusBackground = QColor(QStringLiteral("#ece9d8"));
    QColor statusBorder = QColor(QStringLiteral("#d5d2c5"));

    static ChromeTokens fromJson(const QJsonObject &json);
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

/// Scroll bar: the extent and colours of the Luna theme.  Arrow buttons and
/// the thumb share one shape: a white frame, a bevelled gradient face and a
/// shadow on the right and bottom; near/far are the two ends of the face.
struct AEROSHELLSTYLE_EXPORT ScrollBarTokens {
    int extent = 17;
    int minThumb = 20;
    int arrow = 17;

    QColor trackNear = QColor(QStringLiteral("#f3f1ec"));
    QColor trackFar = QColor(QStringLiteral("#fefefb"));
    QColor trackEdge = QColor(QStringLiteral("#eeede5"));

    QColor thumbNear = QColor(QStringLiteral("#c8d7fb"));
    QColor thumbFar = QColor(QStringLiteral("#b6cdfb"));
    QColor thumbBorder = QColor(QStringLiteral("#ffffff"));

    QColor thumbHotNear = QColor(QStringLiteral("#d8e8ff"));
    QColor thumbHotFar = QColor(QStringLiteral("#cce1ff"));
    QColor thumbPressedNear = QColor(QStringLiteral("#a7bef5"));
    QColor thumbPressedFar = QColor(QStringLiteral("#92b3f9"));
    QColor thumbDisabledNear = QColor(QStringLiteral("#f0f0ea"));
    QColor thumbDisabledFar = QColor(QStringLiteral("#ebebe3"));

    QColor arrowNear = QColor(QStringLiteral("#e1eafe"));
    QColor arrowFar = QColor(QStringLiteral("#aec8f7"));
    QColor arrowHotNear = QColor(QStringLiteral("#fdffff"));
    QColor arrowHotFar = QColor(QStringLiteral("#b9dafb"));
    QColor arrowPressedNear = QColor(QStringLiteral("#6e8ef1"));
    QColor arrowPressedFar = QColor(QStringLiteral("#d2deeb"));
    QColor arrowDisabledNear = QColor(QStringLiteral("#f7f7f3"));
    QColor arrowDisabledFar = QColor(QStringLiteral("#e6e6dd"));
    QColor arrowGlyph = QColor(QStringLiteral("#4d6185"));
    QColor arrowGlyphDisabled = QColor(QStringLiteral("#c9c9c2"));

    /// Shadow along the long side of the thumb and the right of a button,
    /// and the darker one across the end of the thumb and under a button.
    QColor edgeSide = QColor(QStringLiteral("#9fb5d2"));
    QColor edgeEnd = QColor(QStringLiteral("#7c9fd3"));
    QColor edgeSideDisabled = QColor(QStringLiteral("#ccccba"));
    QColor edgeEndDisabled = QColor(QStringLiteral("#c4c4af"));

    QColor gripperLight = QColor(QStringLiteral("#eef4fe"));
    QColor gripperDark = QColor(QStringLiteral("#8cb0f8"));

    static ScrollBarTokens fromJson(const QJsonObject &json);
};

/// Reads the style description (styles/<family>.json) from AEROSHELL_STYLES_DIR
/// or the installed data dirs; an empty object if it is not there.
AEROSHELLSTYLE_EXPORT QJsonObject loadStyleDescription(const QString &family);

/// The tokens of the current style: the "tokens" object from
/// styles/<family>.json, merged top level -> variant -> mode.
struct AEROSHELLSTYLE_EXPORT StyleTokens {
    ButtonTokens button;
    ScrollBarTokens scrollbar;
    FieldTokens field;
    IndicatorTokens indicator;
    ChromeTokens chrome;
    bool loaded = false;

    static StyleTokens fromJson(const QJsonObject &tokens);
    static StyleTokens resolve(const QJsonObject &style, const QString &variant, const QString &mode);

    /// Reads the installed style description of `info` (or AEROSHELL_STYLES_DIR).
    static StyleTokens load(const StyleInfo &info);
};

} // namespace Aeroshell
