// SPDX-License-Identifier: LGPL-2.1-or-later

#include "tokens.h"

#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonValue>
#include <QStandardPaths>

using namespace Qt::StringLiterals;

namespace Aeroshell
{

namespace
{

QJsonObject mergeJson(const QJsonObject &base, const QJsonObject &over)
{
    QJsonObject out = base;
    for (auto it = over.begin(); it != over.end(); ++it) {
        const QJsonValue current = out.value(it.key());
        if (current.isObject() && it.value().isObject()) {
            out.insert(it.key(), mergeJson(current.toObject(), it.value().toObject()));
        } else {
            out.insert(it.key(), it.value());
        }
    }
    return out;
}

int integer(const QJsonObject &json, const char *key, int fallback)
{
    const QJsonValue value = json.value(QString::fromLatin1(key));
    return value.isDouble() ? value.toInt(fallback) : fallback;
}

qreal number(const QJsonObject &json, const char *key, qreal fallback)
{
    const QJsonValue value = json.value(QString::fromLatin1(key));
    return value.isDouble() ? value.toDouble(fallback) : fallback;
}

QColor color(const QJsonObject &json, const char *key, const QColor &fallback)
{
    const QJsonValue value = json.value(QString::fromLatin1(key));
    if (!value.isString()) {
        return fallback;
    }
    const QColor parsed(value.toString());
    return parsed.isValid() ? parsed : fallback;
}

QString styleFile(const QString &family)
{
    const QString env = qEnvironmentVariable("AEROSHELL_STYLES_DIR");
    if (!env.isEmpty()) {
        const QString path = QDir(env).filePath(family + u".json"_s);
        if (QFile::exists(path)) {
            return path;
        }
    }
    return QStandardPaths::locate(QStandardPaths::GenericDataLocation,
                                  u"aeroshell/styles/%1.json"_s.arg(family));
}

} // namespace

QJsonObject loadStyleDescription(const QString &family)
{
    if (family.isEmpty()) {
        return {};
    }
    const QString path = styleFile(family);
    if (path.isEmpty()) {
        return {};
    }
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }
    QJsonParseError error;
    const QJsonObject style = QJsonDocument::fromJson(file.readAll(), &error).object();
    return error.error == QJsonParseError::NoError ? style : QJsonObject();
}

ButtonTokens ButtonTokens::fromJson(const QJsonObject &json)
{
    ButtonTokens t;
    const QJsonObject c = json.value(QStringLiteral("colors")).toObject();

    t.height = integer(json, "height", t.height);
    t.minWidth = integer(json, "minWidth", t.minWidth);
    t.radius = integer(json, "radius", t.radius);
    t.border = integer(json, "border", t.border);
    t.padding = integer(json, "padding", t.padding);

    t.text = color(c, "text", t.text);
    t.textDisabled = color(c, "textDisabled", t.textDisabled);
    t.borderColor = color(c, "border", t.borderColor);
    t.borderDisabled = color(c, "borderDisabled", t.borderDisabled);

    t.face = color(c, "face", t.face);
    t.disabledFace = color(c, "disabledFace", t.disabledFace);

    t.top = color(c, "top", t.top);
    t.middle = color(c, "middle", t.middle);
    t.bottom = color(c, "bottom", t.bottom);
    t.middleAt = number(json, "middleAt", t.middleAt);

    t.pressedTop = color(c, "pressedTop", t.pressedTop);
    t.pressedMiddle = color(c, "pressedMiddle", t.pressedMiddle);
    t.pressedBottom = color(c, "pressedBottom", t.pressedBottom);
    t.pressedMiddleAt = number(json, "pressedMiddleAt", t.pressedMiddleAt);

    t.hoverOuter = color(c, "hoverOuter", t.hoverOuter);
    t.hoverInner = color(c, "hoverInner", t.hoverInner);
    t.hoverBottom = color(c, "hoverBottom", t.hoverBottom);
    t.defaultAccent = color(c, "defaultAccent", t.defaultAccent);
    return t;
}

