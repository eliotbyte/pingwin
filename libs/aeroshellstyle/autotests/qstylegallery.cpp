// SPDX-License-Identifier: LGPL-2.1-or-later

// Draws the pilot controls with the aeroshell Qt style and saves a PNG.
// Run it once per scale factor:
//
//   QT_SCALE_FACTOR=1.5 QT_QPA_PLATFORM=offscreen
//   AEROSHELL_STYLE=xp/blue/light AEROSHELL_STYLES_DIR=../../styles
//   aeroshellstyle-gallery --out gallery-150.png

#include <QApplication>
#include <QCheckBox>
#include <QComboBox>
#include <QHBoxLayout>
#include <QLineEdit>
#include <QListWidget>
#include <QMenu>
#include <QMenuBar>
#include <QProgressBar>
#include <QPushButton>
#include <QRadioButton>
#include <QSlider>
#include <QSpinBox>
#include <QTabWidget>
#include <QTableWidget>
#include <QToolBar>
#include <QVBoxLayout>
#include <QCommandLineParser>
#include <QFontMetrics>
#include <QPainter>
#include <QStyle>
#include <QStyleFactory>
#include <QAbstractSpinBox>
#include <QStyleOptionButton>
#include <QStyleOptionComboBox>
#include <QStyleOptionHeader>
#include <QStyleOptionProgressBar>
#include <QStyleOptionSlider>
#include <QStyleOptionSpinBox>
#include <QStyleOptionTab>
#include <QTimer>
#include <QWidget>

using namespace Qt::StringLiterals;

class WidgetDemo : public QWidget
{
public:
    explicit WidgetDemo(QWidget *parent = nullptr)
        : QWidget(parent)
    {
        setAutoFillBackground(true);
        resize(800, 500);
        auto *outer = new QVBoxLayout(this);
        outer->setContentsMargins(8, 8, 8, 8);

        auto *menu = new QMenuBar(this);
        auto *file = menu->addMenu(u"File"_s);
        file->addAction(u"Open"_s);
        file->addAction(u"Save"_s);
        menu->addMenu(u"Edit"_s);
        menu->addMenu(u"View"_s);
        outer->addWidget(menu);

        auto *tools = new QToolBar(this);
        tools->addAction(u"New"_s);
        tools->addAction(u"Open"_s);
        tools->addAction(u"Save"_s);
        tools->addSeparator();
        tools->addAction(u"Search"_s);
        tools->setToolButtonStyle(Qt::ToolButtonTextOnly);
        outer->addWidget(tools);

        auto *row = new QHBoxLayout;
        auto *left = new QVBoxLayout;
        auto *ok = new QPushButton(u"OK"_s, this);
        ok->setDefault(true);
        left->addWidget(ok);
        left->addWidget(new QPushButton(u"Cancel"_s, this));
        left->addWidget(new QCheckBox(u"Check box"_s, this));
        auto *radio = new QRadioButton(u"Radio button"_s, this);
        radio->setChecked(true);
        left->addWidget(radio);
        auto *edit = new QLineEdit(u"Typed text"_s, this);
        left->addWidget(edit);
        auto *combo = new QComboBox(this);
        combo->addItems({u"Choice"_s, u"Another"_s});
        left->addWidget(combo);
        auto *spin = new QSpinBox(this);
        spin->setValue(42);
        left->addWidget(spin);
        auto *slider = new QSlider(Qt::Horizontal, this);
        slider->setRange(0, 100);
        slider->setValue(60);
        left->addWidget(slider);
        auto *progress = new QProgressBar(this);
        progress->setValue(64);
        left->addWidget(progress);
        auto *disabled = new QPushButton(u"Disabled"_s, this);
        disabled->setEnabled(false);
        left->addWidget(disabled);
        row->addLayout(left, 1);

        auto *tabs = new QTabWidget(this);
        auto *list = new QListWidget(this);
        for (int i = 0; i < 40; ++i) {
            list->addItem(u"Item %1"_s.arg(i));
        }
        tabs->addTab(list, u"List"_s);
        auto *table = new QTableWidget(30, 2, this);
        table->setHorizontalHeaderLabels({u"Name"_s, u"Size"_s});
        for (int r = 0; r < 30; ++r) {
            table->setItem(r, 0, new QTableWidgetItem(u"file%1.txt"_s.arg(r)));
            table->setItem(r, 1, new QTableWidgetItem(u"%1 KB"_s.arg(r * 12)));
        }
        tabs->addTab(table, u"Files"_s);
        tabs->setCurrentIndex(1);
        row->addWidget(tabs, 2);

        outer->addLayout(row, 1);
    }
};

