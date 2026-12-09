// SPDX-License-Identifier: LGPL-2.1-or-later

#include "colour.h"

#include <QJsonValue>
#include <QRegularExpression>

#include <QDBusConnection>
#include <QDBusMessage>
#include <KConfig>
#include <KConfigGroup>

#include <memory>

#include "tokens.h"

using namespace Qt::StringLiterals;

namespace Pingwin
{

ColourOverrides readColourChoice()
{
    const auto rc = KSharedConfig::openConfig(u"pingwinrc"_s, KConfig::NoGlobals);
    return readColourChoice(rc.data());
}

ColourOverrides readColourChoice(KConfig *config)
{
    ColourOverrides out;
    const KConfigGroup group(config, u"Colour"_s);
    const QString accent = group.readEntry("Accent", QString());
    if (!accent.isEmpty()) {
        const QColor colour(accent);
        if (colour.isValid()) {
            out.accent = colour;
        }
    }
    if (group.hasKey("Intensity")) {
        out.intensity = group.readEntry("Intensity", 0.6);
    }
    if (group.hasKey("Transparency")) {
        out.transparency = group.readEntry("Transparency", true);
    }
    if (group.hasKey("AccentOnStart")) {
        out.accentOnStart = group.readEntry("AccentOnStart", false);
    }
    if (group.hasKey("AccentOnTaskbar")) {
        out.accentOnTaskbar = group.readEntry("AccentOnTaskbar", false);
    }
    if (group.hasKey("AccentOnTitlebars")) {
        out.accentOnTitlebars = group.readEntry("AccentOnTitlebars", false);
    }
    return out;
}

void writeColourChoice(const ColourOverrides &overrides)
{
    const auto rc = KSharedConfig::openConfig(u"pingwinrc"_s, KConfig::NoGlobals);
    KConfigGroup group(rc, u"Colour"_s);
    if (overrides.accent) {
        group.writeEntry("Accent", overrides.accent->name(QColor::HexRgb), KConfig::Notify);
    }
    if (overrides.intensity) {
        group.writeEntry("Intensity", *overrides.intensity, KConfig::Notify);
    }
    if (overrides.transparency) {
        group.writeEntry("Transparency", *overrides.transparency, KConfig::Notify);
    }
    if (overrides.accentOnStart) {
        group.writeEntry("AccentOnStart", *overrides.accentOnStart, KConfig::Notify);
    }
    if (overrides.accentOnTaskbar) {
        group.writeEntry("AccentOnTaskbar", *overrides.accentOnTaskbar, KConfig::Notify);
    }
    if (overrides.accentOnTitlebars) {
        group.writeEntry("AccentOnTitlebars", *overrides.accentOnTitlebars, KConfig::Notify);
    }
    rc->sync();
}

void resetColourChoice()
{
    const auto rc = KSharedConfig::openConfig(u"pingwinrc"_s, KConfig::NoGlobals);
    KConfigGroup(rc, u"Colour"_s).deleteGroup();
    rc->sync();
}

void syncGlassColour()
{
    const Style *style = Style::self();
    if (style->family() != u"7"_s) {
        return;
    }
    const QColor hsv = style->accent().toHsv();
    const auto rc = KSharedConfig::openConfig(u"kwinrc"_s, KConfig::NoGlobals);
    KConfigGroup group(rc, u"Effect-aeroglassblur"_s);
    // The effect's strength runs from 26 to 217, as Windows' slider does.
    group.writeEntry("AeroIntensity", qRound(26 + 191 * qBound(0.0, style->intensity(), 1.0)));
    group.writeEntry("AeroHue", qMax(0, hsv.hsvHue()));
    group.writeEntry("AeroSaturation", qRound(hsv.hsvSaturationF() * 100));
    group.writeEntry("AeroBrightness", qRound(hsv.valueF() * 100));
    group.writeEntry("EnableTransparency", style->transparency());
    rc->sync();

    QDBusMessage message = QDBusMessage::createMethodCall(u"org.kde.KWin"_s, u"/Effects"_s,
                                                          u"org.kde.kwin.Effects"_s, u"reconfigureEffect"_s);
    message << u"aeroglassblur"_s;
    QDBusConnection::sessionBus().call(message, QDBus::Block, 2000);
}

bool ColourOverrides::isEmpty() const
{
    return !accent && !intensity && !transparency && !accentOnStart && !accentOnTaskbar && !accentOnTitlebars;
}

namespace
{

QJsonObject mergeObjects(const QJsonObject &base, const QJsonObject &over)
{
    QJsonObject out = base;
    for (auto it = over.begin(); it != over.end(); ++it) {
        const QJsonValue current = out.value(it.key());
        if (current.isObject() && it.value().isObject()) {
            out.insert(it.key(), mergeObjects(current.toObject(), it.value().toObject()));
        } else {
            out.insert(it.key(), it.value());
        }
    }
    return out;
}

qreal clamped(qreal value, qreal low, qreal high)
{
    return value < low ? low : value > high ? high : value;
}

QColor mixed(const QColor &a, const QColor &b, qreal t)
{
    const auto channel = [t](int first, int second) {
        return qRound(first * (1.0 - t) + second * t);
    };
    return QColor(channel(a.red(), b.red()), channel(a.green(), b.green()),
                  channel(a.blue(), b.blue()), channel(a.alpha(), b.alpha()));
}

QColor lightened(const QColor &c, qreal t)
{
    const auto channel = [t](int value) {
        return qRound(value + (255 - value) * t);
    };
    return QColor(channel(c.red()), channel(c.green()), channel(c.blue()), c.alpha());
}

QColor darkened(const QColor &c, qreal t)
{
    const auto channel = [t](int value) {
        return qRound(value * (1.0 - t));
    };
    return QColor(channel(c.red()), channel(c.green()), channel(c.blue()), c.alpha());
}

QColor withAlpha(const QColor &c, qreal alpha)
{
    QColor out = c;
    out.setAlpha(qRound(clamped(alpha, 0.0, 1.0) * 255.0));
    return out;
}

/// White or black, whichever reads on `c` (COL-002: "чёрный или белый текст
/// по яркости фона").
QColor contrasting(const QColor &c)
{
    const qreal luma = (0.299 * c.red() + 0.587 * c.green() + 0.114 * c.blue()) / 255.0;
    return luma < 0.5 ? QColor(Qt::white) : QColor(Qt::black);
}

bool isColourLiteral(const QString &text)
{
    static const QRegularExpression re(u"^#(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$"_s);
    return re.match(text).hasMatch();
}

struct Value {
    enum class Kind { Number, Colour, Boolean };