FieldTokens FieldTokens::fromJson(const QJsonObject &json)
{
    FieldTokens t;
    const QJsonObject c = json.value(QStringLiteral("colors")).toObject();
    t.height = integer(json, "height", t.height);
    t.padding = integer(json, "padding", t.padding);
    t.border = color(c, "border", t.border);
    t.borderDisabled = color(c, "borderDisabled", t.borderDisabled);
    t.background = color(c, "background", t.background);
    t.backgroundDisabled = color(c, "backgroundDisabled", t.backgroundDisabled);
    t.text = color(c, "text", t.text);
    t.textDisabled = color(c, "textDisabled", t.textDisabled);
    t.innerShadow = color(c, "innerShadow", t.innerShadow);
    return t;
}

ChromeTokens ChromeTokens::fromJson(const QJsonObject &json)
{
    ChromeTokens t;
    t.tabTop = color(json, "tabTop", t.tabTop);
    t.tabBottom = color(json, "tabBottom", t.tabBottom);
    t.tabSelected = color(json, "tabSelected", t.tabSelected);
    t.tabBorder = color(json, "tabBorder", t.tabBorder);
    t.tabSelectedBorder = color(json, "tabSelectedBorder", t.tabSelectedBorder);
    t.tabTopLine = color(json, "tabTopLine", t.tabTopLine);

    t.headerTop = color(json, "headerTop", t.headerTop);
    t.headerBottom = color(json, "headerBottom", t.headerBottom);
    t.headerHot = color(json, "headerHot", t.headerHot);
    t.headerPressed = color(json, "headerPressed", t.headerPressed);
    t.headerBorder = color(json, "headerBorder", t.headerBorder);
    t.headerTopLine = color(json, "headerTopLine", t.headerTopLine);

    t.menuBackground = color(json, "menuBackground", t.menuBackground);
    t.menuBorder = color(json, "menuBorder", t.menuBorder);
    t.menuSelected = color(json, "menuSelected", t.menuSelected);
    t.menuText = color(json, "menuText", t.menuText);
    t.menuDisabledText = color(json, "menuDisabledText", t.menuDisabledText);
    t.menuSelectedText = color(json, "menuSelectedText", t.menuSelectedText);
    t.menuSeparator = color(json, "menuSeparator", t.menuSeparator);

    t.toolHotTop = color(json, "toolHotTop", t.toolHotTop);
    t.toolHotBottom = color(json, "toolHotBottom", t.toolHotBottom);
    t.toolBorder = color(json, "toolBorder", t.toolBorder);
    t.toolCheckedBorder = color(json, "toolCheckedBorder", t.toolCheckedBorder);
    t.toolPressedTop = color(json, "toolPressedTop", t.toolPressedTop);
    t.toolPressedBottom = color(json, "toolPressedBottom", t.toolPressedBottom);

    t.statusBackground = color(json, "statusBackground", t.statusBackground);
    t.statusBorder = color(json, "statusBorder", t.statusBorder);
    return t;
}

IndicatorTokens IndicatorTokens::fromJson(const QJsonObject &json)
{
    IndicatorTokens t;
    const QJsonObject c = json.value(QStringLiteral("colors")).toObject();
    t.size = integer(json, "size", t.size);
    t.spacing = integer(json, "spacing", t.spacing);
    t.border = color(c, "border", t.border);
    t.borderDisabled = color(c, "borderDisabled", t.borderDisabled);
    t.faceTop = color(c, "faceTop", t.faceTop);
    t.faceBottom = color(c, "faceBottom", t.faceBottom);
    t.faceDisabled = color(c, "faceDisabled", t.faceDisabled);
    t.pressedFace = color(c, "pressedFace", t.pressedFace);
    t.hotOuter = color(c, "hotOuter", t.hotOuter);
    t.hotInner = color(c, "hotInner", t.hotInner);
    t.mark = color(c, "mark", t.mark);
    t.markDisabled = color(c, "markDisabled", t.markDisabled);
    return t;
}

