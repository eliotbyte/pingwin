/*
    SPDX-FileCopyrightText: 2026 AeroShell

    SPDX-License-Identifier: GPL-2.0-or-later

    AeroShell window animations (T50).

    Windows animates windows per style, and every style animates different
    things: XP only shrinks a window into its taskbar button and back, Windows
    7 fades and scales windows in and out as Aero does, 10 and 11 also grow a
    window out of nothing and stretch it when it is maximized. KWin's own
    effects do each of these separately (squash, scale, maximize) with one
    duration for all styles; this effect does the same four actions with the
    numbers of the style that is applied, so `styles/*.json` only has to say
    which style it is: `apply.effects.config["aeroshell-windowanim"].Style`.

    The numbers come from the frames of the reference Windows VMs
    (research/vm/win11/anim/win-*.png, research/vm/win10/anim/) and from the
    report of T48:

      action      XP       7        10       11
      minimize    outline   --       200 In   250 In     contract to the
                                                       taskbar button, opaque
                                                       until the very end
      restore     outline   --       400 Out  300 Out    grow back out of it
      open        --        --       150 Out  370 Out    scale up from 95 %
                                                       (ANIM-001) and fade in
      close       --        --       150 In   250 In     scale down and fade out
      maximize    --       200 Out  250 Out  265 Out    stretch with an ease-out
                                                       (27 % -> 69 % -> 87 % ->
                                                       94 % -> 99 % of the area
                                                       in T48's frames)

    XP has no animation when a window opens, closes or is maximized - the
    window is simply there (ANIM-001/ANIM-003 of the spec). Its minimize and
    restore are an outline instead of a shrinking window (DrawAnimatedRects),
    which a scripted effect cannot paint: the C++ effect aeroshell-xp-outline
    draws it, and the "xp" numbers here only keep the restored window invisible
    until that outline has arrived (T55). Style 7 has only the maximize numbers
    here: AeroThemePlasma's own Aero effects animate the rest of its windows
    (aeroglide, squashaero), and this effect is turned on for 7 for that one
    action (T55).

    A duration of 0 in `[Effect-aeroshell-windowanim]` turns one action off;
    KWin's own animation speed (System Settings -> General Behaviour ->
    Animation speed, `[KDE] AnimationDurationFactor`) scales all of them and
    zeroes them - that is what the "Animation effects" switch of the taskbar
    settings now writes (T49's `aeroshellrc [Effects] Animations`).
*/

"use strict";

const STYLES = {
    // XP's minimize is the window's frame drawn as an outline and shrunk into
    // its taskbar button - DrawAnimatedRects, "the title bar flies to the
    // button". A scripted effect cannot paint an outline (no painter, no
    // timer), so the C++ effect aeroshell-xp-outline does that (T55) and the
    // window here is gone the moment it is minimized, as in XP. Restoring
    // grows the same outline out of the button, and the window stays invisible
    // until the outline has reached its frame: an opacity curve that holds it
    // at zero and only shows it at the end (`outline` drops the size and
    // translation animations that would make the window itself fly).
    xp: {
        minimize: null,
        unminimize: {duration: 200, curve: QEasingCurve.OutCubic, opacityFrom: 0.0, opacityTo: 1.0,
                     fadeCurve: QEasingCurve.InExpo, outline: true},
        open: null,
        close: null,
        maximize: null,
    },
    // Style 7 gives this effect only the one action AeroThemePlasma's own
    // effects do not do: maximize and restore. Its windows are opened and
    // closed by aeroglide (the Aero perspective tilt) and minimized and
    // restored by squashaero, so every other action is null here and the two
    // effects share the style without fighting over a window (T55).
    "7": {
        minimize: null,
        unminimize: null,
        open: null,
        close: null,
        // Windows 7 stretches the frame to the screen's edges in about
        // 200 ms with an ease-out and lets the content settle inside it.
        maximize: {duration: 200, curve: QEasingCurve.OutCubic},
    },
    "10": {
        minimize: {duration: 200, curve: QEasingCurve.InCubic, opacityFrom: 1.0, opacityTo: 0.0, fadeCurve: QEasingCurve.InExpo},
        unminimize: {duration: 400, curve: QEasingCurve.OutCubic, opacityFrom: 0.0, opacityTo: 1.0, fadeCurve: QEasingCurve.OutExpo},
        open: {duration: 150, curve: QEasingCurve.OutCubic, scaleFrom: 0.95},
        close: {duration: 150, curve: QEasingCurve.InCubic, scaleTo: 0.95},
        maximize: {duration: 250, curve: QEasingCurve.OutCubic},
    },
    "11": {
        minimize: {duration: 250, curve: QEasingCurve.InCubic, opacityFrom: 1.0, opacityTo: 0.0, fadeCurve: QEasingCurve.InExpo},
        unminimize: {duration: 300, curve: QEasingCurve.OutCubic, opacityFrom: 0.0, opacityTo: 1.0, fadeCurve: QEasingCurve.OutExpo},
        open: {duration: 370, curve: QEasingCurve.OutCubic, scaleFrom: 0.95},
        close: {duration: 250, curve: QEasingCurve.InCubic, scaleTo: 0.95},
        maximize: {duration: 265, curve: QEasingCurve.OutCubic},
    },
};

