/*
    SPDX-FileCopyrightText: 2026 AeroShell

    SPDX-License-Identifier: GPL-2.0-or-later

    Snap Assist (T57): when a window is snapped to the left or the right half
    of the screen, Windows fills the other half with thumbnails of the windows
    that could go there; a click puts the chosen window next to the snapped one,
    Escape or a click anywhere else closes the offer. KWin 6.8 does the snapping
    itself (edges, corners, the preview outline and Win+arrow) but knows no
    Snap Assist, so this is a C++ effect of our own.

    It cannot be a scripted effect: a script has no painter, and a scripted QML
    effect (SceneEffect) replaces the whole scene, which would hide the window
    that was just snapped and the panel with it. Painting in paintScreen - the
    screen first, then the offer on top of it, the way KWin's thumbnailaside
    draws its thumbnails - keeps the screen exactly as it is.

    styles/10.json and styles/11.json enable it (Windows 7 and XP have no Snap
    Assist: 7's snap preview comes from AeroThemePlasma's SMOD Snap effect, XP
    has no snapping at all).
*/

#pragma once

#include "effect/effect.h"
#include "effect/effectwindow.h"

#include <QElapsedTimer>

#include <memory>
#include <QList>
#include <QString>

class QKeyEvent;

namespace KWin
{

class GLTexture;
class LogicalOutput;
class Region;
class RenderTarget;
class RenderViewport;

class SnapAssistEffect : public Effect
{
    Q_OBJECT

public:
    SnapAssistEffect();
    ~SnapAssistEffect() override;

    static bool supported();

    void reconfigure(ReconfigureFlags flags) override;
    int requestedEffectChainPosition() const override;
    bool paintScreen(const RenderTarget &renderTarget, const RenderViewport &viewport, int mask,
                     const Region &deviceRegion, LogicalOutput *screen) override;
    void pointerMotion(PointerMotionEvent *event) override;
    void pointerButton(PointerButtonEvent *event) override;
    void grabbedKeyboardEvent(QKeyEvent *event) override;

private:
    // One offered window: the cell it owns on the panel, the picture inside
    // it and the caption below the picture.
    struct Offer {
        EffectWindow *window = nullptr;
        Rect cell;
        Rect picture;
        Rect caption;
        std::shared_ptr<GLTexture> captionTexture;
        // Whether this effect hid the window for the offer (a window already
        // hidden, by show desktop, is left as it was).
        bool weHid = false;
    };

    void manage(EffectWindow *window);
    void windowDeleted(EffectWindow *window);
    // Tiling to a half is the trigger; everything else leaves the offer alone.
    void maybeOffer(EffectWindow *window);
    void offerFor(EffectWindow *window, QuickTileMode side);
    void close();
    void layout();
    void place(int index);
    int offerAt(const QPointF &position) const;
    void paintPanel(const RenderTarget &renderTarget, const RenderViewport &viewport);
    void paintOffers(const RenderTarget &renderTarget, const RenderViewport &viewport);
    void paintRoundedRect(const RenderTarget &renderTarget, const RenderViewport &viewport,
                          const Rect &rect, int radius, const QColor &colour);
    void paintTexture(const RenderTarget &renderTarget, const RenderViewport &viewport,
                      const Rect &rect, GLTexture *texture);
    void buildCaption(Offer &offer, qreal scale);
    QColor veilColour() const;
    QColor borderColour() const;
    bool isDarkMode() const;

    QString m_style = QStringLiteral("10");
    bool m_active = false;
    // The window that was snapped and the half it went to; the offer fills the
    // other one.
    EffectWindow *m_snapped = nullptr;
    QuickTileMode m_side = QuickTileFlag::None;
    QList<Offer> m_offers;
    // The offer's panel, in logical pixels.
    Rect m_panel;
    int m_hover = -1;
    // Whether the keyboard grab is ours: ungrabKeyboard() clears whatever
    // effect holds it, so it must only be called when we took it.
    bool m_keyboardGrabbed = false;
    // A window the person picked here is tiled by place(); its own tiling is
    // not a reason to offer Snap Assist again (Windows does not loop).
    EffectWindow *m_placed = nullptr;
    QElapsedTimer m_placedAt;
};

} // namespace KWin