ScrollBarTokens ScrollBarTokens::fromJson(const QJsonObject &json)
{
    ScrollBarTokens t;
    const QJsonObject c = json.value(QStringLiteral("colors")).toObject();

    t.extent = integer(json, "extent", t.extent);
    t.minThumb = integer(json, "minThumb", t.minThumb);
    t.arrow = integer(json, "arrow", t.arrow);

    t.trackNear = color(c, "trackNear", t.trackNear);
    t.trackFar = color(c, "trackFar", t.trackFar);
    t.trackEdge = color(c, "trackEdge", t.trackEdge);

    t.thumbNear = color(c, "thumbNear", t.thumbNear);
    t.thumbFar = color(c, "thumbFar", t.thumbFar);
    t.thumbBorder = color(c, "thumbBorder", t.thumbBorder);

    t.thumbHotNear = color(c, "thumbHotNear", t.thumbHotNear);
    t.thumbHotFar = color(c, "thumbHotFar", t.thumbHotFar);
    t.thumbPressedNear = color(c, "thumbPressedNear", t.thumbPressedNear);
    t.thumbPressedFar = color(c, "thumbPressedFar", t.thumbPressedFar);
    t.thumbDisabledNear = color(c, "thumbDisabledNear", t.thumbDisabledNear);
    t.thumbDisabledFar = color(c, "thumbDisabledFar", t.thumbDisabledFar);

    t.arrowNear = color(c, "arrowNear", t.arrowNear);
    t.arrowFar = color(c, "arrowFar", t.arrowFar);
    t.arrowHotNear = color(c, "arrowHotNear", t.arrowHotNear);
    t.arrowHotFar = color(c, "arrowHotFar", t.arrowHotFar);
    t.arrowPressedNear = color(c, "arrowPressedNear", t.arrowPressedNear);
    t.arrowPressedFar = color(c, "arrowPressedFar", t.arrowPressedFar);
    t.arrowDisabledNear = color(c, "arrowDisabledNear", t.arrowDisabledNear);
    t.arrowDisabledFar = color(c, "arrowDisabledFar", t.arrowDisabledFar);
    t.arrowGlyph = color(c, "arrowGlyph", t.arrowGlyph);
    t.arrowGlyphDisabled = color(c, "arrowGlyphDisabled", t.arrowGlyphDisabled);
    t.edgeSide = color(c, "edgeSide", t.edgeSide);
    t.edgeEnd = color(c, "edgeEnd", t.edgeEnd);
    t.edgeSideDisabled = color(c, "edgeSideDisabled", t.edgeSideDisabled);
    t.edgeEndDisabled = color(c, "edgeEndDisabled", t.edgeEndDisabled);
    t.gripperLight = color(c, "gripperLight", t.gripperLight);
    t.gripperDark = color(c, "gripperDark", t.gripperDark);
    return t;
}

StyleTokens StyleTokens::fromJson(const QJsonObject &tokens)
{
    StyleTokens out;
    out.loaded = !tokens.isEmpty();
    out.button = ButtonTokens::fromJson(tokens.value(QStringLiteral("button")).toObject());
    out.scrollbar = ScrollBarTokens::fromJson(tokens.value(QStringLiteral("scrollbar")).toObject());
    out.field = FieldTokens::fromJson(tokens.value(QStringLiteral("field")).toObject());
    out.indicator = IndicatorTokens::fromJson(tokens.value(QStringLiteral("indicator")).toObject());
    out.chrome = ChromeTokens::fromJson(tokens.value(QStringLiteral("chrome")).toObject());
    return out;
}

StyleTokens StyleTokens::resolve(const QJsonObject &style, const QString &variant, const QString &mode)
{
    QJsonObject tokens = style.value(QStringLiteral("tokens")).toObject();
    const QJsonObject variantJson = style.value(QStringLiteral("variants")).toObject().value(variant).toObject();
    tokens = mergeJson(tokens, variantJson.value(QStringLiteral("tokens")).toObject());
    const QJsonObject modeJson = variantJson.value(QStringLiteral("modes")).toObject().value(mode).toObject();
    tokens = mergeJson(tokens, modeJson.value(QStringLiteral("tokens")).toObject());
    return fromJson(tokens);
}

StyleTokens StyleTokens::load(const StyleInfo &info)
{
    if (info.family.isEmpty()) {
        return {};
    }
    const QJsonObject style = loadStyleDescription(info.family);
    if (style.isEmpty()) {
        return {};
    }
    return resolve(style, info.variant, info.mode);
}

} // namespace Aeroshell
