// SPDX-License-Identifier: LGPL-2.1-or-later

// QStyle::SH_UnderlineShortcut: Windows hides the mnemonic underlines until
// the keyboard is in use.  A widget test, because it needs a QApplication and
// real windows (menus are windows of their own).

#include <QApplication>
#include <QWidget>
#include <QTest>

#include "aeroshellproxystyle.h"

using namespace Aeroshell;

class MnemonicsTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void underlineOnlyForTheKeyboard();
};

void MnemonicsTest::underlineOnlyForTheKeyboard()
{
    ProxyStyle style;
    QWidget window;
    window.resize(200, 100);
    window.show();
    QVERIFY(QTest::qWaitForWindowExposed(&window));

    // Without a widget (as Fusion asks by default) and for a window nobody
    // has touched: no underlines.
    QCOMPARE(style.styleHint(QStyle::SH_UnderlineShortcut), 0);
    QCOMPARE(style.styleHint(QStyle::SH_UnderlineShortcut, nullptr, &window), 0);

    // Alt underlines the mnemonics of that window, and of that one only.
    QTest::keyPress(&window, Qt::Key_Alt);
    QCOMPARE(style.styleHint(QStyle::SH_UnderlineShortcut, nullptr, &window), 1);
    QWidget other;
    other.resize(200, 100);
    other.show();
    QVERIFY(QTest::qWaitForWindowExposed(&other));
    QCOMPARE(style.styleHint(QStyle::SH_UnderlineShortcut, nullptr, &other), 0);

    // Alt released on its own: back to the quiet look.
    QTest::keyRelease(&window, Qt::Key_Alt);
    QCOMPARE(style.styleHint(QStyle::SH_UnderlineShortcut, nullptr, &window), 0);

    // The keyboard once more, then a click: the mouse wins.
    QTest::keyPress(&window, Qt::Key_Alt);
    QCOMPARE(style.styleHint(QStyle::SH_UnderlineShortcut, nullptr, &window), 1);
    QTest::mouseClick(&window, Qt::LeftButton);
    QCOMPARE(style.styleHint(QStyle::SH_UnderlineShortcut, nullptr, &window), 0);
    QTest::keyRelease(&window, Qt::Key_Alt);
}

QTEST_MAIN(MnemonicsTest)

#include "mnemonictest.moc"
