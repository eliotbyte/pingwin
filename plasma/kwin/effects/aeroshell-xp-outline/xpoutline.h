/*
    SPDX-FileCopyrightText: 2026 AeroShell

    SPDX-License-Identifier: GPL-2.0-or-later

    Windows XP's minimize animation (T55).

    XP has no Aero glass to squash: when a window is minimized Windows draws
    the window's frame as an outline and shrinks it into the window's taskbar
    button (DrawAnimatedRects - "the title bar flies to the button"), and the
    same outline grows back out of the button when the window is restored. A
    scripted effect cannot paint that outline (it has no painter and no timer),
    so this is a small C++ effect around KWin's own outline, the one the window
    switcher uses: an internal window that draws a frame.

    The window itself is not animated here: on minimize it is gone at once (as
    in XP, where only the outline moves), and on restore the style's scripted
    effect (aeroshell-windowanim, "xp" numbers) keeps the window invisible with
    an opacity curve until the outline has reached its frame.

    KWin's outline is shown once and then kept alive for the whole session
    (see XP outline in AGENTS.md): `Outline::hide()` destroys the QML window
    behind it and `Outline::show()` never builds a new one, so an outline that
    is hidden can never be shown again. The animation is therefore this
    effect's own: a QVariantAnimation steps the outline's geometry 60 times a
    second, and the end of it empties the geometry, which takes the frame off
    the screen.

    styles/xp.json enables this effect; Windows 7 and later use the scripted
    effect instead and never load it.
*/

#pragma once

#include <effect/effect.h>
#include <effect/effectwindow.h>

#include <QSet>
#include <QString>

class QVariantAnimation;

namespace KWin
{

class XpOutlineEffect : public Effect
{
    Q_OBJECT

public:
    XpOutlineEffect();
    ~XpOutlineEffect() override;

    static bool supported();

    void reconfigure(ReconfigureFlags flags) override;
    int requestedEffectChainPosition() const override;

private:
    void manage(EffectWindow *window);
    void animateOutline(EffectWindow *window, bool minimizing);
    bool isPlainWindow(EffectWindow *window) const;

    QVariantAnimation *m_animation = nullptr;
    // The outline's window is made once; `Outline::hide()` would take it away
    // for good, so it is left active with an empty geometry between takes.
    bool m_shown = false;
};

inline int XpOutlineEffect::requestedEffectChainPosition() const
{
    return 30;
}

} // namespace KWin
