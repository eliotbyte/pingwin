/*
    SPDX-FileCopyrightText: 2026 AeroShell

    SPDX-License-Identifier: GPL-2.0-or-later

    Windows XP's minimize animation (T55).

    XP has no Aero glass to squash: when a window is minimized Windows draws
    the window's title bar as a thin dark outline and shrinks it into the
    window's taskbar button (DrawAnimatedRects - "the title bar flies to the
    button"), and the same outline grows back out of the button when the window
    is restored. A scripted effect cannot paint that outline (it has no painter
    and no timer), so this is a small C++ effect of our own.

    It paints the outline itself, in paintScreen: four thin rectangles drawn
    with KWin's own GL helpers after the screen's windows are painted, the way
    KWin's "show paint" effect draws. A first take (T55 round 1) used KWin's
    shared `Workspace::outline()` instead - the rounded frame of the window
    switcher - and had to drive its geometry 60 times a second. That window is
    a QML window of KWin's: with rapid geometry changes on this stand it lagged
    behind the animation and drifted to the screen's top-left corner, so the
    contour never reached the button. Owning the geometry removes both the lag
    and the dependency on a window whose geometry only KWin knows how to move.

    The window itself is not animated here: on minimize it is gone at once (as
    in XP, where only the outline moves), and on restore the style's scripted
    effect (aeroshell-windowanim, "xp" numbers) keeps the window invisible with
    an opacity curve until the outline has reached its frame.

    styles/xp.json enables this effect; Windows 7 and later use the scripted
    effect instead and never load it.
*/

#pragma once

#include "effect/effect.h"
#include "effect/effectwindow.h"

#include <QSet>
#include <QString>

class QVariantAnimation;

namespace KWin
{

class LogicalOutput;
class Region;
class RenderTarget;
class RenderViewport;

class XpOutlineEffect : public Effect
{
    Q_OBJECT

public:
    XpOutlineEffect();
    ~XpOutlineEffect() override;

    static bool supported();

    void reconfigure(ReconfigureFlags flags) override;
    int requestedEffectChainPosition() const override;
    bool paintScreen(const RenderTarget &renderTarget, const RenderViewport &viewport, int mask,
                     const Region &deviceRegion, LogicalOutput *screen) override;

private:
    void manage(EffectWindow *window);
    void animateOutline(EffectWindow *window, bool minimizing);
    bool isPlainWindow(EffectWindow *window) const;
    void paintOutline(const RenderTarget &renderTarget, const RenderViewport &viewport);

    QVariantAnimation *m_animation = nullptr;
    // The outline as it is drawn now, in the compositor's logical pixels; an
    // empty rectangle means "nothing to draw".
    Rect m_rect;
};

inline int XpOutlineEffect::requestedEffectChainPosition() const
{
    return 30;
}

} // namespace KWin
