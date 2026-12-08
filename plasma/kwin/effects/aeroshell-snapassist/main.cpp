/*
    SPDX-FileCopyrightText: 2026 AeroShell

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "snapassist.h"

namespace KWin
{

KWIN_EFFECT_FACTORY_SUPPORTED(SnapAssistEffect,
                              "metadata.json",
                              return SnapAssistEffect::supported();)

} // namespace KWin

#include "main.moc"