    Kind kind = Kind::Number;
    qreal number = 0.0;
    QColor colour;
    bool boolean = false;

    static Value ofNumber(qreal n)
    {
        Value v;
        v.kind = Kind::Number;
        v.number = n;
        return v;
    }
    static Value ofColour(const QColor &c)
    {
        Value v;
        v.kind = Kind::Colour;
        v.colour = c;
        return v;
    }
    static Value ofBoolean(bool b)
    {
        Value v;
        v.kind = Kind::Boolean;
        v.boolean = b;
        return v;
    }
};

class Evaluator;

class Expression
{
public:
    virtual ~Expression() = default;
    virtual Value evaluate(Evaluator &evaluator) const = 0;
};

using ExpressionPtr = std::shared_ptr<const Expression>;

/// Everything a formula can see: the inputs and the other derived colours.
class Evaluator
{
public:
    Evaluator(const QMap<QString, Value> &inputs, const QMap<QString, ExpressionPtr> &derived)
        : m_inputs(inputs)
        , m_derived(derived)
    {
    }

    Value input(const QString &name) const
    {
        return m_inputs.value(name);
    }
    bool hasInput(const QString &name) const
    {
        return m_inputs.contains(name);
    }
    bool hasDerived(const QString &name) const
    {
        return m_derived.contains(name);
    }

    /// Another derived colour, worked out once; a cycle is an error.
    Value derived(const QString &name)
    {
        if (m_values.contains(name)) {
            return m_values.value(name);
        }
        const int seen = m_visiting.indexOf(name);
        if (seen >= 0) {
            QStringList chain = m_visiting.mid(seen);
            chain.append(name);
            fail(u"cycle: %1"_s.arg(chain.join(u" -> "_s)));
            return {};
        }
        const auto expression = m_derived.value(name);
        m_visiting.append(name);
        Value value = expression->evaluate(*this);
        m_visiting.removeLast();
        if (!failed()) {
            // A colour may be written as a number instead of a formula
            // (COL-002): 0xRRGGBB.
            if (value.kind == Value::Kind::Number) {
                value = Value::ofColour(QColor::fromRgb(static_cast<QRgb>(qRound64(value.number))));
            }
            m_values.insert(name, value);
        }
        return value;
    }

