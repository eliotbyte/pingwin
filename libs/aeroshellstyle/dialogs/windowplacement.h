// SPDX-License-Identifier: LGPL-2.1-or-later

// Where Windows puts a dialog (T15): the Run window at the bottom left, just
// above the taskbar; the shutdown window in the middle of the screen.
//
// Wayland gives a program no way to place its own window - KWin decides - and
// a KWin script cannot move one either (its frameGeometry is read-only). What
// does work is a KWin window rule: the program writes one for its own class
// with the coordinates worked out from the screen it is on, asks KWin to
// re-read its rules, and only then shows the window.

#pragma once

#include <QPoint>
#include <QSize>

namespace Aeroshell
{

/// Top-left corner for a window of `size` at the bottom left of the primary
/// screen, `margin` pixels from the screen's edges and above the taskbar.
QPoint bottomLeftPlacement(const QSize &size, int margin = 8);

/// Top-left corner for a window of `size` in the middle of the primary screen.
QPoint centredPlacement(const QSize &size);

/// The height of the panel on the bottom edge, 40 if it cannot be asked.
int panelHeight();

/// Writes the KWin rule that places this program's next window at `topLeft`
/// and has KWin read its rules again.
void placeWindow(const QString &ruleId, const QString &windowClass, const QPoint &topLeft);

} // namespace Aeroshell
