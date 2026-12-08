/*
    SPDX-FileCopyrightText: 2026 AeroShell

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "xpoutline.h"

#include <effect/effecthandler.h>
#include <outline.h>
#include <workspace.h>

#include <QEasingCurve>
#include <QTimer>
#include <QVariantAnimation>

#include <chrono>
#include <utility>

namespace KWin
{

namespace
{
// Windows that are not windows a person minimizes in the XP sense: the
// session's own furniture and the authentication agents, as T50's scripted
// effect has them.
const QSet<QString> s_blacklist{
    QStringLiteral("ksmserver ksmserver"),
    QStringLiteral("ksmserver-logout-greeter ksmserver-logout-greeter"),
    QStringLiteral("ksplashqml ksplashqml"),
    QStringLiteral("aeroshell-splash aeroshell-splash"),
    QStringLiteral("kscreenlocker_greet kscreenlocker_greet"),
};

// XP's own animation is quick: the frame is at the button in about 200 ms.
constexpr std::chrono::milliseconds s_duration{200};

// An EffectWindow has data slots of its own for effects (KWin's own start at
// 128); this one remembers that the window's minimize signal is connected.
constexpr int OutlineManagedRole = 250;

Rect lerp(const Rect &from, const Rect &to, qreal t)
{
    const auto mix = [t](int a, int b) {
        return a + qRound((b - a) * t);
    };
    return Rect(mix(from.x(), to.x()), mix(from.y(), to.y()),
                mix(from.width(), to.width()), mix(from.height(), to.height()));
}
} // namespace

XpOutlineEffect::XpOutlineEffect()
{
    connect(effects, &EffectsHandler::windowAdded, this, &XpOutlineEffect::manage);
    const auto windows = effects->stackingOrder();
    for (EffectWindow *window : std::as_const(windows)) {
        manage(window);
    }

    // KWin builds its outline window on its first show, and on this stand's
    // virtualised GPU that first frame takes long enough to miss the first
    // half of a 200 ms animation. So it is built once here, a moment into the
    // session, at a 1x1 rectangle and emptied again: the window (and its GL
    // context) then already exists when a window is minimized.
    QTimer::singleShot(std::chrono::seconds(2), this, [this] {
        if (m_shown) {
            return;
        }
        Outline *outline = Workspace::self()->outline();
        outline->show(Rect(0, 0, 1, 1));
        m_shown = true;
        QTimer::singleShot(std::chrono::milliseconds(500), this, [outline] {
            outline->setGeometry(Rect());
        });
    });
}

XpOutlineEffect::~XpOutlineEffect() = default;

bool XpOutlineEffect::supported()
{
    return effects->animationsSupported();
}

void XpOutlineEffect::reconfigure(ReconfigureFlags flags)
{
    Q_UNUSED(flags)
}

void XpOutlineEffect::manage(EffectWindow *window)
{
    if (!window || !window->isManaged() || window->isOutline()) {
        return;
    }
    // A window is added once, but the loop over the stacking order above also
    // goes over the windows that were there before the effect loaded: its
    // signal is connected once.
    if (window->data(OutlineManagedRole).toBool()) {
        return;
    }
    window->setData(OutlineManagedRole, true);
    connect(window, &EffectWindow::minimizedChanged, this, [this, window] {
        animateOutline(window, window->isMinimized());
    });
}

bool XpOutlineEffect::isPlainWindow(EffectWindow *window) const
{
    if (s_blacklist.contains(window->windowClass())) {
        return false;
    }
    if (window->isOutline() || window->isDesktop() || window->isPopupWindow()) {
        return false;
    }
    if (window->isSplash()) {
        return false;
    }
    if (window->windowClass() == QLatin1String("plasmashell plasmashell")
        || window->windowClass() == QLatin1String("plasmashell org.kde.plasmashell")) {
        // Plasma's panels and popups are not windows; its dialogs are.
        return window->hasDecoration();
    }
    return window->isNormalWindow() || window->isDialog();
}

void XpOutlineEffect::animateOutline(EffectWindow *window, bool minimizing)
{
    // "Animation effects" off is KWin's animation speed of zero: nothing moves
    // then, and the window is simply there or not.
    const auto duration = animationTime(s_duration);
    if (duration.count() <= 0 || !isPlainWindow(window)) {
        return;
    }

    // The window's button on the taskbar, where Windows' animation aims. A
    // window without a button (a dialog, a window of another desktop) shrinks
    // into its own centre, as KWin's squash does.
    RectF iconRect = window->iconGeometry();
    if (iconRect.width() <= 0 || iconRect.height() <= 0) {
        const RectF frame = window->frameGeometry();
        iconRect = RectF(frame.center().x(), frame.center().y(), 0, 0);
    }

    const Rect frame = window->frameGeometry().toRect();
    const Rect icon = iconRect.toRect();

    Outline *outline = Workspace::self()->outline();
    const Rect from = minimizing ? frame : icon;
    const Rect to = minimizing ? icon : frame;
    if (!m_shown) {
        // First take: the outline is shown at the rectangle it starts from,
        // which is the one moment KWin's outline window is built.
        outline->show(from);
        m_shown = true;
    } else {
        // The outline window stays alive with the frame it was last given; the
        // animation below only moves it, so it must not be hidden here (see
        // the header).
        outline->setGeometry(from);
    }

    if (m_animation) {
        m_animation->stop();
        m_animation->deleteLater();
    }
    auto *animation = new QVariantAnimation(this);
    m_animation = animation;
    animation->setStartValue(0.0);
    animation->setEndValue(1.0);
    animation->setDuration(duration.count());
    animation->setEasingCurve(QEasingCurve::InOutCubic);
    connect(animation, &QVariantAnimation::valueChanged, this, [outline, from, to](const QVariant &value) {
        outline->setGeometry(lerp(from, to, value.toDouble()));
    });
    connect(animation, &QVariantAnimation::finished, this, [this, outline, animation] {
        // An empty rectangle takes the frame off the screen without hiding it
        // (which would end KWin's outline for good).
        outline->setGeometry(Rect());
        if (m_animation == animation) {
            m_animation = nullptr;
        }
        animation->deleteLater();
    });
    animation->start();
}

} // namespace KWin

#include "xpoutline.moc"