    bool failed() const
    {
        return !m_error.isEmpty();
    }
    QString error() const
    {
        return m_error;
    }
    void fail(const QString &message)
    {
        if (m_error.isEmpty()) {
            m_error = message;
        }
    }
    void setCurrent(const QString &name)
    {
        m_current = name;
    }
    QString current() const
    {
        return m_current;
    }

private:
    QMap<QString, Value> m_inputs;
    const QMap<QString, ExpressionPtr> &m_derived;
    QMap<QString, Value> m_values;
    QStringList m_visiting;
    QString m_current;
    QString m_error;
};

/// A formula is parsed as it is read: a broken one is known before the first
/// colour is worked out, and the error names the colour.
class NumberNode;
class ColourNode;
class ReferenceNode;
class CallNode;
class TernaryNode;

class Parser
{
public:
    Parser(const QString &text, const QString &name)
        : m_text(text)
        , m_name(name)
    {
    }

    ExpressionPtr parse()
    {
        const ExpressionPtr expression = parseExpression();
        skipSpace();
        if (m_error.isEmpty() && m_pos < m_text.size()) {
            fail(u"unexpected '%1'"_s.arg(m_text.mid(m_pos)));
        }
        return m_error.isEmpty() ? expression : nullptr;
    }

    QString error() const
    {
        return m_error;
    }

private:
    void fail(const QString &message)
    {
        if (m_error.isEmpty()) {
            m_error = u"colour '%1': %2"_s.arg(m_name, message);
        }
    }

    void skipSpace()
    {
        while (m_pos < m_text.size() && m_text.at(m_pos).isSpace()) {
            ++m_pos;
        }
    }

    QChar peek()
    {
        skipSpace();
        return m_pos < m_text.size() ? m_text.at(m_pos) : QChar();
    }

    bool take(QChar expected)
    {
        if (peek() == expected) {
            ++m_pos;
            return true;
        }
        return false;
    }

    ExpressionPtr parseExpression();
    ExpressionPtr parsePrimary();

    QString m_text;
    QString m_name;
    int m_pos = 0;
    QString m_error;
};

} // namespace
} // namespace Pingwin

namespace Pingwin
{
namespace
{

class NumberNode : public Expression
{
public:
    explicit NumberNode(qreal value)
        : m_value(value)
    {
    }
    Value evaluate(Evaluator &) const override
    {
        return Value::ofNumber(m_value);
    }

private:
    qreal m_value;
};

class ColourNode : public Expression
{
public:
    explicit ColourNode(const QColor &colour)
        : m_colour(colour)
    {
    }
    Value evaluate(Evaluator &) const override
    {
        return Value::ofColour(m_colour);
    }

private:
    QColor m_colour;
};

class ReferenceNode : public Expression
{
public:
    explicit ReferenceNode(const QString &name)
        : m_name(name)
    {
    }
    Value evaluate(Evaluator &evaluator) const override
    {
        if (evaluator.hasInput(m_name)) {
            return evaluator.input(m_name);
        }
        if (evaluator.hasDerived(m_name)) {
            return evaluator.derived(m_name);
        }
        evaluator.fail(u"colour '%1': unknown name '%2'"_s.arg(evaluator.current(), m_name));
        return {};
    }

private:
    QString m_name;
};

bool wantColour(Evaluator &evaluator, const QString &function, int index, const Value &value, QColor &out)
{
    if (value.kind != Value::Kind::Colour) {
        evaluator.fail(u"colour '%1': %2() wants a colour as argument %3"_s.arg(evaluator.current(), function, QString::number(index)));
        return false;
    }
    out = value.colour;
    return true;
}

bool wantNumber(Evaluator &evaluator, const QString &function, int index, const Value &value, qreal &out)
{
    if (value.kind != Value::Kind::Number) {
        evaluator.fail(u"colour '%1': %2() wants a number as argument %3"_s.arg(evaluator.current(), function, QString::number(index)));
        return false;
    }
    out = value.number;
    return true;
}

class CallNode : public Expression
{
public:
    CallNode(const QString &name, QList<ExpressionPtr> arguments)
        : m_name(name)
        , m_arguments(std::move(arguments))
    {
    }

