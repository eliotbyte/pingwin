/*
    SPDX-FileCopyrightText: 2026 AeroShell

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "snapassist.h"

#include "core/output.h"
#include "core/rendertarget.h"
#include "core/renderviewport.h"
#include "core/inputdevice.h"
#include "effect/effecthandler.h"
#include "input_event.h"
#include "main.h"
#include "opengl/glutils.h"
#include "window.h"
#include "workspace.h"

#include <QFont>
#include <QImage>
#include <QKeyEvent>
#include <QPainter>
#include <QtMath>

#include <KSharedConfig>

#include <algorithm>
#include <cmath>
#include <utility>

namespace KWin
{

namespace
{
// Windows offers at most a handful of windows; more than six of them in the
// empty half would be pictures no one can tell apart.
constexpr int s_maxOffers = 6;

// The panel is inset from the half it fills and its cells from one another, as
// Windows 10's Snap Assist does; 11 has a rounded panel.
struct Metrics {
    int padding;
    int gap;
    int caption;
    int radius;
    int veilAlpha;
    int borderAlpha;
};

Metrics metricsFor(bool eleven, bool dark)
{
    if (eleven) {
        return dark ? Metrics{20, 12, 22, 8, 205, 150} : Metrics{20, 12, 22, 8, 150, 220};
    }
    return dark ? Metrics{24, 16, 22, 0, 195, 140} : Metrics{24, 16, 22, 0, 140, 225};
}

// The half the snapped window did not take.
Rect oppositeHalf(const Rect &area, QuickTileMode side)
{
    const int half = area.width() / 2;
    if ((side & QuickTileFlag::Left) == QuickTileFlag::Left) {
        return Rect(area.x() + half, area.y(), area.width() - half, area.height());
    }
    return Rect(area.x(), area.y(), half, area.height());
}

QColor premultiplied(const QColor &colour, int alpha)
{
    const qreal a = alpha / 255.0;
    return QColor::fromRgbF(colour.redF() * a, colour.greenF() * a, colour.blueF() * a, a);
}

// A filled rectangle with rounded corners as triangles, in the given rect
// (already in device pixels): the middle as two bands, the corners as fans.
void roundedRectVertices(QList<QVector2D> &verts, const Rect &rect, int radius)
{
    const int r = std::max(0, std::min(radius, std::min(rect.width(), rect.height()) / 2));
    const int x = rect.x();
    const int y = rect.y();
    const int w = rect.width();
    const int h = rect.height();

    auto quad = [&verts](qreal x0, qreal y0, qreal x1, qreal y1) {
        verts.push_back(QVector2D(x1, y0));
        verts.push_back(QVector2D(x0, y0));
        verts.push_back(QVector2D(x0, y1));
        verts.push_back(QVector2D(x0, y1));
        verts.push_back(QVector2D(x1, y1));
        verts.push_back(QVector2D(x1, y0));
    };

    if (r == 0) {
        quad(x, y, x + w, y + h);
        return;
    }

    quad(x + r, y, x + w - r, y + h);
    quad(x, y + r, x + r, y + h - r);
    quad(x + w - r, y + r, x + w, y + h - r);

    struct Corner {
        QPointF centre;
        int from;
    };
    const Corner corners[]{
        {QPointF(x + r, y + r), 180},
        {QPointF(x + w - r, y + r), 270},
        {QPointF(x + w - r, y + h - r), 0},
        {QPointF(x + r, y + h - r), 90},
    };
    constexpr int segments = 8;
    for (const Corner &corner : corners) {
        for (int i = 0; i < segments; ++i) {
            const qreal a0 = qDegreesToRadians(qreal(corner.from + i * 90.0 / segments));
            const qreal a1 = qDegreesToRadians(qreal(corner.from + (i + 1) * 90.0 / segments));
            const QVector2D p0(corner.centre.x() + r * std::cos(a0), corner.centre.y() + r * std::sin(a0));
            const QVector2D p1(corner.centre.x() + r * std::cos(a1), corner.centre.y() + r * std::sin(a1));
            verts.push_back(QVector2D(corner.centre));
            verts.push_back(p0);
            verts.push_back(p1);
        }
    }
}
} // namespace

SnapAssistEffect::SnapAssistEffect()
{
    connect(effects, &EffectsHandler::windowAdded, this, &SnapAssistEffect::manage);
    connect(effects, &EffectsHandler::windowDeleted, this, &SnapAssistEffect::windowDeleted);
    const auto windows = effects->stackingOrder();
    for (EffectWindow *window : windows) {
        manage(window);
    }
    reconfigure(ReconfigureAll);
}

SnapAssistEffect::~SnapAssistEffect()
{
    // unloaded (a style change) while open: the windows it hid must come back
    close();
}

bool SnapAssistEffect::supported()
{
    // The offer is painted with KWin's GL helpers; without GL compositing there
    // is nothing to paint on.
    return effects->isOpenGLCompositing();
}

void SnapAssistEffect::reconfigure(ReconfigureFlags flags)
{
    Q_UNUSED(flags)
    const KConfigGroup group = kwinApp()->config()->group(QStringLiteral("Effect-aeroshell-snapassist"));
    m_style = group.readEntry("Style", QStringLiteral("10"));
}

int SnapAssistEffect::requestedEffectChainPosition() const
{
    return 25;
}

void SnapAssistEffect::manage(EffectWindow *window)
{
    if (!window || window->isDeleted()) {
        return;
    }
    if (!window->data(250).toBool()) {
        window->setData(250, true);
        // The tile is committed after the geometry has been applied, so the
        // window's own signal is the moment its half is known (T57).
        if (Window *w = window->window()) {
            connect(w, &Window::tileChanged, this, [this, window] {
                maybeOffer(window);
            });
        }
    }
}

void SnapAssistEffect::windowDeleted(EffectWindow *window)
{
    if (window == m_snapped) {
        close();
        m_snapped = nullptr;
        m_side = QuickTileFlag::None;
    }
    if (window == m_placed) {
        m_placed = nullptr;
    }
    if (m_active) {
        const auto before = m_offers.size();
        m_offers.removeIf([window](const Offer &offer) {
            return offer.window == window;
        });
        if (m_offers.size() != before) {
            if (m_offers.isEmpty()) {
                close();
            } else {
                layout();
                effects->addRepaintFull();
            }
        }
    }
}

void SnapAssistEffect::maybeOffer(EffectWindow *window)
{
    if (m_active) {
        // The snapped window left its half (another snap, a restore, a move):
        // the offer has no other half to fill any more.
        if (window == m_snapped) {
            Window *w = m_snapped->window();
            if (!w || w->quickTileMode() != m_side) {
                close();
            }
        }
        return;
    }
    if (m_placed == window && m_placedAt.isValid() && m_placedAt.elapsed() < 1500) {
        return;
    }
    Window *w = window->window();
    if (!w) {
        return;
    }
    const QuickTileMode mode = w->quickTileMode();
    if (mode == QuickTileFlag::Left || mode == QuickTileFlag::Right) {
        offerFor(window, mode);
    }
}

void SnapAssistEffect::offerFor(EffectWindow *window, QuickTileMode side)
{
    QList<EffectWindow *> candidates;
    const auto stacking = effects->stackingOrder();
    // Topmost first: Windows offers the windows in the order they were used.
    for (auto it = stacking.crbegin(); it != stacking.crend(); ++it) {
        EffectWindow *w = *it;
        if (!w || w == window || w->isDeleted()) {
            continue;
        }
        if (!w->isNormalWindow() && !(w->isDialog() && w->hasDecoration() && !w->isModal())) {
            continue;
        }
        if (w->isPopupWindow() || w->isSpecialWindow() || !w->isOnCurrentDesktop()) {
            continue;
        }
        candidates << w;
        if (candidates.size() >= s_maxOffers) {
            break;
        }
    }
    if (candidates.isEmpty()) {
        return;
    }

    const Rect area = effects->clientArea(MaximizeArea, window).toRect();
    const Rect panel = oppositeHalf(area, side);
    if (panel.width() < 120 || panel.height() < 120) {
        return;
    }

    m_snapped = window;
    m_side = side;
    m_panel = panel;
    m_offers.clear();
    for (EffectWindow *candidate : candidates) {
        Offer offer;
        offer.window = candidate;
        m_offers << offer;
    }
    m_hover = -1;
    layout();

    const LogicalOutput *output = effects->screenAt(panel.center());
    const qreal scale = output ? output->scale() : 1.0;
    for (Offer &offer : m_offers) {
        buildCaption(offer, scale);
    }

    m_active = true;
    // As in Windows, the windows the offer lists are not seen behind it: they
    // are hidden from the scene while the offer is open (their thumbnails are
    // drawn by drawWindow, which does not need them shown).
    for (Offer &offer : m_offers) {
        if (Window *w = offer.window->window(); w && !w->isHidden()) {
            w->setHidden(true);
            offer.weHid = true;
        }
    }
    effects->addRepaintFull();
    effects->startMouseInterception(this, Qt::ArrowCursor);
    m_keyboardGrabbed = effects->grabKeyboard(this);
}

void SnapAssistEffect::close()
{
    if (!m_active) {
        return;
    }
    m_active = false;
    for (const Offer &offer : std::as_const(m_offers)) {
        if (offer.weHid) {
            if (Window *w = offer.window->window()) {
                w->setHidden(false);
            }
        }
    }
    m_offers.clear();
    m_hover = -1;
    effects->stopMouseInterception(this);
    if (m_keyboardGrabbed) {
        effects->ungrabKeyboard();
        m_keyboardGrabbed = false;
    }
    effects->addRepaintFull();
    m_panel = Rect();
}

void SnapAssistEffect::layout()
{
    const bool eleven = m_style == QLatin1String("11");
    const Metrics m = metricsFor(eleven, isDarkMode());
    const int count = int(m_offers.size());
    if (count == 0) {
        return;
    }
    // A grid as Windows has it: one window per cell, two columns (one on a
    // narrow screen) and as many rows as the windows need. A cell is as tall as
    // its picture, so the thumbnails stay large and the group sits in the
    // middle of the half rather than in a corner.
    const int columns = (count == 1 || m_panel.width() < 520) ? 1 : 2;
    const int rows = (count + columns - 1) / columns;
    const int gap = m.gap;
    const int pad = m.padding;
    const int cellWidth = (m_panel.width() - 2 * pad - (columns - 1) * gap) / columns;
    const int titleHeight = m.caption;

    // The shape of the widest window decides how tall a cell is, so that all
    // of them agree.
    qreal aspect = 0.0;
    for (const Offer &offer : m_offers) {
        Window *window = offer.window ? offer.window->window() : nullptr;
        if (window && window->width() > 0 && window->height() > 0) {
            aspect = std::max(aspect, qreal(window->width()) / window->height());
        }
    }
    if (aspect <= 0.0) {
        aspect = 16.0 / 9.0;
    }
    const int pictureHeight = qRound(std::min(cellWidth / aspect, qreal(m_panel.height() - 2 * pad - titleHeight) / rows));
    const int cellHeight = pictureHeight + titleHeight;
    const int gridHeight = rows * cellHeight + (rows - 1) * gap;
    const int top = m_panel.y() + (m_panel.height() - gridHeight) / 2;

    for (int i = 0; i < count; ++i) {
        const int column = i % columns;
        const int row = i / columns;
        Offer &offer = m_offers[i];
        offer.cell = Rect(m_panel.x() + pad + column * (cellWidth + gap),
                          top + row * (cellHeight + gap),
                          cellWidth, cellHeight);

        // The picture keeps the window's own shape inside its cell and the
        // caption sits right under it, as Windows draws them.
        Window *window = offer.window->window();
        const int boxWidth = cellWidth;
        const int boxHeight = std::max(0, cellHeight - titleHeight);
        int pictureWidth = boxWidth;
        int pictureHeightInCell = boxHeight;
        if (window && window->width() > 0 && window->height() > 0) {
            const qreal windowAspect = qreal(window->width()) / window->height();
            pictureHeightInCell = qRound(boxWidth / windowAspect);
            if (pictureHeightInCell > boxHeight) {
                pictureHeightInCell = boxHeight;
                pictureWidth = qRound(boxHeight * windowAspect);
            }
        }
        offer.picture = Rect(offer.cell.x() + (cellWidth - pictureWidth) / 2,
                             offer.cell.y() + (boxHeight - pictureHeightInCell) / 2,
                             pictureWidth, pictureHeightInCell);
        offer.caption = Rect(offer.picture.x(), offer.picture.y() + pictureHeightInCell,
                             pictureWidth, titleHeight);
    }
}

int SnapAssistEffect::offerAt(const QPointF &position) const
{
    const QPoint point = position.toPoint();
    for (int i = 0; i < int(m_offers.size()); ++i) {
        if (m_offers[i].cell.contains(point)) {
            return i;
        }
    }
    return -1;
}

void SnapAssistEffect::place(int index)
{
    if (index < 0 || index >= int(m_offers.size())) {
        return;
    }
    EffectWindow *window = m_offers[index].window;
    Window *w = window ? window->window() : nullptr;
    const QuickTileMode other = (m_side & QuickTileFlag::Left) == QuickTileFlag::Left ? QuickTileMode(QuickTileFlag::Right)
                                                                                    : QuickTileMode(QuickTileFlag::Left);
    m_placed = window;
    m_placedAt.start();
    close();
    if (!w) {
        return;
    }
    if (w->isMinimized()) {
        w->setMinimized(false);
    }
    w->handleQuickTileShortcut(other);
    workspace()->activateWindow(w);
}

void SnapAssistEffect::pointerMotion(PointerMotionEvent *event)
{
    if (!m_active) {
        return;
    }
    const int hover = offerAt(event->position);
    if (hover != m_hover) {
        if (m_hover >= 0 && m_hover < int(m_offers.size())) {
            effects->addRepaint(m_offers[m_hover].cell);
        }
        m_hover = hover;
        if (m_hover >= 0) {
            effects->addRepaint(m_offers[m_hover].cell);
        }
    }
}

void SnapAssistEffect::pointerButton(PointerButtonEvent *event)
{
    if (!m_active || event->state != PointerButtonState::Pressed) {
        return;
    }
    const int index = offerAt(event->position);
    if (index >= 0) {
        place(index);
    } else {
        close();
    }
}

void SnapAssistEffect::grabbedKeyboardEvent(QKeyEvent *event)
{
    if (!m_active) {
        return;
    }
    if (event->type() == QEvent::KeyPress && event->key() == Qt::Key_Escape) {
        close();
        event->accept();
    }
}

bool SnapAssistEffect::paintScreen(const RenderTarget &renderTarget, const RenderViewport &viewport,
                                   int mask, const Region &deviceRegion, LogicalOutput *screen)
{
    if (!effects->paintScreen(renderTarget, viewport, mask, deviceRegion, screen)) {
        return false;
    }
    if (!m_active || m_panel.isEmpty() || !screen) {
        return true;
    }
    if (!screen->geometry().intersects(m_panel)) {
        return true;
    }
    paintPanel(renderTarget, viewport);
    paintOffers(renderTarget, viewport);
    return true;
}

bool SnapAssistEffect::isDarkMode() const
{
    const KSharedConfigPtr plasma = KSharedConfig::openConfig(QStringLiteral("plasmarc"));
    return plasma->group(QStringLiteral("Theme")).readEntry("name").contains(QLatin1String("Dark"));
}

QColor SnapAssistEffect::veilColour() const
{
    const bool eleven = m_style == QLatin1String("11");
    const Metrics m = metricsFor(eleven, isDarkMode());
    // Windows' veil is a light grey rather than pure white, so it separates
    // from a light wallpaper; in dark mode a near-black one.
    return premultiplied(isDarkMode() ? QColor(20, 20, 20) : QColor(244, 244, 244), m.veilAlpha);
}

QColor SnapAssistEffect::borderColour() const
{
    const bool eleven = m_style == QLatin1String("11");
    const Metrics m = metricsFor(eleven, isDarkMode());
    return premultiplied(QColor(255, 255, 255), m.borderAlpha);
}

void SnapAssistEffect::paintPanel(const RenderTarget &renderTarget, const RenderViewport &viewport)
{
    const bool eleven = m_style == QLatin1String("11");
    const Metrics m = metricsFor(eleven, isDarkMode());
    // The border is the rounded rect itself, the veil is the same shape one
    // pixel in: a 1 px line all the way round.
    paintRoundedRect(renderTarget, viewport, m_panel, m.radius, borderColour());
    paintRoundedRect(renderTarget, viewport, m_panel.adjusted(1, 1, -1, -1), std::max(0, m.radius - 1), veilColour());
}

void SnapAssistEffect::paintOffers(const RenderTarget &renderTarget, const RenderViewport &viewport)
{
    const QColor accent = premultiplied(QColor(255, 255, 255), 250);

    for (int i = 0; i < int(m_offers.size()); ++i) {
        const Offer &offer = m_offers[i];
        WindowPaintData data;
        Rect region;
        setPositionTransformations(data, region, offer.window, offer.picture, Qt::KeepAspectRatio);
        const Region device = viewport.mapToDeviceCoordinatesAligned(region);
        (void)effects->drawWindow(renderTarget, viewport, offer.window,
                                  PAINT_WINDOW_TRANSFORMED | PAINT_WINDOW_TRANSLUCENT, device, data);

        // A hairline round the picture: Windows' thumbnails sit on the veil
        // with an edge of their own, and a light window on a light veil
        // would otherwise run into it.
        const QColor edge = premultiplied(QColor(0, 0, 0), isDarkMode() ? 90 : 55);
        const Rect lines[]{
            Rect(offer.picture.x(), offer.picture.y(), offer.picture.width(), 1),
            Rect(offer.picture.x(), offer.picture.y() + offer.picture.height() - 1, offer.picture.width(), 1),
            Rect(offer.picture.x(), offer.picture.y(), 1, offer.picture.height()),
            Rect(offer.picture.x() + offer.picture.width() - 1, offer.picture.y(), 1, offer.picture.height()),
        };
        for (const Rect &line : lines) {
            paintRoundedRect(renderTarget, viewport, line, 0, edge);
        }

        if (offer.captionTexture) {
            paintTexture(renderTarget, viewport, offer.caption, offer.captionTexture.get());
        }
        if (i == m_hover) {
            // Four thin strips around the cell, as the window's frame would be.
            const int t = 2;
            const Rect strips[]{
                Rect(offer.cell.x(), offer.cell.y(), offer.cell.width(), t),
                Rect(offer.cell.x(), offer.cell.y() + offer.cell.height() - t, offer.cell.width(), t),
                Rect(offer.cell.x(), offer.cell.y(), t, offer.cell.height()),
                Rect(offer.cell.x() + offer.cell.width() - t, offer.cell.y(), t, offer.cell.height()),
            };
            for (const Rect &strip : strips) {
                paintRoundedRect(renderTarget, viewport, strip, 0, accent);
            }
        }
    }
}

void SnapAssistEffect::paintRoundedRect(const RenderTarget &renderTarget, const RenderViewport &viewport,
                                        const Rect &rect, int radius, const QColor &colour)
{
    if (rect.isEmpty()) {
        return;
    }
    const Rect device = viewport.mapToDeviceCoordinatesAligned(rect).translated(-viewport.renderOffset());
    QList<QVector2D> verts;
    verts.reserve(64);
    roundedRectVertices(verts, device, qRound(radius * viewport.scale()));
    if (verts.isEmpty()) {
        return;
    }

    GLVertexBuffer *vbo = GLVertexBuffer::streamingBuffer();
    vbo->reset();
    ShaderBinder binder(ShaderTrait::UniformColor | ShaderTrait::TransformColorspace);
    binder.shader()->setUniform(GLShader::Mat4Uniform::ModelViewProjectionMatrix, viewport.projectionMatrix());
    binder.shader()->setColorspaceUniforms(ColorDescription::sRGB, renderTarget.colorDescription(),
                                           RenderingIntent::Perceptual);
    binder.shader()->setUniform(GLShader::ColorUniform::Color, colour);
    glEnable(GL_BLEND);
    glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);
    vbo->setVertices(verts);
    vbo->render(GL_TRIANGLES);
    glDisable(GL_BLEND);
}


void SnapAssistEffect::buildCaption(Offer &offer, qreal scale)
{
    const int width = qRound(offer.caption.width() * scale);
    const int height = qRound(offer.caption.height() * scale);
    if (width <= 0 || height <= 0) {
        return;
    }

    QImage image(width, height, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);

    QPainter painter(&image);
    QFont font;
    font.setPixelSize(std::max(8, qRound(12 * scale)));
    painter.setFont(font);
    painter.setPen(isDarkMode() ? QColor(255, 255, 255) : QColor(26, 26, 26));
    const QString text = painter.fontMetrics().elidedText(offer.window->caption(), Qt::ElideMiddle, width);
    painter.drawText(QRect(0, 0, width, height), Qt::AlignHCenter | Qt::AlignTop, text);
    painter.end();

    offer.captionTexture.reset(GLTexture::upload(image).release());
}

void SnapAssistEffect::paintTexture(const RenderTarget &renderTarget, const RenderViewport &viewport,
                                    const Rect &rect, GLTexture *texture)
{
    if (!texture || rect.isEmpty()) {
        return;
    }
    const Rect device = viewport.mapToDeviceCoordinatesAligned(rect).translated(-viewport.renderOffset());

    GLShader *shader = ShaderManager::instance()->pushShader(ShaderTrait::MapTexture | ShaderTrait::TransformColorspace);
    QMatrix4x4 mvp = viewport.projectionMatrix();
    mvp.translate(device.x(), device.y());
    shader->setUniform(GLShader::Mat4Uniform::ModelViewProjectionMatrix, mvp);
    shader->setColorspaceUniforms(ColorDescription::sRGB, renderTarget.colorDescription(),
                                   RenderingIntent::Perceptual);
    glEnable(GL_BLEND);
    glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);
    texture->render(QSizeF(device.width(), device.height()));
    glDisable(GL_BLEND);
    ShaderManager::instance()->popShader();
}

} // namespace KWin

