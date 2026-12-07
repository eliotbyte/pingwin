// SPDX-License-Identifier: LGPL-2.1-or-later

#pragma once

#include <QColor>
#include <QObject>
#include <QVariantList>
#include <QVariantMap>

#include "aeroshellstyle_export.h"
#include "colour.h"
#include "style.h"

/**
 * What the window "Colour" shows and changes (T32, COL-007): the colour inputs
 * of the style as they are in force - the style's own, or the person's choice
 * in aeroshellrc [Colour] - and the samples and previews of the three
 * Windows' faces of that window.
 *
 * Every change is written at once through the same path as
 * "aeroshell-style colour" (writeColourChoice), and the shell's Style watches
 * the file and recolours without a restart (COL-004). The classic faces (XP,
 * 7) keep the inputs the window opened with, so their Cancel puts them back;
 * 10 and 11 have no Cancel, as in Windows.
 */
class AEROSHELLSTYLE_EXPORT ColourWindow : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString family READ family NOTIFY changed)
    Q_PROPERTY(bool dark READ dark NOTIFY changed)
    Q_PROPERTY(bool classic READ classic NOTIFY changed)
    // The inputs in force, as the window shows them.
    Q_PROPERTY(QString accent READ accent NOTIFY changed)
    Q_PROPERTY(qreal intensity READ intensity NOTIFY changed)
    Q_PROPERTY(bool transparency READ transparency NOTIFY changed)
    Q_PROPERTY(bool accentOnStart READ accentOnStart NOTIFY changed)
    // True when aeroshellrc [Colour] names an accent, i.e. the accent on
    // screen is the person's and not the style's own (XP's list shows the
    // installed scheme until a colour of one's own is chosen).
    Q_PROPERTY(bool accentChosen READ accentChosen NOTIFY changed)
    Q_PROPERTY(bool error READ hasError NOTIFY changed)
    Q_PROPERTY(QString errorText READ errorText NOTIFY changed)
    // Windows 7's sixteen samples and 10's forty-eight, measured from the
    // reference Windows (see the report); the same numbers in every style, as
    // the window is Windows' own window.
    Q_PROPERTY(QVariantList samplesSeven READ samplesSeven CONSTANT)
    Q_PROPERTY(QVariantList samplesTen READ samplesTen CONSTANT)

public:
    explicit ColourWindow(QObject *parent = nullptr);

    QString family() const;
    bool dark() const;
    bool classic() const;

    QString accent() const;
    qreal intensity() const;
    bool transparency() const;
    bool accentOnStart() const;
    bool accentChosen() const;
    bool hasError() const;
    QString errorText() const;

    QVariantList samplesSeven() const;
    QVariantList samplesTen() const;

    /// Every setter writes the whole choice at once (COL-004).
    void setAccent(const QString &accent);
    void setIntensity(qreal intensity);
    void setTransparency(bool transparency);
    /// Windows' one box covers the Start menu, the taskbar and the
    /// notification centre; the two inputs stay separate for the formulas.
    void setAccentOnStart(bool on);
    Q_INVOKABLE void setAccentColour(const QString &accent);
    Q_INVOKABLE void setAccentFromHsv(int hue, int saturation, int brightness);
    Q_INVOKABLE void setAccentFromWallpaper();
    /// Windows 7's "Save changes" and XP's OK: nothing to write (every change
    /// is written already), the window only stops reverting it.
    Q_INVOKABLE void keep();
    /// Cancel: the inputs as they were when the window opened.
    Q_INVOKABLE void revert();
    /// Back to the style's own inputs.
    Q_INVOKABLE void resetToStyle();

Q_SIGNALS:
    void changed();

private:
    void write();
    void sync();

    Aeroshell::ColourOverrides m_opened;   // what aeroshellrc held at opening
    Aeroshell::ColourOverrides m_choice;   // what the window has written
    QString m_accent;
    qreal m_intensity = 0.6;
    bool m_transparency = true;
    bool m_accentOnStart = false;
    bool m_accentChosen = false;
    QString m_error;
};