const DEFAULT_STYLE = "10";

// Windows' own rule for what may animate: normal windows and dialogs with a
// frame. Menus, tooltips, the desktop, the splash screen and the lock screen
// are not windows the person opens and closes in this sense.
const BLACKLIST = [
    "ksmserver ksmserver",
    "ksmserver-logout-greeter ksmserver-logout-greeter",
    "ksplashqml ksplashqml",
    "kscreenlocker_greet kscreenlocker_greet",
];

function isPlainWindow(window) {
    if (BLACKLIST.indexOf(window.windowClass) !== -1) {
        return false;
    }
    if (window.popupWindow || window.outline || window.lockScreen || window.desktopWindow) {
        return false;
    }
    if (window.splash) {
        return false;
    }
    if (!window.managed) {
        return false;
    }
    if (window.windowClass === "plasmashell plasmashell" || window.windowClass === "plasmashell org.kde.plasmashell") {
        // Plasma's own panels and popups are not windows; its dialogs are,
        // and they have a decoration.
        return window.hasDecoration;
    }
    return window.normalWindow || window.dialog;
}

// The window's place in the taskbar: KWin fills `iconGeometry` from the task
// manager, which is what Windows' minimize animation aims at. A window with no
// task button shrinks into its own centre, as KWin's squash does.
function iconGeometry(window) {
    const iconRect = window.iconGeometry;
    if (iconRect.width != 0 && iconRect.height != 0) {
        return iconRect;
    }
    const windowRect = window.geometry;
    return {
        x: windowRect.x + windowRect.width / 2,
        y: windowRect.y + windowRect.height / 2,
        width: 0,
        height: 0,
    };
}

function cancelAnimation(window, name) {
    if (window[name]) {
        cancel(window[name]);
        delete window[name];
    }
}

function retargetAnimation(window, name, value, duration) {
    if (window[name] && retarget(window[name], value, duration)) {
        return true;
    }
    return false;
}

class WindowAnimations {
    constructor() {
        this.style = DEFAULT_STYLE;
        this.params = STYLES[DEFAULT_STYLE];

        effect.configChanged.connect(this.loadConfig.bind(this));
        effect.animationEnded.connect(this.slotAnimationEnded.bind(this));
        effects.windowAdded.connect(this.slotWindowAdded.bind(this));
        effects.windowClosed.connect(this.slotWindowClosed.bind(this));
        effects.windowDataChanged.connect(this.slotWindowDataChanged.bind(this));

        for (const window of effects.stackingOrder) {
            this.manage(window);
        }
        this.loadConfig();
    }

