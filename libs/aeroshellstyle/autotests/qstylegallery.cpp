// SPDX-License-Identifier: LGPL-2.1-or-later

// Draws the pilot controls with the aeroshell Qt style and saves a PNG.
// Run it once per scale factor:
//
//   QT_SCALE_FACTOR=1.5 QT_QPA_PLATFORM=offscreen
//   AEROSHELL_STYLE=xp/blue/light AEROSHELL_STYLES_DIR=../../styles
//   aeroshellstyle-gallery --out gallery-150.png

#include <QApplication>
#include <QCommandLineParser>
#include <QFontMetrics>
#include <QPainter>
#include <QStyle>
#include <QStyleFactory>
#include <QStyleOptionButton>
#include <QStyleOptionSlider>
#include <QTimer>
#include <QWidget>

using namespace Qt::StringLiterals;

class Gallery : public QWidget
{
public:
    explicit Gallery(QWidget *parent = nullptr)
        : QWidget(parent)
    {
        setAttribute(Qt::WA_OpaquePaintEvent);
        resize(800, 480);
    }

protected:
    void paintEvent(QPaintEvent *) override
    {
        QPainter p(this);
        p.fillRect(rect(), QColor(QStringLiteral("#ece9d8")));
        p.setPen(QColor(QStringLiteral("#1f2a44")));

        QFont title = font();
        title.setPointSizeF(title.pointSizeF() * 1.3);
        title.setBold(true);
        p.setFont(title);
        p.drawText(QPointF(32, 34), u"aeroshell Qt style — pilot"_s);

        QFont small = font();
        small.setPointSizeF(small.pointSizeF() * 0.85);
        p.setFont(small);
        p.drawText(QPointF(32, 55),
                   u"scale %1 %, style %2"_s.arg(qRound(devicePixelRatioF() * 100)).arg(style()->objectName()));

        p.setFont(font());
        const QStringList states{u"Normal"_s, u"Hover"_s, u"Default"_s, u"Pressed"_s, u"Disabled"_s};
        int x = 32;
        for (int i = 0; i < states.size(); ++i) {
            drawButton(p, QRect(x, 82, 130, 23), states.at(i), i);
            p.setPen(QColor(QStringLiteral("#39435a")));
            p.drawText(QRect(x, 110, 130, 20), Qt::AlignHCenter, states.at(i));
            x += 140;
        }

        drawScrollBars(p);

        p.setPen(QColor(QStringLiteral("#39435a")));
        p.drawText(QPointF(32, 462), u"thin lines are whole physical pixels; gradient and radius are vector"_s);
    }

private:
    void drawButton(QPainter &p, const QRect &rect, const QString &text, int state)
    {
        QStyleOptionButton opt;
        opt.initFrom(this);
        opt.rect = rect;
        opt.text = text == u"Default"_s ? u"OK"_s : u"Cancel"_s;
        opt.fontMetrics = QFontMetrics(font());
        opt.iconSize = QSize(16, 16);
        opt.state = QStyle::State_Enabled | QStyle::State_Active | QStyle::State_Raised;
        if (state == 2) {
            opt.features |= QStyleOptionButton::DefaultButton;
        } else if (state == 1) {
            opt.state |= QStyle::State_MouseOver;
        } else if (state == 3) {
            opt.state |= QStyle::State_Sunken;
        } else if (state == 4) {
            opt.state = QStyle::State_None;
        }
        opt.palette.setColor(QPalette::ButtonText, state == 4 ? QColor(QStringLiteral("#a1a192")) : QColor(Qt::black));

        style()->drawControl(QStyle::CE_PushButtonBevel, &opt, &p, this);
        style()->drawControl(QStyle::CE_PushButtonLabel, &opt, &p, this);
    }

    void drawScrollBars(QPainter &p)
    {
        p.setPen(QColor(QStringLiteral("#39435a")));
        p.drawText(QPointF(32, 158), u"Vertical"_s);

        drawScrollBar(p, QRect(32, 170, 17, 200), Qt::Vertical, 0);
        drawScrollBar(p, QRect(70, 170, 17, 200), Qt::Vertical, 1);
        drawScrollBar(p, QRect(108, 170, 17, 200), Qt::Vertical, 2);

        p.drawText(QPointF(150, 158), u"Horizontal"_s);
        drawScrollBar(p, QRect(150, 170, 280, 17), Qt::Horizontal, 0);
        drawScrollBar(p, QRect(150, 200, 280, 17), Qt::Horizontal, 1);
        drawScrollBar(p, QRect(150, 230, 280, 17), Qt::Horizontal, 2);

        p.setPen(QColor(QStringLiteral("#39435a")));
        p.drawText(QPointF(32, 420), u"normal / hover / pressed"_s);
    }

    void drawScrollBar(QPainter &p, const QRect &rect, Qt::Orientation orientation, int state)
    {
        QStyleOptionSlider opt;
        opt.initFrom(this);
        opt.rect = rect;
        opt.orientation = orientation;
        opt.minimum = 0;
        opt.maximum = 100;
        opt.pageStep = 20;
        opt.singleStep = 1;
        opt.sliderPosition = 35;
        opt.sliderValue = 35;
        opt.upsideDown = false;
        opt.subControls = QStyle::SC_All;
        opt.activeSubControls = QStyle::SC_ScrollBarSlider;
        opt.state = QStyle::State_Enabled | QStyle::State_Active;
        if (state == 1) {
            opt.state |= QStyle::State_MouseOver;
        } else if (state == 2) {
            opt.state |= QStyle::State_Sunken;
        }

        style()->drawComplexControl(QStyle::CC_ScrollBar, &opt, &p, this);
    }
};

int main(int argc, char **argv)
{
    QApplication app(argc, argv);
    QCommandLineParser parser;
    parser.addOption({u"out"_s, u"PNG file to write"_s, u"file"_s, u"gallery.png"_s});
    parser.addOption({u"hold"_s, u"Keep the window open this many seconds"_s, u"seconds"_s, u"0"_s});
    parser.process(app);

    QStyle *style = QStyleFactory::create(u"aeroshell"_s);
    if (!style) {
        qCritical("The aeroshell style plugin was not found (QT_PLUGIN_PATH / QT_STYLE_OVERRIDE).");
        return 1;
    }
    app.setStyle(style);

    Gallery gallery;
    gallery.show();
    app.processEvents();

    const QString out = parser.value(u"out"_s);
    if (!gallery.grab().save(out)) {
        qCritical("Could not write %s", qPrintable(out));
        return 1;
    }
    qInfo("wrote %s at %d %%", qPrintable(out), qRound(gallery.devicePixelRatioF() * 100));

    const int hold = parser.value(u"hold"_s).toInt();
    if (hold > 0) {
        QTimer::singleShot(hold * 1000, &app, &QCoreApplication::quit);
        return app.exec();
    }
    return 0;
}
