/*
    SPDX-FileCopyrightText: 2026 AeroShell

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "xpoutline.h"

#include "core/rendertarget.h"
#include "core/renderviewport.h"
#include "effect/effecthandler.h"
#include "opengl/glutils.h"

#include <QEasingCurve>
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

// The line of XP's outline: DrawAnimatedRects draws the frame as a plain thin
// rectangle, three pixels of a dark grey-black, not a styled border.
constexpr int s_thickness = 3;
const QColor s_colour{24, 24, 24, 230};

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

// The rectangle XP's outline starts from: the window's title bar - as wide as
// the window and as tall as the decoration above its contents - not the whole
// frame, so a minimized window's outline is a strip that flies down to the
// button. A window without a title bar falls back to its frame.
Rect titleRect(EffectWindow *window)
{
    const Rect frame = window->frameGeometry().toRect();
    const Rect client = window->clientGeometry().toRect();
    const int title = client.y() - frame.y();
    if (title <= 0 || title >= frame.height()) {
        return frame;
    }
    return Rect(frame.x(), frame.y(), frame.width(), title);
}

// Windows' animation aims at the window's button on the taskbar. A window
// without a button (a dialog, a window of another desktop) shrinks into its
// own centre, as KWin's squash does.
Rect iconRect(EffectWindow *window)
{
    const RectF icon = window->iconGeometry();
    if (icon.width() > 0 && icon.height() > 0) {
        return icon.toRect();
    }
    const RectF frame = window->frameGeometry();
    return Rect(qRound(frame.center().x()), qRound(frame.center().y()), 0, 0);
}
} // namespace

XpOutlineEffect::XpOutlineEffect()
{
    connect(effects, &EffectsHandler::windowAdded, this, &XpOutlineEffect::manage);
    const auto windows = effects->stackingOrder();
    for (EffectWindow *window : std::as_const(windows)) {
        manage(window);
    }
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

    const Rect frame = titleRect(window);
    const Rect icon = iconRect(window);
    const Rect from = minimizing ? frame : icon;
    const Rect to = minimizing ? icon : frame;

    if (m_animation) {
        m_animation->stop();
        m_animation->deleteLater();
    }
    m_rect = from;
    effects->addRepaint(from);

    auto *animation = new QVariantAnimation(this);
    m_animation = animation;
    animation->setStartValue(0.0);
    animation->setEndValue(1.0);
    animation->setDuration(duration.count());
    animation->setEasingCurve(QEasingCurve::InOutCubic);
    connect(animation, &QVariantAnimation::valueChanged, this, [this, from, to](const QVariant &value) {
        const Rect next = lerp(from, to, value.toDouble());
        // Only the strips move: repainting the two rectangles is what keeps
        // the compositor's frames coming at the animation's own rate (a full
        // repaint 60 times a second is too much for this stand's virgl, and
        // KWin then drops the frames the animation needs).
        effects->addRepaint(m_rect);
        effects->addRepaint(next);
        m_rect = next;
    });
    connect(animation, &QVariantAnimation::finished, this, [this, animation] {
        effects->addRepaint(m_rect);
        m_rect = Rect();
        if (m_animation == animation) {
            m_animation = nullptr;
        }
        animation->deleteLater();
    });
    animation->start();
}

bool XpOutlineEffect::paintScreen(const RenderTarget &renderTarget, const RenderViewport &viewport,
                                 int mask, const Region &deviceRegion, LogicalOutput *screen)
{
    if (!effects->paintScreen(renderTarget, viewport, mask, deviceRegion, screen)) {
        return false;
    }
    if (!m_rect.isEmpty()) {
        paintOutline(renderTarget, viewport);
    }
    return true;
}

void XpOutlineEffect::paintOutline(const RenderTarget &renderTarget, const RenderViewport &viewport)
{
    // Four strips: the rectangles' coordinates are mapped to the render
    // target's device pixels exactly as KWin's own screen painter does.
    const Rect r = m_rect;
    const int t = s_thickness;
    const Rect strips[]{
        Rect(r.x(), r.y(), r.width(), t),
        Rect(r.x(), r.y() + r.height() - t, r.width(), t),
        Rect(r.x(), r.y(), t, r.height()),
        Rect(r.x() + r.width() - t, r.y(), t, r.height()),
    };

    GLVertexBuffer *vbo = GLVertexBuffer::streamingBuffer();
    vbo->reset();
    ShaderBinder binder(ShaderTrait::UniformColor | ShaderTrait::TransformColorspace);
    binder.shader()->setUniform(GLShader::Mat4Uniform::ModelViewProjectionMatrix, viewport.projectionMatrix());
    binder.shader()->setColorspaceUniforms(ColorDescription::sRGB, renderTarget.colorDescription(),
                                           RenderingIntent::Perceptual);
    binder.shader()->setUniform(GLShader::ColorUniform::Color, s_colour);
    glEnable(GL_BLEND);
    glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);

    QList<QVector2D> verts;
    verts.reserve(24);
    for (const Rect &strip : strips) {
        // Device pixels of the screen, then the render target's own origin.
        const Rect local = viewport.mapToDeviceCoordinatesAligned(strip)
                               .translated(-viewport.renderOffset());
        const int x = local.x();
        const int y = local.y();
        const int w = local.width();
        const int h = local.height();
        verts.push_back(QVector2D(x + w, y));
        verts.push_back(QVector2D(x, y));
        verts.push_back(QVector2D(x, y + h));
        verts.push_back(QVector2D(x, y + h));
        verts.push_back(QVector2D(x + w, y + h));
        verts.push_back(QVector2D(x + w, y));
    }
    vbo->setVertices(verts);
    vbo->render(GL_TRIANGLES);
    glDisable(GL_BLEND);
}

} // namespace KWin

#include "xpoutline.moc"