    loadConfig() {
        let style = String(effect.readConfig("Style", ""));
        if (!(style in STYLES)) {
            style = DEFAULT_STYLE;
        }
        this.style = style;
        const table = STYLES[style];
        // A copy: the durations below are worked out from the config on every
        // reconfigure, and the table itself stays as the style has it.
        this.params = {};
        for (const action of ["minimize", "unminimize", "open", "close", "maximize"]) {
            this.params[action] = table[action] ? Object.assign({}, table[action]) : null;
        }

        // Every duration can be overridden in [Effect-aeroshell-windowanim];
        // -1 (the schema's default) means "the style's own number".
        const keys = {
            minimize: "MinimizeDuration",
            unminimize: "UnminimizeDuration",
            open: "OpenDuration",
            close: "CloseDuration",
            maximize: "MaximizeDuration",
        };
        for (const action in keys) {
            const params = this.params[action];
            if (!params) {
                continue;
            }
            let wanted = effect.readConfig(keys[action], -1);
            if (typeof wanted !== "number" || wanted < 0) {
                wanted = params.duration;
            }
            // A duration of 0 means "no animation for this action at all".
            // The number here is the style's own; `duration()` puts KWin's
            // animation speed on it when the animation starts, so a change of
            // that setting - or "animation speed off", which is what stands in
            // for Windows' "Animation effects" switch - is seen at once.
            params.duration = Math.max(0, wanted);
        }
        if (this.params.open) {
            const scale = effect.readConfig("OpenScale", -1);
            if (typeof scale === "number" && scale >= 0) {
                this.params.open.scaleFrom = scale;
            }
        }
        if (this.params.close) {
            const scale = effect.readConfig("CloseScale", -1);
            if (typeof scale === "number" && scale >= 0) {
                this.params.close.scaleTo = scale;
            }
        }
    }

    duration(action) {
        const params = this.params[action];
        if (!params || !(params.duration > 0)) {
            return 0;
        }
        return animationTime(params.duration);
    }

    // --- windows coming and going (open, close) ---------------------------

    slotWindowAdded(window) {
        this.manage(window);
        this.slotWindowOpened(window);
    }

    manage(window) {
        if (window.atpWindowAnimManaged) {
            return;
        }
        window.atpWindowAnimManaged = true;
        window.minimizedChanged.connect(() => {
            if (window.minimized) {
                this.slotWindowMinimized(window);
            } else {
                this.slotWindowUnminimized(window);
            }
        });
        window.windowMaximizedStateAboutToChange.connect(this.slotWindowMaximizedStateAboutToChange.bind(this));
        window.windowMaximizedStateChanged.connect(this.slotWindowMaximizedStateChanged.bind(this));
        window.windowFrameGeometryChanged.connect(this.slotWindowFrameGeometryChanged.bind(this));
    }

    slotWindowOpened(window) {
        const params = this.params.open;
        const duration = this.duration("open");
        if (!params || !duration) {
            return;
        }
        if (effects.hasActiveFullScreenEffect || !window.visible || !isPlainWindow(window)) {
            return;
        }
        if (effect.isGrabbed(window, Effect.WindowAddedGrabRole)) {
            return;
        }
        this.setupForcedRoles(window);
        window.atpOpenAnimation = animate({
            window: window,
            curve: params.curve,
            duration: duration,
            animations: [
                {
                    type: Effect.Scale,
                    from: params.scaleFrom,
                },
                {
                    type: Effect.Opacity,
                    from: 0.0,
                },
            ],
        });
    }

    slotWindowClosed(window) {
        const params = this.params.close;
        const duration = this.duration("close");
        if (!params || !duration) {
            return;
        }
        if (effects.hasActiveFullScreenEffect || !window.visible || window.skipsCloseAnimation) {
            return;
        }
        if (!isPlainWindow(window)) {
            return;
        }
        if (effect.isGrabbed(window, Effect.WindowClosedGrabRole)) {
            return;
        }
        cancelAnimation(window, "atpOpenAnimation");
        this.setupForcedRoles(window);
        window.atpCloseAnimation = animate({
            window: window,
            curve: params.curve,
            duration: duration,
            animations: [
                {
                    type: Effect.Scale,
                    to: params.scaleTo,
                },
                {
                    type: Effect.Opacity,
                    to: 0.0,
                },
            ],
        });
    }