class Gallery : public QWidget
{
public:
    bool m_dark = qEnvironmentVariable("AEROSHELL_STYLE").endsWith(u"/dark"_s);
    QColor textColor() const { return m_dark ? QColor(QStringLiteral("#c8c6bc")) : QColor(QStringLiteral("#39435a")); }

    explicit Gallery(QWidget *parent = nullptr)
        : QWidget(parent)
    {
        setAttribute(Qt::WA_OpaquePaintEvent);
        resize(800, 500);
    }

protected:
    void paintEvent(QPaintEvent *) override
    {
        QPainter p(this);
        p.fillRect(rect(), m_dark ? QColor(QStringLiteral("#2b2b30")) : QColor(QStringLiteral("#ece9d8")));
        p.setPen(m_dark ? QColor(QStringLiteral("#f0efe8")) : QColor(QStringLiteral("#1f2a44")));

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
            p.setPen(textColor());
            p.drawText(QRect(x, 110, 130, 20), Qt::AlignHCenter, states.at(i));
            x += 140;
        }

        drawScrollBars(p);
        drawIndicators(p);
        drawMoreControls(p);

        p.setPen(textColor());
        p.drawText(QPointF(32, 482), u"thin lines are whole physical pixels; gradient and radius are vector"_s);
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
        opt.palette.setColor(QPalette::ButtonText, state == 4 ? QColor(QStringLiteral("#a1a192")) : (m_dark ? QColor(QStringLiteral("#f0efe8")) : QColor(Qt::black)));

