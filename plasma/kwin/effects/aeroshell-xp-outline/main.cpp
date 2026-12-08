/*
    SPDX-FileCopyrightText: 2026 AeroShell

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "xpoutline.h"

namespace KWin
{

KWIN_EFFECT_FACTORY_SUPPORTED(XpOutlineEffect,
                              "metadata.json",
                              return XpOutlineEffect::supported();)

} // namespace KWin

#include "main.moc"