    // --- minimize and restore --------------------------------------------

    slotWindowMinimized(window) {
        const params = this.params.minimize;
        const duration = this.duration("minimize");
        if (!params || !duration) {
            return;
        }
        if (effects.hasActiveFullScreenEffect || !isPlainWindow(window)) {
            return;
        }
        if (window.unminimizeAnimation) {
            if (redirect(window.unminimizeAnimation, Effect.Backward)) {
                return;
            }
            cancelAnimation(window, "unminimizeAnimation");
        }
        if (window.minimizeAnimation) {
            if (redirect(window.minimizeAnimation, Effect.Forward)) {
                return;
            }
            cancelAnimation(window, "minimizeAnimation");
        }

        const iconRect = iconGeometry(window);
        const windowRect = window.geometry;
        this.setupForcedRoles(window);

        window.minimizeAnimation = animate({
            window: window,
            curve: params.curve,
            duration: duration,
            animations: [
                {
                    type: Effect.Size,
                    from: {
                        value1: windowRect.width,
                        value2: windowRect.height,
                    },
                    to: {
                        value1: iconRect.width,
                        value2: iconRect.height,
                    },
                },
                {
                    type: Effect.Translation,
                    from: {
                        value1: 0.0,
                        value2: 0.0,
                    },
                    to: {
                        value1: iconRect.x - windowRect.x - (windowRect.width - iconRect.width) / 2,
                        value2: iconRect.y - windowRect.y - (windowRect.height - iconRect.height) / 2,
                    },
                },
                {
                    type: Effect.Opacity,
                    from: params.opacityFrom,
                    to: params.opacityTo,
                    // Windows keeps the window opaque while it is sucked into
                    // the taskbar button and only lets it go in the last
                    // moment (T48's frames: fully opaque down to ~670 ms of a
                    // 721 ms animation), so the fade rides on a curve that
                    // holds it at 1 until near the end.
                    curve: params.fadeCurve,
                },
            ],
        });
    }

    slotWindowUnminimized(window) {
        const params = this.params.unminimize;
        const duration = this.duration("unminimize");
        if (!params || !duration) {
            return;
        }
        if (effects.hasActiveFullScreenEffect || !isPlainWindow(window)) {
            return;
        }
        if (window.minimizeAnimation) {
            if (redirect(window.minimizeAnimation, Effect.Backward)) {
                return;
            }
            cancelAnimation(window, "minimizeAnimation");
        }
        if (window.unminimizeAnimation) {
            if (redirect(window.unminimizeAnimation, Effect.Forward)) {
                return;
            }
            cancelAnimation(window, "unminimizeAnimation");
        }

        const iconRect = iconGeometry(window);
        const windowRect = window.geometry;
        this.setupForcedRoles(window);

        // XP's restore is the frame outline's job (aeroshell-xp-outline): the
        // window itself only becomes visible when the outline arrives, so it
        // is faded in without growing out of the button.
        const animations = [
            {
                type: Effect.Opacity,
                from: params.opacityFrom,
                to: params.opacityTo,
                // The way back: the window is solid again as soon as it
                // leaves the button and grows opaque from there.
                curve: params.fadeCurve,
            },
        ];
        if (!params.outline) {
            animations.unshift(
                {
                    type: Effect.Size,
                    from: {
                        value1: iconRect.width,
                        value2: iconRect.height,
                    },
                    to: {
                        value1: windowRect.width,
                        value2: windowRect.height,
                    },
                },
                {
                    type: Effect.Translation,
                    from: {
                        value1: iconRect.x - windowRect.x - (windowRect.width - iconRect.width) / 2,
                        value2: iconRect.y - windowRect.y - (windowRect.height - iconRect.height) / 2,
                    },
                    to: {
                        value1: 0.0,
                        value2: 0.0,
                    },
                });
        }

        window.unminimizeAnimation = animate({
            window: window,
            curve: params.curve,
            duration: duration,
            animations: animations,
        });
    }

    // --- maximize and restore --------------------------------------------