        style()->drawControl(QStyle::CE_PushButtonBevel, &opt, &p, this);
        style()->drawControl(QStyle::CE_PushButtonLabel, &opt, &p, this);
    }

    void drawMoreControls(QPainter &p)
    {
        p.setPen(textColor());
        p.drawText(QPointF(430, 250), u"Field / combo / spin / tab / header / progress"_s);

        // Text field.
        QRect field(430, 260, 200, 21);
        QStyleOption opt;
        opt.initFrom(this);
        opt.rect = field;
        opt.state |= QStyle::State_Enabled;
        style()->drawPrimitive(QStyle::PE_PanelLineEdit, &opt, &p, this);
        p.setPen(m_dark ? QColor(QStringLiteral("#f0efe8")) : QColor(Qt::black));
        p.drawText(field.adjusted(4, 0, -4, 0), Qt::AlignVCenter, u"Typed text"_s);

        // Combo box.
        QStyleOptionComboBox combo;
        combo.initFrom(this);
        combo.rect = QRect(430, 290, 200, 21);
        combo.state |= QStyle::State_Enabled;
        combo.frame = true;
        combo.editable = false;
        combo.currentText = u"Choice"_s;
        style()->drawComplexControl(QStyle::CC_ComboBox, &combo, &p, this);
        p.setPen(m_dark ? QColor(QStringLiteral("#f0efe8")) : QColor(Qt::black));
        p.drawText(combo.rect.adjusted(4, 0, -20, 0), Qt::AlignVCenter, combo.currentText);

        // Spin box.
        QStyleOptionSpinBox spin;
        spin.initFrom(this);
        spin.rect = QRect(430, 320, 120, 21);
        spin.state |= QStyle::State_Enabled;
        spin.frame = true;
        spin.buttonSymbols = QAbstractSpinBox::UpDownArrows;
        style()->drawComplexControl(QStyle::CC_SpinBox, &spin, &p, this);
        p.setPen(m_dark ? QColor(QStringLiteral("#f0efe8")) : QColor(Qt::black));
        p.drawText(spin.rect.adjusted(4, 0, -20, 0), Qt::AlignVCenter, u"42"_s);

        // Tab.
        QStyleOptionTab tab;
        tab.initFrom(this);
        tab.rect = QRect(590, 352, 100, 24);
        tab.state |= QStyle::State_Enabled | QStyle::State_Selected;
        tab.shape = QTabBar::RoundedNorth;
        style()->drawControl(QStyle::CE_TabBarTabShape, &tab, &p, this);
        p.setPen(m_dark ? QColor(QStringLiteral("#f0efe8")) : QColor(Qt::black));
        p.drawText(tab.rect, Qt::AlignCenter, u"Tab"_s);

        // Header section.
        QStyleOptionHeader header;
        header.initFrom(this);
        header.rect = QRect(700, 352, 100, 20);
        header.state |= QStyle::State_Enabled;
        header.text = u"Name"_s;
        style()->drawControl(QStyle::CE_HeaderSection, &header, &p, this);
        p.setPen(m_dark ? QColor(QStringLiteral("#f0efe8")) : QColor(Qt::black));
        p.drawText(header.rect.adjusted(4, 0, -4, 0), Qt::AlignVCenter, header.text);

        // Progress bar.
        QStyleOptionProgressBar progress;
        progress.initFrom(this);
        progress.rect = QRect(430, 430, 220, 18);
        progress.state |= QStyle::State_Enabled | QStyle::State_Horizontal;
        progress.minimum = 0;
        progress.maximum = 100;
        progress.progress = 64;
        style()->drawControl(QStyle::CE_ProgressBarGroove, &progress, &p, this);
        style()->drawControl(QStyle::CE_ProgressBarContents, &progress, &p, this);

        // Tool buttons: normal, hot, pressed.
        for (int i = 0; i < 3; ++i) {
            QStyleOption tool;
            tool.initFrom(this);
            tool.rect = QRect(680 + i * 34, 430, 28, 28);
            tool.state |= QStyle::State_Enabled;
            if (i == 1) tool.state |= QStyle::State_MouseOver;
            if (i == 2) tool.state |= QStyle::State_Sunken;
            style()->drawPrimitive(QStyle::PE_PanelButtonTool, &tool, &p, this);
            p.setPen(QColor(QStringLiteral("#4d6185")));
            p.drawRect(tool.rect.center().x() - 4, tool.rect.center().y() - 4, 8, 8);
        }
    }

    void drawIndicators(QPainter &p)
    {
        p.setPen(textColor());
        p.drawText(QPointF(32, 390), u"Check boxes / radio buttons"_s);

        struct Item { const char *label; bool radio; int state; };
        const Item items[] = {
            {"off", false, 0},
            {"on", false, 1},
            {"hot", false, 2},
            {"off", true, 0},
            {"on", true, 1},
            {"hot", true, 2},
            {"disabled", false, 3},
        };
        int x = 32;
        for (const Item &item : items) {
            QStyleOptionButton opt;
            opt.initFrom(this);
            opt.rect = QRect(x, 400, 13, 13);
            opt.state = QStyle::State_Enabled | QStyle::State_Active;
            if (item.state == 1) {
                opt.state |= QStyle::State_On;
            } else if (item.state == 2) {
                opt.state |= QStyle::State_MouseOver;
            } else if (item.state == 3) {
                opt.state = QStyle::State_None;
            }
            style()->drawPrimitive(item.radio ? QStyle::PE_IndicatorRadioButton : QStyle::PE_IndicatorCheckBox, &opt, &p, this);
            p.setPen(textColor());
            p.drawText(QRect(x + 18, 398, 40, 18), Qt::AlignVCenter, QString::fromLatin1(item.label));
            x += 52;
        }
    }

    void drawScrollBars(QPainter &p)
    {
        p.setPen(textColor());
        p.drawText(QPointF(32, 158), u"Vertical"_s);

        drawScrollBar(p, QRect(32, 170, 17, 200), Qt::Vertical, 0);
        drawScrollBar(p, QRect(70, 170, 17, 200), Qt::Vertical, 1);
        drawScrollBar(p, QRect(108, 170, 17, 200), Qt::Vertical, 2);

        p.drawText(QPointF(150, 158), u"Horizontal"_s);
        drawScrollBar(p, QRect(150, 170, 280, 17), Qt::Horizontal, 0);
        drawScrollBar(p, QRect(150, 200, 280, 17), Qt::Horizontal, 1);
        drawScrollBar(p, QRect(150, 230, 280, 17), Qt::Horizontal, 2);

        p.setPen(textColor());
        p.drawText(QPointF(32, 378), u"normal / hover / pressed"_s);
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
    parser.addOption({u"widgets"_s, u"Show real Qt widgets instead of the painted gallery"_s});
    parser.addOption({u"menu"_s, u"Show a menu popup"_s});
    parser.addOption({u"hold"_s, u"Keep the window open this many seconds"_s, u"seconds"_s, u"0"_s});
    parser.process(app);

    QStyle *style = QStyleFactory::create(u"aeroshell"_s);
    if (!style) {
        qCritical("The aeroshell style plugin was not found (QT_PLUGIN_PATH / QT_STYLE_OVERRIDE).");
        return 1;
    }
    app.setStyle(style);

    const bool dark = qEnvironmentVariable("AEROSHELL_STYLE").endsWith(u"/dark"_s);
    QPalette palette;
    palette.setColor(QPalette::Window, dark ? QColor(QStringLiteral("#2b2b30")) : QColor(QStringLiteral("#ece9d8")));
    palette.setColor(QPalette::WindowText, dark ? QColor(QStringLiteral("#f0efe8")) : QColor(Qt::black));
    palette.setColor(QPalette::Base, dark ? QColor(QStringLiteral("#202226")) : QColor(Qt::white));
    palette.setColor(QPalette::Text, dark ? QColor(QStringLiteral("#f0efe8")) : QColor(Qt::black));
    palette.setColor(QPalette::Button, dark ? QColor(QStringLiteral("#3a3d45")) : QColor(QStringLiteral("#ece9d8")));
    palette.setColor(QPalette::ButtonText, dark ? QColor(QStringLiteral("#f0efe8")) : QColor(Qt::black));
    palette.setColor(QPalette::Highlight, QColor(QStringLiteral("#316ac5")));
    palette.setColor(QPalette::HighlightedText, QColor(Qt::white));
    app.setPalette(palette);

    if (parser.isSet(u"menu"_s)) {
        QMenu menu;
        menu.addAction(u"Open"_s);
        auto *checked = menu.addAction(u"Show hidden files"_s);
        checked->setCheckable(true);
        checked->setChecked(true);
        menu.addAction(u"Disabled action"_s)->setEnabled(false);
        menu.addSeparator();
        auto *sub = menu.addMenu(u"Send to"_s);
        sub->addAction(u"Desktop"_s);
        sub->addAction(u"Documents"_s);
        menu.adjustSize();
        menu.setActiveAction(checked);
        menu.show();
        app.processEvents();
        const QString out = parser.value(u"out"_s);
        if (!menu.grab().save(out)) {
            qCritical("Could not write %s", qPrintable(out));
            return 1;
        }
        qInfo("wrote %s at %d %%", qPrintable(out), qRound(menu.devicePixelRatioF() * 100));
        return 0;
    }

    const bool widgets = parser.isSet(u"widgets"_s);
    QWidget demo;
    if (widgets) {
        demo.setAutoFillBackground(true);
        demo.resize(800, 500);
        auto *outer = new QVBoxLayout(&demo);
        outer->setContentsMargins(8, 8, 8, 8);
        WidgetDemo *content = new WidgetDemo(&demo);
        outer->addWidget(content);
    } else {
        auto *gallery = new Gallery(&demo);
        gallery->setGeometry(0, 0, 800, 500);
    }
    demo.show();
    app.processEvents();

    const QString out = parser.value(u"out"_s);
    if (!demo.grab().save(out)) {
        qCritical("Could not write %s", qPrintable(out));
        return 1;
    }
    qInfo("wrote %s at %d %%", qPrintable(out), qRound(demo.devicePixelRatioF() * 100));

    const int hold = parser.value(u"hold"_s).toInt();
    if (hold > 0) {
        QTimer::singleShot(hold * 1000, &app, &QCoreApplication::quit);
        return app.exec();
    }
    return 0;
}