    Value evaluate(Evaluator &evaluator) const override
    {
        static const QMap<QString, int> arity{
            {u"mix"_s, 3},
            {u"lighten"_s, 2},
            {u"darken"_s, 2},
            {u"alpha"_s, 2},
            {u"contrast"_s, 1},
        };
        if (!arity.contains(m_name)) {
            evaluator.fail(u"colour '%1': unknown function '%2()'"_s.arg(evaluator.current(), m_name));
            return {};
        }
        if (m_arguments.size() != arity.value(m_name)) {
            evaluator.fail(u"colour '%1': %2() takes %3 arguments, not %4"_s
                               .arg(evaluator.current(), m_name, QString::number(arity.value(m_name)), QString::number(m_arguments.size())));
            return {};
        }
        QList<Value> values;
        for (const ExpressionPtr &argument : m_arguments) {
            values.append(argument->evaluate(evaluator));
            if (evaluator.failed()) {
                return {};
            }
        }

        QColor first;
        QColor second;
        qreal number = 0.0;
        if (m_name == u"mix"_s) {
            if (!wantColour(evaluator, m_name, 1, values[0], first) || !wantColour(evaluator, m_name, 2, values[1], second)
                || !wantNumber(evaluator, m_name, 3, values[2], number)) {
                return {};
            }
            return Value::ofColour(mixed(first, second, clamped(number, 0.0, 1.0)));
        }
        if (m_name == u"lighten"_s || m_name == u"darken"_s) {
            if (!wantColour(evaluator, m_name, 1, values[0], first) || !wantNumber(evaluator, m_name, 2, values[1], number)) {
                return {};
            }
            return Value::ofColour(m_name == u"lighten"_s ? lightened(first, clamped(number, 0.0, 1.0)) : darkened(first, clamped(number, 0.0, 1.0)));
        }
        if (m_name == u"alpha"_s) {
            if (!wantColour(evaluator, m_name, 1, values[0], first) || !wantNumber(evaluator, m_name, 2, values[1], number)) {
                return {};
            }
            return Value::ofColour(withAlpha(first, number));
        }
        // contrast
        if (!wantColour(evaluator, m_name, 1, values[0], first)) {
            return {};
        }
        return Value::ofColour(contrasting(first));
    }

private:
    QString m_name;
    QList<ExpressionPtr> m_arguments;
};

class TernaryNode : public Expression
{
public:
    TernaryNode(ExpressionPtr condition, ExpressionPtr whenTrue, ExpressionPtr whenFalse)
        : m_condition(std::move(condition))
        , m_whenTrue(std::move(whenTrue))
        , m_whenFalse(std::move(whenFalse))
    {
    }