    slotWindowMaximizedStateAboutToChange(window) {
        const params = this.params.maximize;
        const duration = this.duration("maximize");
        if (!params || !duration || !window.visible || !isPlainWindow(window)) {
            return;
        }
        window.atpOldGeometry = Object.assign({}, window.geometry);

        cancelAnimation(window, "maximizeAnimation1");
        if (!retargetAnimation(window, "maximizeAnimation2", 1.0, duration)) {
            this.setupForcedRoles(window);
            window.maximizeAnimation2 = animate({
                window: window,
                duration: duration,
                animations: [{
                    type: Effect.CrossFadePrevious,
                    to: 1.0,
                    from: 0.0,
                    curve: params.curve,
                }],
            });
        }
    }

    slotWindowMaximizedStateChanged(window) {
        const params = this.params.maximize;
        const duration = this.duration("maximize");
        if (!params || !duration || !window.visible || !window.atpOldGeometry) {
            return;
        }
        this.setupForcedRoles(window);
        const oldGeometry = window.atpOldGeometry;
        const newGeometry = window.geometry;
        window.maximizeAnimation1 = animate({
            window: window,
            duration: duration,
            animations: [
                {
                    type: Effect.Size,
                    to: {
                        value1: newGeometry.width,
                        value2: newGeometry.height,
                    },
                    from: {
                        value1: oldGeometry.width,
                        value2: oldGeometry.height,
                    },
                    curve: params.curve,
                },
                {
                    type: Effect.Translation,
                    to: {
                        value1: 0,
                        value2: 0,
                    },
                    from: {
                        value1: oldGeometry.x - newGeometry.x - (newGeometry.width / 2 - oldGeometry.width / 2),
                        value2: oldGeometry.y - newGeometry.y - (newGeometry.height / 2 - oldGeometry.height / 2),
                    },
                    curve: params.curve,
                },
            ],
        });
        // Both animations have to end on the same frame, or the forced blur
        // role is taken away before the cross-fade is over.
        retargetAnimation(window, "maximizeAnimation2", 1.0, duration);
    }

    slotWindowFrameGeometryChanged(window, oldGeometry) {
        if (!window.maximizeAnimation1) {
            return;
        }
        const current = window.geometry;
        if (current.width == oldGeometry.width && current.height == oldGeometry.height) {
            return;
        }
        if (window.atpOldGeometry
            && window.atpOldGeometry.width == oldGeometry.width
            && window.atpOldGeometry.height == oldGeometry.height) {
            return;
        }
        // The window was resized in the middle of the animation: show it as it
        // is now instead of stretching it to a size it no longer has.
        cancelAnimation(window, "maximizeAnimation1");
        cancelAnimation(window, "maximizeAnimation2");
        this.cleanupForcedRoles(window);
    }

    // --- shared -----------------------------------------------------------

    setupForcedRoles(window) {
        window.setData(Effect.WindowForceBlurRole, true);
        window.setData(Effect.WindowForceBackgroundContrastRole, true);
    }

    cleanupForcedRoles(window) {
        window.setData(Effect.WindowForceBlurRole, null);
        window.setData(Effect.WindowForceBackgroundContrastRole, null);
    }

    slotAnimationEnded(effectId, window) {
        if (!window) {
            return;
        }
        const running = ["atpOpenAnimation", "atpCloseAnimation", "minimizeAnimation", "unminimizeAnimation",
                         "maximizeAnimation1", "maximizeAnimation2"];
        for (const name of running) {
            if (window[name]) {
                return;
            }
        }
        this.cleanupForcedRoles(window);
    }

    slotWindowDataChanged(window, role) {
        if (role == Effect.WindowAddedGrabRole && window.atpOpenAnimation) {
            if (effect.isGrabbed(window, role)) {
                cancelAnimation(window, "atpOpenAnimation");
                this.cleanupForcedRoles(window);
            }
        } else if (role == Effect.WindowClosedGrabRole && window.atpCloseAnimation) {
            if (effect.isGrabbed(window, role)) {
                cancelAnimation(window, "atpCloseAnimation");
                this.cleanupForcedRoles(window);
            }
        }
    }
}

new WindowAnimations();
