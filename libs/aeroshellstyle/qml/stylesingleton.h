// SPDX-License-Identifier: LGPL-2.1-or-later

#pragma once

#include <QJSEngine>
#include <QQmlEngine>

#include "style.h"

/**
 * QML: import org.aeroshell.style
 *      Style.family, Style.variant, Style.mode, Style.dark, ...
 */
struct StyleSingleton {
    Q_GADGET
    QML_FOREIGN(Aeroshell::Style)
    QML_NAMED_ELEMENT(Style)
    QML_SINGLETON

public:
    static Aeroshell::Style *create(QQmlEngine *, QJSEngine *)
    {
        auto style = Aeroshell::Style::self();
        QJSEngine::setObjectOwnership(style, QJSEngine::CppOwnership);
        return style;
    }
};