    Value evaluate(Evaluator &evaluator) const override
    {
        const Value condition = m_condition->evaluate(evaluator);
        if (evaluator.failed()) {
            return {};
        }
        if (condition.kind != Value::Kind::Boolean) {
            evaluator.fail(u"colour '%1': the condition of '? :' must be a boolean input (transparency, dark, accentOn.start, ...)"_s
                               .arg(evaluator.current()));
            return {};
        }
        return condition.boolean ? m_whenTrue->evaluate(evaluator) : m_whenFalse->evaluate(evaluator);
    }

private:
    ExpressionPtr m_condition;
    ExpressionPtr m_whenTrue;
    ExpressionPtr m_whenFalse;
};

ExpressionPtr Parser::parseExpression()
{
    ExpressionPtr condition = parsePrimary();
    if (!condition || !m_error.isEmpty()) {
        return nullptr;
    }
    if (peek() == QLatin1Char('?')) {
        ++m_pos; // the '?'
        ExpressionPtr whenTrue = parseExpression();
        if (!whenTrue) {
            return nullptr;
        }
        if (!take(QLatin1Char(':'))) {
            fail(u"'?' without ':'"_s);
            return nullptr;
        }
        ExpressionPtr whenFalse = parseExpression();
        if (!whenFalse) {
            return nullptr;
        }
        return std::make_shared<TernaryNode>(condition, whenTrue, whenFalse);
    }
    return condition;
}

ExpressionPtr Parser::parsePrimary()
{
    const QChar c = peek();
    if (c.isNull()) {
        fail(u"the formula ends too early"_s);
        return nullptr;
    }
    if (c == QLatin1Char('(')) {
        ++m_pos;
        ExpressionPtr inner = parseExpression();
        if (inner && !take(QLatin1Char(')'))) {
            fail(u"missing ')'"_s);
            return nullptr;
        }
        return inner;
    }
    if (c == QLatin1Char('#')) {
        int end = m_pos + 1;
        while (end < m_text.size() && (m_text.at(end).isLetterOrNumber())) {
            ++end;
        }
        const QString literal = m_text.mid(m_pos, end - m_pos);
        if (!isColourLiteral(literal)) {
            fail(u"'%1' is not a colour (#rrggbb or #aarrggbb)"_s.arg(literal));
            return nullptr;
        }
        m_pos = end;
        return std::make_shared<ColourNode>(QColor(literal));
    }
    if (c.isDigit() || c == QLatin1Char('-') || c == QLatin1Char('.')) {
        static const QRegularExpression numberRe(u"^-?[0-9]+(?:\\.[0-9]+)?"_s);
        const auto match = numberRe.match(m_text.mid(m_pos));
        if (!match.hasMatch()) {
            fail(u"'%1' is not a number"_s.arg(m_text.mid(m_pos)));
            return nullptr;
        }
        m_pos += match.capturedLength();
        return std::make_shared<NumberNode>(match.captured().toDouble());
    }
    if (c.isLetter() || c == QLatin1Char('_')) {
        int end = m_pos;
        while (end < m_text.size() && (m_text.at(end).isLetterOrNumber() || m_text.at(end) == QLatin1Char('_') || m_text.at(end) == QLatin1Char('.'))) {
            ++end;
        }
        const QString name = m_text.mid(m_pos, end - m_pos);
        m_pos = end;
        if (peek() != QLatin1Char('(')) {
            return std::make_shared<ReferenceNode>(name);
        }
        ++m_pos; // the '('
        QList<ExpressionPtr> arguments;
        if (peek() == QLatin1Char(')')) {
            ++m_pos;
            return std::make_shared<CallNode>(name, arguments);
        }
        while (true) {
            ExpressionPtr argument = parseExpression();
            if (!argument) {
                return nullptr;
            }
            arguments.append(argument);
            if (take(QLatin1Char(','))) {
                continue;
            }
            if (take(QLatin1Char(')'))) {
                break;
            }
            fail(u"expected ',' or ')' in %1()"_s.arg(name));
            return nullptr;
        }
        return std::make_shared<CallNode>(name, arguments);
    }
    fail(u"unexpected '%1'"_s.arg(c));
    return nullptr;
}

} // namespace

ColourSet ColourSet::resolve(const QJsonObject &style, const QString &variant, const QString &mode, const ColourOverrides &overrides)
{
    ColourSet out;
    QJsonObject colourJson = style.value(u"colour"_s).toObject();
    if (colourJson.isEmpty()) {
        return out; // a style without colours: nothing to work out
    }
    const QJsonObject variantJson = style.value(u"variants"_s).toObject().value(variant).toObject();
    const QJsonObject modeJson = variantJson.value(u"modes"_s).toObject().value(mode).toObject();
    colourJson = mergeObjects(colourJson, variantJson.value(u"colour"_s).toObject());
    colourJson = mergeObjects(colourJson, modeJson.value(u"colour"_s).toObject());

    QColor accent(QStringLiteral("#0078d7"));
    qreal intensity = 0.6;
    bool transparency = true;
    bool accentOnStart = false;
    bool accentOnTaskbar = false;
    bool accentOnTitlebars = false;

    const auto readColour = [](const QJsonValue &value, QColor &target) {
        if (value.isString() && QColor(value.toString()).isValid()) {
            target = QColor(value.toString());
            return true;
        }
        if (value.isDouble()) {
            target = QColor::fromRgb(static_cast<QRgb>(qRound64(value.toDouble())));
            return true;
        }
        return false;
    };

    const QJsonObject inputsJson = colourJson.value(u"inputs"_s).toObject();
    if (inputsJson.contains(u"accent"_s) && !readColour(inputsJson.value(u"accent"_s), accent)) {
        out.m_error = u"colour: input 'accent' must be a colour (#rrggbb or #aarrggbb)"_s;
        return out;
    }
    if (inputsJson.contains(u"intensity"_s)) {
        if (!inputsJson.value(u"intensity"_s).isDouble()) {
            out.m_error = u"colour: input 'intensity' must be a number between 0 and 1"_s;
            return out;
        }
        intensity = inputsJson.value(u"intensity"_s).toDouble();
    }
    if (inputsJson.contains(u"transparency"_s)) {
        if (!inputsJson.value(u"transparency"_s).isBool()) {
            out.m_error = u"colour: input 'transparency' must be true or false"_s;
            return out;
        }
        transparency = inputsJson.value(u"transparency"_s).toBool();
    }
    const QJsonObject accentOnJson = inputsJson.value(u"accentOn"_s).toObject();
    const auto readAccentOn = [&accentOnJson](const char *key, bool &target) {
        const QJsonValue value = accentOnJson.value(QLatin1String(key));
        if (value.isBool()) {
            target = value.toBool();
        }
    };
    readAccentOn("start", accentOnStart);
    readAccentOn("taskbar", accentOnTaskbar);
    readAccentOn("titlebars", accentOnTitlebars);

    // The person's choice wins over the style's own inputs (COL-001).
    if (overrides.accent) {
        accent = *overrides.accent;
    }
    if (overrides.intensity) {
        intensity = *overrides.intensity;
    }
    if (overrides.transparency) {
        transparency = *overrides.transparency;
    }
    if (overrides.accentOnStart) {
        accentOnStart = *overrides.accentOnStart;
    }
    if (overrides.accentOnTaskbar) {
        accentOnTaskbar = *overrides.accentOnTaskbar;
    }
    if (overrides.accentOnTitlebars) {
        accentOnTitlebars = *overrides.accentOnTitlebars;
    }

    QMap<QString, Value> inputs;
    inputs.insert(u"accent"_s, Value::ofColour(accent));
    inputs.insert(u"intensity"_s, Value::ofNumber(clamped(intensity, 0.0, 1.0)));
    inputs.insert(u"transparency"_s, Value::ofBoolean(transparency));
    inputs.insert(u"dark"_s, Value::ofBoolean(mode == QLatin1String("dark")));
    inputs.insert(u"accentOn.start"_s, Value::ofBoolean(accentOnStart));
    inputs.insert(u"accentOn.taskbar"_s, Value::ofBoolean(accentOnTaskbar));
    inputs.insert(u"accentOn.titlebars"_s, Value::ofBoolean(accentOnTitlebars));

    // The inputs the colours were worked out from, for the windows that show
    // and change them (T32) - the formulas only take QML no further.
    out.m_inputs.insert(u"accent"_s, accent);
    out.m_inputs.insert(u"intensity"_s, clamped(intensity, 0.0, 1.0));
    out.m_inputs.insert(u"transparency"_s, transparency);
    out.m_inputs.insert(u"accentOn.start"_s, accentOnStart);
    out.m_inputs.insert(u"accentOn.taskbar"_s, accentOnTaskbar);
    out.m_inputs.insert(u"accentOn.titlebars"_s, accentOnTitlebars);

    const QJsonObject derivedJson = colourJson.value(u"derived"_s).toObject();
    QMap<QString, ExpressionPtr> parsed;
    for (auto it = derivedJson.begin(); it != derivedJson.end(); ++it) {
        const QString name = it.key();
        if (it.value().isDouble()) {
            parsed.insert(name, std::make_shared<NumberNode>(it.value().toDouble()));
            continue;
        }
        if (!it.value().isString()) {
            out.m_error = u"colour '%1': must be a formula (text) or a number"_s.arg(name);
            return out;
        }
        Parser parser(it.value().toString(), name);
        const ExpressionPtr expression = parser.parse();
        if (!expression) {
            out.m_error = parser.error();
            return out;
        }
        parsed.insert(name, expression);
    }

    Evaluator evaluator(inputs, parsed);
    for (const QString &name : parsed.keys()) {
        evaluator.setCurrent(name);
        const Value value = evaluator.derived(name);
        if (evaluator.failed()) {
            out.m_error = evaluator.error();
            return out;
        }
        if (value.kind != Value::Kind::Colour) {
            out.m_error = u"colour '%1': a formula must give a colour, not a true/false"_s.arg(name);
            return out;
        }
        out.m_colours.insert(name, value.colour);
    }
    return out;
}

ColourSet ColourSet::load(const StyleInfo &info, const ColourOverrides &overrides)
{
    if (info.family.isEmpty()) {
        return {};
    }
    return resolve(loadStyleDescription(info.family), info.variant, info.mode, overrides);
}

QColor ColourSet::colour(const QString &name) const
{
    return m_colours.value(name);
}

QVariantMap ColourSet::colourMap() const
{
    QVariantMap map;
    for (auto it = m_colours.begin(); it != m_colours.end(); ++it) {
        const QColor &colour = it.value();
        map.insert(it.key(), colour.alpha() == 255 ? colour.name(QColor::HexRgb) : colour.name(QColor::HexArgb));
    }
    return map;
}

} // namespace Pingwin
